# Coordinated web, backoffice and backend deploy

## What it prevents

Shipping the web and the backoffice or backend separately can break production:

- the web points to local or outdated variables;
- the backoffice has data the web does not understand yet;
- the web calls an old Edge Function;
- a new migration was not applied;
- required live data, like shipping rates, does not exist in production.

## Recommended order

1. Review changes in every related repo.
2. Identify shared contracts:
   - environment variables;
   - public views;
   - RPCs;
   - Edge Functions;
   - payload shapes;
   - error codes;
   - minimum business data.
3. Apply backend migrations if the database changed. `supabase db push --dry-run` first.
4. Deploy Edge Functions if the HTTP or RPC contract changed.
5. Verify live data.
6. Publish a web preview against production data.
7. Only then publish the web to production.

## Backend and Supabase checklist

- [ ] Migrations applied.
- [ ] Views and RPCs exist in production.
- [ ] Edge Functions deployed.
- [ ] Secrets set.
- [ ] Functions answer with public codes, not raw errors.
- [ ] Logs have enough detail to debug.
- [ ] Safe negative test done.

Example negative test:

```bash
curl -sS -X POST "$SUPABASE_URL/functions/v1/create-storefront-order" \
  -H "apikey: $SUPABASE_ANON_KEY" \
  -H "Authorization: Bearer $SUPABASE_ANON_KEY" \
  -H "Content-Type: application/json" \
  --data '{"payload":"invalid"}'
```

It must return a public error, not SQLSTATE, constraint names, stack traces, unnecessary internal IDs or exact stock.

## Web and Netlify checklist

- [ ] `netlify status` shows the right account and site.
- [ ] Production variables reviewed.
- [ ] No production variable points to `localhost` or `127.0.0.1`.
- [ ] `pnpm deploy:check` passes.
- [ ] Live data checks pass if the site depends on a backend.
- [ ] `pnpm build` passes.
- [ ] Preview reviewed.
- [ ] `pnpm deploy:prod` run only with approval.
- [ ] Final domain, headers and `version.json` verified.

## Minimum live data

Every project with a backend needs a specific check.

Examples:

- active shipping rates if checkout calculates shipping;
- public contact data;
- active products with buyable variants;
- prices per variant;
- consistent stock and preorder policies;
- public asset URLs;
- business configuration rows.

These checks must run before production.

## Cart and checkout rule

The frontend can send IDs it needs to operate, like `variantId`.

The backend must not return:

- raw SQLSTATE;
- constraint names;
- exact internal stock;
- internal IDs in public errors unless they help the user;
- stack traces;
- external provider details;
- headers or tokens.

Answer with public codes:

```json
{ "error": "OUT_OF_STOCK", "code": "OUT_OF_STOCK" }
```

Log the details on the server.

## If something fails in production

1. Capture request, response and the exact URL.
2. Confirm the web deploy and version.
3. Confirm the Edge Function and backend version.
4. Confirm live data.
5. Reproduce with a minimal safe test.
6. Fix the contract or the data.
7. Add the case to the automated check.
8. Record the incident in `production-lessons.md`.
