# Frontend Performance Patterns for Vibecoded Stacks

Real fixes extracted from production codebases. Every item here has a measured impact — not a theoretical one.

---

## 1. Don't Import `supabase-js` on the Critical Path

**What it looks like:** The catalog or landing page imports the Supabase client at the top level, pulling the full `supabase-js` library (~815 KB of source: auth ~413 KB, realtime ~154 KB, storage + postgrest the rest) into the entry bundle.

**Why it hurts:** `supabase-js` is loaded before the user sees anything. On a 4G connection this adds seconds to LCP — the largest contentful paint that Google measures for SEO and that users feel immediately.

**When this applies:** Any public-facing route that only does read-only data fetching — a catalog, a landing page, a product listing. These routes never need Auth, never need Realtime. Loading those 600 KB is pure waste.

**The fix:** Replace Supabase client calls on the critical path with raw `fetch` to PostgREST directly. The API is just HTTP — no SDK needed for simple reads:

```typescript
// BEFORE — imports ~815 KB of supabase-js for a catalog GET
import { supabase } from '@/lib/supabase'
const { data } = await supabase.from('products').select('id, name, price').eq('active', true)

// AFTER — raw fetch to PostgREST, zero SDK weight
const url = import.meta.env.VITE_SUPABASE_URL
const key = import.meta.env.VITE_SUPABASE_ANON_KEY

export async function restGet<T>(
  table: string,
  params: Record<string, string> = {}
): Promise<T[] | null> {
  const query = new URLSearchParams({ select: '*', ...params }).toString()
  const response = await fetch(`${url}/rest/v1/${table}?${query}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  })
  if (!response.ok) return null
  return response.json() as Promise<T[]>
}

// Usage — identical shape, zero SDK
const products = await restGet<Product>('products', { active: 'eq.true' })
```

**For Storage public URLs** — also doesn't need the SDK:

```typescript
// The public URL is just a string — storage.getPublicUrl() returns exactly this
const publicUrl = (bucket: string, path: string) =>
  `${url}/storage/v1/object/public/${bucket}/${path}`
```

**Keep `supabase-js` in a lazy chunk** for features that need Auth or Realtime (checkout, account page, order tracking). Vite splits bundles automatically when you use dynamic imports:

```typescript
// checkout.ts — lazy loaded, supabase-js stays out of the entry bundle
const { supabase } = await import('@/lib/supabase')
await supabase.rpc('create_order', { ... })
```

**Audit signal:** Run `npm run build` and check the entry chunk size. If it's over 200 KB gzipped for a storefront or marketing site, check whether `supabase-js` is in the entry chunk with `npx vite-bundle-visualizer` or `rollup-plugin-visualizer`. If yes, this fix is worth doing.

**Measured impact:** Moving `supabase-js` to a lazy chunk on a public storefront reduced entry bundle load time by several seconds on 4G and moved LCP from failing to passing in Lighthouse.

---

## 2. Warm Lazy Routes During Idle Time

**What it looks like:** Routes are `React.lazy()` / dynamic imports — correct for bundle splitting. But the first click to any lazy route triggers a network request for the chunk at that moment, adding 200–800ms of latency right when the user is expecting a response.

**The fix:** Prefetch the most likely next routes during `requestIdleCallback` — after the current page has painted, before the user clicks:

```typescript
export function warmNextRoutes(): void {
  const run = () => {
    void import('../pages/Catalog')
    void import('../pages/Product')
  }

  // requestIdleCallback exists in all modern browsers except Safari ≤ 15
  const idle = window.requestIdleCallback as typeof window.requestIdleCallback | undefined
  if (idle) idle(run, { timeout: 2500 })
  else window.setTimeout(run, 1200)
}
```

Call `warmNextRoutes()` once from the landing page component after mount.

**Why NOT Speculation Rules / `<link rel="prerender">`:** In a React Router SPA, navigation never causes a real page load — the browser prerender would spin up a second copy of the app with its own DB queries and then throw it away unused. Preloading the JS chunk is the right equivalent for SPAs.

**Audit signal:** `React.lazy` routes with no prefetch strategy → add idle warming for the 2–3 most common next destinations. Check with Chrome DevTools Network tab: if a lazy route causes a visible network waterfall on the first click, warming would fix it.

---

## 3. Version Polling — Reload When a New Deploy Lands

**What it looks like:** Users on a long-lived SPA session hit a new deploy mid-session. Their cached JS chunks are stale. React Query cache is cold for the new data shape. The app throws errors until they manually refresh.

**The fix:** Poll a lightweight `/version.json` endpoint (written at build time) and reload automatically when the build ID changes:

```typescript
// version-refresh.ts
const BUILD_ID = import.meta.env.VITE_BUILD_ID  // injected at build time

