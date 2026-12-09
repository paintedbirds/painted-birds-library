---
name: deploy-check
description: Painted Birds production release checklist for sites on Netlify with Supabase, Edge Functions, a backoffice, checkout or a custom domain. Built from real production incidents. Use before and after a production deploy, when coordinating web with backoffice or backend, when connecting a domain, when SSL fails, when "the deploy is live but nothing works", or when someone mentions "ship to prod", "deploy:prod", "release", "publish", "domain", "DNS" or "SSL".
license: Apache-2.0. Copyright 2026 Painted Birds. See LICENSE and NOTICE.
---

# Deploy Check

A `live` deploy is not a ready production. This skill keeps us from repeating mistakes that already happened: web and backend shipped separately, business data missing in production, internal errors shown to users, and domains with broken SSL.

## Production is ready when

- the final domain answers with valid HTTPS;
- `www` and apex point to the right site;
- `version.json` shows the expected deploy;
- production variables do not point to local;
- compatible functions and backend are already published;
- the minimum live data exists;
- public errors leak no internal details.

## Flow

### 1. Map the scope

List every repo the change touches: storefront, backoffice, Supabase, Edge Functions. For each, see what changed since the last production deploy. Identify shared contracts: variables, views, RPCs, payloads, error codes and business data.

If only the web changed and there is no backend, skip to step 4.

### 2. Backend first

In this order, following `references/deploy-coordination.md`:

1. Migrations applied. Run `supabase db push --dry-run` and show the list before `supabase db push`.
2. Views and RPCs exist in production.
3. Edge Functions deployed if the contract changed.
4. Secrets set.
5. Safe negative test: send an invalid payload and confirm the response is a public code like `OUT_OF_STOCK`, with no SQLSTATE, constraint names, stack traces, exact stock or provider details.

Search the functions for responses that return `error.message` or `error.details` to the client. Each one blocks the release.

Never run `supabase db reset --linked`, `supabase db push --include-seed` or `supabase config push` against production as part of a deploy.

### 3. Minimum live data

Every project with a backend needs its own check. Examples of what already failed: shipping rates not loaded, visible colors with no buyable variants, `tracked` variants at zero when the business sells made to order. Read `references/production-lessons.md` and ask the user which apply.

### 4. Web

- `netlify status` shows the right account and site.
- No production variable points to `localhost`, `127.0.0.1` or a development backend.
- `pnpm deploy:check`, `pnpm build` and tests pass if they exist.
- Preview published and checked against production data.

### 5. Production

`pnpm deploy:prod` or `netlify deploy --prod` only with the user's explicit approval. Never on your own.

### 6. After the deploy

Run `bash scripts/check-domain.sh <domain> [site.netlify.app]`. It checks NS, apex, `www`, malformed CNAMEs, HTTPS on both hosts, `index.html` caching, `version.json`, `robots.txt` and `sitemap.xml`.

If DNS or SSL fails, follow `references/domain-dns-ssl-netlify.md`. The classic mistake is a relative CNAME that ends up as `site.netlify.app.client.com`.

Do not call the deploy done until the final domain has valid HTTPS.

## If something fails in production

1. Capture request, response and the exact URL.
2. Confirm the web and Edge Function versions.
3. Confirm live data.
4. Reproduce with a minimal safe test.
5. Fix the contract or the data.
6. Add the case to the project's automated check.
7. Record the incident in the project's incidents file, using Problem, Lesson, Guardrail, without client names.

## Output

When done, report a short table with each step as ok, failed or not applicable, plus what is pending. Never mark a step ok without verifying it.
