# Vibecoded Anti-Patterns

First-pass patterns to check on every client codebase. These are the most common issues found in AI-generated React + Supabase stacks. Not exhaustive — these are the things that appear in virtually every vibecoded product.

---

## 1. Zero Caching

**What it looks like:** Every component re-fetches from Supabase on every render or route visit. No cache layer, no stale-while-revalidate, no memoization of expensive queries.

**Why it hurts:** At low traffic it's invisible. At moderate load (500+ req/min) it saturates the connection pool. At high load it cascades into timeouts.

**First fix:** Identify the 3 most-queried, rarely-changing datasets (config, product catalog, user profile). Apply cache-aside with a 60s TTL. That alone cuts DB load by 40-70%.

---

## 2. Synchronous Everything in Edge Functions

**What it looks like:** A single edge function that: queries the DB, calls Stripe, sends an email via Resend, logs to a 3rd-party service — all sequentially, all blocking the HTTP response.

**Why it hurts:** One slow 3rd-party call (Resend at 300ms, Stripe at 200ms) adds to every user-facing response. If any call times out, the whole operation fails with no retry. Netlify functions time out at 26s; Supabase at 150s — but users give up at 5s.

**First fix:** Identify which operations don't need to complete before returning a response to the user. Email sending, webhook delivery, analytics writes — none of these need to be synchronous. Queue them.

---

## 3. No Indexes on the Database

**What it looks like:** Supabase tables with no indexes beyond the auto-created PK. Foreign keys unreferenced. Every `.eq()`, `.filter()`, `.order()` in the client triggers a sequential scan.

**Why it hurts:** Postgres is fast until it isn't. A table with 10k rows and no index on a frequently-queried column will full-scan on every request. At 100k rows it becomes measurable. At 1M rows it breaks.

**First fix:** Enable `pg_stat_statements` in Supabase. Pull the top 10 slowest queries. Add indexes on every column used in WHERE, ORDER BY, or JOIN conditions that appears in those queries.

---

## 4. `select *` Everywhere

**What it looks like:** `supabase.from('table').select('*')` on every query. Components receive full rows and use 2 fields.

**Why it hurts:** Unnecessary data over the wire, larger payloads, slower serialization, wasted connection time. On tables with text or JSON columns this compounds fast.

**First fix:** Audit every `.select('*')` call. Replace with the explicit column list the component actually uses.

---

## 5. Missing or Broken RLS

**What it looks like:** Tables with `anon` key read/write access and no Row Level Security policies. Or RLS enabled but with an `allow all` policy that defeats the purpose.

**Why it hurts:** Any user who inspects network traffic can read or write data they shouldn't access. This is the single most common critical security finding in vibecoded Supabase apps.

**First fix:** Run this query in Supabase SQL editor and review every table flagged:
```sql
SELECT tablename, rowsecurity
FROM pg_tables
WHERE schemaname = 'public' AND rowsecurity = false;
```
Any public-facing table that isn't read-only reference data should have RLS enabled.

---

## 6. Service Role Key Leaked to the Client

**What it looks like:** `SUPABASE_SERVICE_ROLE_KEY` used in the frontend bundle, or passed through an edge function that returns it to the client, or committed to `.env` in git history.

**Why it hurts:** The service role key bypasses all RLS. Anyone with it has full DB access. This is a critical incident waiting to happen.

**First fix:** Grep the frontend bundle for the key string. Check git history. Check that the key only ever appears in server-side code (edge functions, backend services).

---

## 7. API Integrations with No Timeout or Retry

**What it looks like:** `fetch('https://api.stripe.com/...')` with no timeout configuration, no retry on network failure, no fallback if the call fails.

**Why it hurts:** A slow or unreachable 3rd-party API hangs the entire edge function until it times out — which could be minutes. No retry means transient failures become user-visible errors.

**First fix:** Add an `AbortController` with a timeout to every external fetch. Add a single retry with exponential backoff for idempotent calls.

---

## 8. No Rate Limiting on Any Endpoint

**What it looks like:** Public-facing edge functions or API routes with no rate limiting. A single IP can call them thousands of times per second.

**Why it hurts:** Abuse, scraping, and accidental client-side retry loops (infinite useEffect) can exhaust the DB connection pool or trigger Supabase billing overages instantly.

**First fix:** Add IP-based rate limiting at the edge (Netlify edge functions, Supabase middleware, or Cloudflare). Even a simple 100 req/min per IP eliminates most abuse vectors.

---

## 9. Dead Integrations via MCP or API

**What it looks like:** MCP connectors or API integrations that were wired up during development and never removed. Credentials still in environment variables. Code still making calls. Sometimes the 3rd-party account is still billed.

**Why it hurts:** Attack surface, unnecessary cost, misleading architecture diagrams.

**First fix:** Map every environment variable that contains a key or secret. Verify each one is actually called in active code paths. Remove what isn't.

---

## 10. God Components / No DAL

**What it looks like:** React components that contain fetch logic, business logic, and rendering in one file. Supabase calls scattered across `useEffect` hooks across dozens of components with no central data access layer.

**Why it hurts:** Impossible to audit data access, impossible to add caching or logging consistently, impossible to enforce RLS expectations.

**First fix:** Identify if a `dal.ts` or equivalent exists. If not, that's the first refactor to recommend — not because it's beautiful, but because it's the prerequisite for adding any observability or caching layer.

---

## 11. The Accidental Distributed Monolith

**What it looks like:** Multiple edge functions or separate services that all share the same Supabase tables, call each other synchronously, and can't be deployed independently. Looks like microservices on the surface — has all the coupling of a monolith underneath.

**Why AI creates it:** AI scaffolds "separate concerns" by creating separate functions per domain. Without explicit design intent, those functions immediately start sharing DB tables and calling each other synchronously.

**Signs:**
- Edge function A calls edge function B via HTTP before returning a response
- Two functions both write to the same table with no clear single owner
- Deploying one function requires updating another's configuration or env vars
- A failure in one function (e.g., notifications) takes down an unrelated flow (e.g., bookings)

**Why it hurts:** All the operational complexity of distributed systems (network failures, latency, retries) with none of the independence benefits. Each service can't scale or deploy separately because they're coupled at the data layer.

**First fix:** Collapse tightly-coupled functions back into one. Use a Modular Monolith — one deployable unit with clear internal domain separation — until you have a measured reason to split.
