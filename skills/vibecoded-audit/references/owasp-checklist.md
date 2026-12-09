# OWASP Security Checklist — Supabase + Netlify Stack

> Source: https://github.com/OWASP/CheatSheetSeries
> Curated from the cheat sheets most relevant to our clients' stack. Run this alongside the initial codebase audit. Every item has a severity and a concrete check.

---

## 1. Secrets & Credentials

**Source:** Secrets Management Cheat Sheet, Serverless/FaaS Security Cheat Sheet

| Check | How | Severity |
|---|---|---|
| No secrets in source code | `grep -r "sk_live\|sk_test\|service_role\|SUPABASE_SERVICE" src/` | Critical |
| No secrets in git history | `git log -p --all \| grep -i "key\|secret\|password\|token" \| head -40` | Critical |
| `.env` files are gitignored | `cat .gitignore \| grep ".env"` | Critical |
| `VITE_` or `NEXT_PUBLIC_` prefix only on intentionally public vars | Grep all env var names with those prefixes and verify each is safe to expose | High |
| Edge function secrets loaded at runtime via `Deno.env.get()`, not hardcoded | Read each edge function | High |
| Supabase service role key never appears in frontend bundle | Build the app, `grep -r "service_role" dist/` | Critical |
| Dead API keys (env vars with no matching code usage) | Compare `.env.example` keys against `grep -r "process.env\|Deno.env" src/` | Medium |

---

## 2. Edge Function / Serverless Security

**Source:** Serverless/FaaS Security Cheat Sheet, JWT Cheat Sheet

| Check | How | Severity |
|---|---|---|
| Every edge function validates its input before processing | Read each function — look for type/format checks on request body | High |
| No global variables holding user data between invocations | Look for `const userX = ...` at module scope (Deno reuses module context across warm invocations) | High |
| Functions use anon key + RLS where possible (not service role) | Verify which key each function initializes Supabase with | High |
| Service role key used only in edge functions that explicitly require it | Review every `supabaseAdmin` or `createClient(url, serviceRoleKey)` call | Critical |
| All 3rd-party fetch calls have a timeout | `grep -r "fetch(" supabase/functions/` — check each for `AbortController` or timeout | High |
| JWT claims validated on every protected route (`iss`, `aud`, `exp`) | Read auth middleware — Supabase JWTs should be validated server-side | High |
| Function-to-function calls use signed tokens, not shared keys | If edge functions call other internal APIs, check how they authenticate | Medium |

### Cold Start Data Leakage (Deno-specific)
Deno isolates are reused across warm invocations. A global variable set during user A's request may be readable during user B's request on the same warm isolate.

**Rule:** Never store user-specific data (IDs, tokens, session state) in module-level variables. Always scope them inside the handler function.

```typescript
// BAD — leaks between invocations
let currentUserId: string

Deno.serve(async (req) => {
  currentUserId = await getUserId(req)
  return handleRequest()
})

// GOOD — scoped to each invocation
Deno.serve(async (req) => {
  const userId = await getUserId(req)
  return handleRequest(userId)
})
```

---

## 3. Database & RLS

**Source:** Database Security Cheat Sheet

| Check | How | Severity |
|---|---|---|
| No table accessible to `anon` role without RLS | `SELECT tablename, rowsecurity FROM pg_tables WHERE schemaname = 'public' AND rowsecurity = false;` | Critical |
| No wildcard RLS policies (`USING (true)`) on sensitive tables | `SELECT * FROM pg_policies WHERE qual = 'true';` | Critical |
| App DB user has only SELECT/INSERT/UPDATE/DELETE — not DDL | Check Supabase roles — the `anon` and `authenticated` roles should never have DROP/ALTER | High |
| No direct DB connection strings exposed to the frontend | Grep bundle for `postgres://` or `postgresql://` | Critical |
| Migrations committed and versioned — no ad-hoc schema changes | `ls supabase/migrations/` | High |
| Separate Supabase projects for dev/staging/prod | Ask the client | High |

---

## 4. Next.js Specific

**Source:** Next.js Security Cheat Sheet

| Check | How | Severity |
|---|---|---|
| Middleware (`middleware.ts`) is NOT the only auth layer | Check every Server Action and Route Handler for independent auth checks | Critical |
| Every Server Action validates auth independently | Read each `'use server'` function — each is a callable POST endpoint | Critical |
| `NEXT_PUBLIC_` vars contain no secrets | List all `NEXT_PUBLIC_` vars in `.env.example` and verify each is safe | High |
| Server Actions return DTOs, not full DB records | Check what each action returns — look for raw ORM objects | Medium |
| `images.remotePatterns` is not a wildcard | Check `next.config.*` for `remotePatterns: [{ hostname: '*' }]` | Medium |
| `productionBrowserSourceMaps` is disabled | Check `next.config.*` | Low |
| Next.js is on a patched release | `npm ls next` — check against current stable | High |
| Per-user cache keys include user/tenant ID | Check `use cache` and `getServerSideProps` for audience dimension in cache keys | High |

---

## 5. MCP Integrations

**Source:** MCP Security Cheat Sheet *(see dedicated `mcp-security.md`)*

| Check | How | Severity |
|---|---|---|
| All MCP servers are from verified, reviewed sources | List installed MCP servers and trace each to its source repo | High |
| No MCP server has broad OAuth scopes (e.g., full Gmail access) | Review each MCP server's OAuth consent screen | High |
| Tool definitions reviewed before approval | Check if client has a process for reviewing tool descriptions | Medium |
| No MCP server using a wildcard resource permission | Review each server's config | High |

---

## 6. HTTP Security Headers

**Source:** HTTP Headers Cheat Sheet, Content Security Policy Cheat Sheet

These are missing on almost every vibecoded Netlify deployment. Add to `netlify.toml`:

```toml
[[headers]]
  for = "/*"
  [headers.values]
    X-Frame-Options = "DENY"
    X-Content-Type-Options = "nosniff"
    Referrer-Policy = "strict-origin-when-cross-origin"
    Permissions-Policy = "camera=(), microphone=(), geolocation=()"
    Strict-Transport-Security = "max-age=63072000; includeSubDomains; preload"
    Content-Security-Policy = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; connect-src 'self' https://*.supabase.co"
```

| Header | Absence severity |
|---|---|
| `Strict-Transport-Security` | High |
| `X-Frame-Options` | Medium (clickjacking) |
| `X-Content-Type-Options` | Medium |
| `Content-Security-Policy` | High |
| `Referrer-Policy` | Low |

Check current headers: `curl -I https://client-domain.com` and inspect each.

---

## 7. Authentication

**Source:** Authentication Cheat Sheet, JWT Cheat Sheet

| Check | How | Severity |
|---|---|---|
| Supabase Auth is used — not a homebrew auth system | Verify there's no custom password hashing or session table | High |
| JWTs have short expiry (≤1h for access tokens) | Check Supabase Auth settings → JWT expiry | High |
| Refresh token rotation enabled | Supabase Auth settings → Refresh token rotation | Medium |
| Email confirmation required for signup | Supabase Auth settings | Medium |
| Rate limiting on auth endpoints | Check if Supabase Auth rate limits are customized | Medium |
| No JWT secret committed to source | Already covered in secrets check | Critical |

---

## Severity Reference

| Severity | Action |
|---|---|
| **Critical** | Block deployment until resolved |
| **High** | Fix before going to production; include in main deliverable |
| **Medium** | Fix in next sprint; include in deliverable appendix |
| **Low** | Nice to have; mention in closing notes |