export function installVersionRefresh(): void {
  if (import.meta.env.DEV) return

  let checking = false

  const checkVersion = async () => {
    // Don't check when the tab is hidden — no point, user isn't looking
    if (checking || document.visibilityState === 'hidden') return
    checking = true

    try {
      const response = await fetch(`/version.json?t=${Date.now()}`, { cache: 'no-store' })
      if (!response.ok) return

      const { buildId } = await response.json() as { buildId?: string }
      if (!buildId || buildId === BUILD_ID) return

      // Prevent reload loop if the new build has the same problem
      const lastReloaded = sessionStorage.getItem('last-reloaded-build')
      if (lastReloaded === buildId) return

      sessionStorage.setItem('last-reloaded-build', buildId)
      window.location.reload()
    } catch {
      // Version polling must never break the app
    } finally {
      checking = false
    }
  }

  // Check every 60 seconds, on focus, and on coming back online
  window.setInterval(checkVersion, 60_000)
  window.addEventListener('focus', checkVersion)
  window.addEventListener('online', checkVersion)
  document.addEventListener('visibilitychange', checkVersion)
}
```

Generate `version.json` at build time (Vite plugin or build script):

```typescript
// vite.config.ts
import { writeFileSync } from 'fs'

export default defineConfig({
  plugins: [{
    name: 'version-json',
    closeBundle() {
      writeFileSync('dist/version.json', JSON.stringify({ buildId: Date.now().toString() }))
    }
  }]
})
```

**The `sessionStorage` guard is critical:** Without it, if the new deploy has a JS error, the app reloads on every tab focus → infinite reload loop. The guard means: "I already reloaded for this build ID, so if I'm still broken it's the new build's fault — don't loop."

**Audit signal:** Any SPA deployed to Netlify, Vercel, or Cloudflare Pages without a version polling mechanism. Users who leave a tab open for hours will be running stale JS.

---

## 4. Route-Based Code Splitting (the Right Way)

**What it looks like:** All routes in a single bundle, or `React.lazy` used inconsistently (some routes lazy, some not).

**Correct pattern for Vite + React Router:**

```typescript
// router.tsx
import { lazy, Suspense } from 'react'
import { createBrowserRouter } from 'react-router-dom'

// Every route is lazy — the landing page is the only exception
const Catalog = lazy(() => import('./pages/Catalog'))
const Product = lazy(() => import('./pages/Product'))
const Checkout = lazy(() => import('./pages/Checkout'))

export const router = createBrowserRouter([
  {
    path: '/',
    element: <Shell />,   // layout — loaded eagerly, it's tiny
    children: [
      { index: true, element: <Landing /> },    // eager — it's what users land on
      { path: 'catalog', element: <Suspense fallback={<PageSkeleton />}><Catalog /></Suspense> },
      { path: 'product/:slug', element: <Suspense fallback={<PageSkeleton />}><Product /></Suspense> },
      { path: 'checkout', element: <Suspense fallback={<PageSkeleton />}><Checkout /></Suspense> },
    ],
  },
])
```

**What `<PageSkeleton />` should be:** A layout-stable placeholder that matches the rough shape of the target page (same header, same grid, gray boxes where content will be). This eliminates layout shift during chunk load and gives the user a perceived progress cue.

**Audit signal:** `npm run build` output with a single chunk > 300 KB → route-based splitting is missing or incomplete. Also check: does the app have a Suspense boundary on lazy routes? Without one, a chunk load failure throws to the nearest error boundary silently.

---

## 5. Cache Headers — The Real Reason Users See Stale Builds

**What it looks like:** A user closes the app, comes back the next day, opens the URL, and sees the old version. No tab was left open. They didn't skip any reload. The browser just served the old `index.html` from its own cache. The only fix is Ctrl+Shift+R or clearing cache manually.

**Why it happens:** Vite generates hashed filenames for JS chunks (`main.a3f9c2.js`). When content changes, the hash changes, and the browser downloads the new file automatically — this part works correctly. The problem is `index.html`: it has no hash in its name. If the CDN or browser caches it, the user downloads the old `index.html` which points to the old (now-missing) chunk hashes. They never see the new build.

**The fix — two rules in `netlify.toml`:**

```toml
# Never cache index.html — it must always be fresh
[[headers]]
  for = "/index.html"
  [headers.values]
    Cache-Control = "no-cache, no-store, must-revalidate"

