# Lessons from real projects

What went well and badly on products Painted Birds built or audited. Every rule in the skill comes from one of these. Client names are left out on purpose.

## A booking SaaS started with a design-to-code generator

What cost us later:

- The client app reached production without a single migration in the repo. The schema only lived in the dashboard, so there was no local copy to test against.
- Generated artifacts stayed: an Edge Function and a key-value table named with random hashes, and a package name left by the generator.
- One 1500 line `App.tsx` holding the whole flow.
- A `?mock=true` parameter that skipped authentication on an endpoint.
- `.env` committed.

Rule: on day one, rename everything generated, export the schema into migrations, and split the giant component. Ten minutes at the start saves weeks.

What went well and is worth copying:

- `netlify.toml` with HSTS, a CSP whose `connect-src` only allows the Supabase project, `X-Frame-Options`, and `index.html` never cached.
- One data access layer instead of queries scattered across components.
- Retries with backoff in the booking API, never retrying 4xx.
- PKCE auth.
- Prices in integer cents, timestamps in UTC.

## An e-commerce store with a separate backoffice

- The web and the backend went out separately and old contracts stayed live.
- Business data was missing in production, like shipping rates.
- Edge Functions returned SQLSTATE codes and exact stock to shoppers.
- The domain was live, but SSL on `www` failed because the CNAME was entered without a trailing dot.

Good practice worth copying: a full local stack with `supabase start`, a reset script that loads fake demo data, RLS isolation tests and a `verify` script that runs before every handoff.

Rule: database first, live data checked, public errors with stable codes, domain checked with `curl` after every deploy.

## An app holding encrypted personal data

- `supabase config push` sent the local `config.toml` defaults to production and turned off MFA and email confirmation. The prompt defaults to yes.
- Policies recursed when reading membership tables.

Rule: never `supabase config push` without reading the diff. Every new table ships RLS and policies in the same migration. RLS helper functions that read membership tables use `SECURITY DEFINER` and `search_path = ''`.

## Our client site template

- Manual CLI deploys with `preflight`, `deploy:check` and smoke tests before production.
- `version.json` generated on every build.
- A delivery checklist so template leftovers never ship.

## A prototype in plain JavaScript

It started in JavaScript with an older Tailwind. It works, but shares no patterns with the rest. New work always uses TypeScript and Tailwind 4.
