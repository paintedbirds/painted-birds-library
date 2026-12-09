# Initial Codebase Audit

First-pass checklist for any new client engagement. Run this before anything else. The goal is to surface the highest-impact findings quickly — not to be exhaustive.

---

## Phase 1 — Project Health (15 min)

- [ ] Does a `README.md` exist with setup instructions, env vars, and deployment steps?
- [ ] Is there a `.env.example` committed? Is `.env` in `.gitignore`?
- [ ] Check git history for accidentally committed secrets: `git log -p | grep -i "key\|secret\|password\|token"` 
- [ ] Is there a lockfile committed (`package-lock.json` / `pnpm-lock.yaml`)? Unlocked deps are a supply chain risk.
- [ ] How many dependencies? Run `npm ls --depth=0 | wc -l`. Over 80 for a simple SPA warrants a review.
- [ ] Are there unused scripts in `package.json` (leftover from AI scaffolding)?
- [ ] Are primary keys sequential integers (`serial` / `bigint`)? If yes, check whether those IDs appear in public API responses or URLs — information leak risk.
- [ ] Check cache headers on `index.html`: `curl -I https://[domain]/index.html | grep -i cache-control`. If missing or `max-age > 0`, users will see stale builds after deploys until they manually clear cache. See `references/frontend-performance-patterns.md` — #5.

**12-Factor violations to flag here:** I (Codebase), II (Dependencies), III (Config)

---

## Phase 2 — Security (20 min)

> Full checklist: `references/owasp-checklist.md`. Items below are the minimum first-pass checks.

- [ ] **RLS audit** — Run in Supabase SQL editor:
  ```sql
  SELECT tablename, rowsecurity
  FROM pg_tables
  WHERE schemaname = 'public' AND rowsecurity = false;
  ```
  Any table not meant to be public should fail this check.

- [ ] **Service role key** — Grep the entire codebase: `grep -r "service_role" . --include="*.ts" --include="*.tsx" --include="*.js"`. It must only appear in server-side code, never in the frontend bundle.

- [ ] **Anon key exposure** — The anon key in the frontend is expected, but verify it's not used to perform privileged operations (writes to sensitive tables without RLS).

- [ ] **Environment variables** — List all `.env` vars. For each one: is it used in active code? Is it a secret? Is it in the frontend bundle? (`VITE_` prefix in Vite exposes vars to the browser.)

- [ ] **Open Supabase policies** — Check for `USING (true)` or `WITH CHECK (true)` policies with no condition: `SELECT * FROM pg_policies WHERE qual = 'true' OR with_check = 'true';`

- [ ] **Rate limiting** — Is there any rate limiting on public-facing endpoints? If no, flag immediately.

**References:** `references/owasp-checklist.md`

---

## Phase 3 — Database (20 min)

First, link the CLI to the client's project if not already done:
```bash
supabase login && supabase link --project-ref <ref>
```

Run the full inspect suite:
```bash
supabase inspect db seq-scans --linked      # tables with no index on queried columns
supabase inspect db outliers --linked       # slowest queries by total time
supabase inspect db cache-hit --linked      # buffer cache ratio — should be > 99%
supabase inspect db unused-indexes --linked # indexes that can be removed
supabase inspect db role-connections --linked # connection pool usage
supabase inspect db bloat --linked          # dead tuple accumulation
supabase inspect db report --linked --output-dir ./audit-output  # full HTML report
```

Manual checks:
- [ ] Migration history: `ls supabase/migrations/` — if empty or missing → **High** severity
- [ ] Generated types: `ls src/lib/database.types.ts` — if missing → **Medium** severity
- [ ] Audit `select *` usage: `grep -r "select('\*')\|select(\"*\")" src/` — every hit is a candidate for column trimming
- [ ] Check for N+1 patterns: components that call Supabase inside a `.map()` loop

**Thresholds:** cache-hit < 99% → High. Any query mean > 100ms → High. Any unused index → Medium. No migration files → High.

**12-Factor violations to flag here:** IV (Backing Services treated as replaceable, not hardcoded)

**Reference:** `supabase inspect db --help`

---