# Cache hashed assets forever — they're immutable by definition
[[headers]]
  for = "/assets/*"
  [headers.values]
    Cache-Control = "public, max-age=31536000, immutable"
```

**`no-cache` vs `no-store`:** `no-cache` does NOT mean "do not store". It means "revalidate before reusing" — the browser keeps the file and sends `If-None-Match`. If nothing changed, it gets a 304 with no body, saving bandwidth while still picking up changes. `no-store` disables storage entirely. For `index.html`, either works, but `no-cache` is kinder on bandwidth. For images and other unhashed files, `no-cache` is the right choice — not `max-age`.

**The non-obvious case: images and files without hash in the filename.** Hashed assets (`/assets/main.a3f9c2.js`) are safe to cache forever because the URL changes when content changes. But `/images/logo.png` has no hash — the same URL can serve different bytes after a deploy. `max-age=31536000` on an unhashed image means a user who downloaded it today won't pick up your updated version for a year, even if they close and reopen the browser. This is what breaks "I updated the photo and clients still see the old one."

```toml
# WRONG — pins visitors to whatever they downloaded first
[[headers]]
  for = "/images/*"
  [headers.values]
    Cache-Control = "public, max-age=31536000"

# CORRECT — revalidates on every load, 304 saves bandwidth if unchanged
[[headers]]
  for = "/images/*"
  [headers.values]
    Cache-Control = "public, no-cache"
```

**This was a real bug we fixed on a production site.** The original `netlify.toml` had `/images/*` with `max-age=31536000`. After updating a product photo, clients saw the old image for up to 30 days unless they cleared cache manually. The fix was replacing that rule with `no-cache`. The comment we left in the config:

> "Unlike /assets/*, these filenames carry no content hash, so the same URL can serve different bytes after a deploy. A long max-age therefore pins visitors to whatever they downloaded first: overwriting a photo left them on the old one for 30 days, and stale-while-revalidate served the stale copy even past that."

**Exception: fonts.** A font filename typically encodes family, weight and subset — swapping a typeface means a new filename, not new bytes at the same URL. So `/fonts/*` can safely use `immutable`.

**For Vercel** — `vercel.json`:

```json
{
  "headers": [
    {
      "source": "/index.html",
      "headers": [{ "key": "Cache-Control", "value": "no-cache, no-store, must-revalidate" }]
    },
    {
      "source": "/assets/(.*)",
      "headers": [{ "key": "Cache-Control", "value": "public, max-age=31536000, immutable" }]
    }
  ]
}
```

**The relationship with version polling (Pattern #3):** These two fixes cover different failure modes:
- **Cache headers** fix the cold-open case: user who closed the tab and comes back.
- **Version polling** fixes the warm-session case: user who never closed the tab.

You need both. Cache headers alone don't help a user with a 4-hour-old open tab. Version polling alone doesn't help a user whose browser cached the old `index.html`.

**How to verify cache headers are set correctly:**
```bash
curl -I https://yourapp.com/index.html | grep -i cache-control
# Should see: Cache-Control: no-cache, no-store, must-revalidate

curl -I https://yourapp.com/assets/main.a3f9c2.js | grep -i cache-control
# Should see: Cache-Control: public, max-age=31536000, immutable
```

**Audit signal:** Open Chrome DevTools → Network tab → check `index.html` response headers after a hard refresh. If `Cache-Control` is missing or set to `max-age > 0` → this is broken. Also check if the platform default is serving `index.html` with any caching (Netlify's default is `no-cache` but this is easy to accidentally override in a custom `_headers` file or `netlify.toml`).

---

## Quick Reference

| Pattern | Audit Signal | Impact |
|---|---|---|
| Raw fetch instead of supabase-js on critical path | Entry chunk includes supabase-js | LCP drops by seconds on slow connections |
| Idle route warming | First click to lazy route causes visible network delay | Eliminates perceived route-change latency |
| Version polling | No version.json or equivalent | Stale JS errors for long-lived sessions (tab left open) |
| Cache headers on index.html | `curl -I /index.html` shows Cache-Control missing or max-age > 0 | Users see stale build on cold-open until manual cache clear |
| Proper route splitting with Suspense | Single large bundle, or lazy routes with no Suspense | Bundle load time, error handling |