## Phase 4 — Edge Functions / API Layer (20 min)

- [ ] List all edge functions / API routes. For each one:
  - What does it do?
  - Does it call any 3rd-party service?
  - Does it have a timeout configured on those calls?
  - Does it have retry logic?
  - Is it idempotent?
- [ ] Identify any function that does more than one thing (DB write + email + webhook). Flag for decoupling.
- [ ] Check response times in Supabase logs. Any function consistently above 1s is a candidate for async extraction.
- [ ] Is there any function using the service role key unnecessarily (could use anon + RLS instead)?
- [ ] Is there a typed `AppError` class and centralized error handler, or does each route have its own ad-hoc catch? (see `references/error-handling-edge-functions.md`)
- [ ] Does input validation happen at the request boundary with Zod? Or is unvalidated data passed directly to the domain layer?

**References:** `references/vibecoded-anti-patterns.md` — #2, #7

---

## Phase 5 — Frontend (15 min)

- [ ] Is there a central data access layer (DAL / API module) or are Supabase calls scattered in components?
- [ ] **Derived state check** — look for multiple chained `useEffect` calls that sync state from other state. Any `useState` value that can be computed from props/other state should be removed.
- [ ] **Prop shape audit** — look for components receiving a large object prop but using only 2–3 fields. Flag for primitive decomposition.
- [ ] Check for `useEffect` with no dependency array (runs on every render and fetches data).
- [ ] Check for Supabase calls inside render functions (not in effects or query hooks).
- [ ] Is any client-side caching in place? (React Query, SWR, Zustand with persistence?) If no, flag.
- [ ] Bundle size: run `npm run build` and check output. Over 500KB gzipped for a simple SPA is worth flagging.
- [ ] Check whether `supabase-js` is in the entry bundle. For public-facing routes that only do read-only fetching (catalog, landing), the full SDK (~815KB) adds seconds to LCP on slow connections. Run `npx vite-bundle-visualizer` to confirm. See `references/frontend-performance-patterns.md` — #1.
- [ ] Are lazy routes warmed during idle time? First-click latency on lazy routes is often the most user-felt performance issue. See `references/frontend-performance-patterns.md` — #2.
- [ ] Is there a version polling mechanism? Long-lived SPA sessions will run stale JS after a deploy. See `references/frontend-performance-patterns.md` — #3.
- [ ] Are lazy routes wrapped in `<Suspense>` with a layout-stable fallback? Without Suspense, a chunk load failure throws silently to the nearest error boundary.
- [ ] Is the app fully CSR (client-side rendered)? If so, first load performance may suffer — consider if SSR or SSG is worth recommending.

**12-Factor violations to flag here:** VI (Stateless processes — are there components storing server state in memory?)

---

## Phase 6 — Integrations & Dead Code (15 min)

- [ ] List every environment variable that contains a key/token for a 3rd-party service.
- [ ] For each: search for where it's used in code. If it's not used → candidate for removal.
- [ ] Check for MCP configurations or tool integrations that aren't referenced in any active code path.
- [ ] Look for commented-out code blocks, `TODO` comments with no ticket, and `console.log` statements left in production paths.
- [ ] Check if there are feature flags or A/B test remnants that were never cleaned up.

---

## Phase 7 — Observability (10 min)

- [ ] Are there any error tracking tools configured? (Sentry, LogFlare, etc.)
- [ ] Is there any structured logging in edge functions, or just `console.log`?
- [ ] Are there any alerts configured in Supabase or the hosting platform?
- [ ] Do logs go somewhere queryable, or are they ephemeral (just Netlify function logs)?

**12-Factor violations to flag here:** XI (Logs — treat as event streams, not file dumps)

---

## Scoring

After the audit, classify findings by severity:

| Severity | Definition |
|---|---|
| **Critical** | Security gap, data exposure risk, or active data loss scenario |
| **High** | Performance issue that will cause visible degradation at 2x current load |
| **Medium** | Code quality or architectural issue that slows future development |
| **Low** | Cleanup, dead code, missing docs |

Lead the client deliverable with Critical and High. Medium and Low go in an appendix.
