# Production incidents and lessons

## An e-commerce launch

### Web and backoffice or backend published separately

Problem:

- The web and the backoffice or backend were not published as one coordinated change.
- Some parts pointed to old or local data and contracts.

Lesson:

- Before production, review every consumer of the contract: storefront, backoffice, Supabase database, Edge Functions and variables.
- A successful web deploy does not guarantee the real flow works.

Guardrail:

- Use `deploy-coordination.md`.
- Keep live checks per project.

### Shipping missing or not set

Problem:

- Checkout did not show or charge shipping because rates were not loaded in production, or the old function did not send `delivery`.

Lesson:

- Minimum business data is part of the deploy, not a loose manual step.
- If the checkout payload changes, the Edge Function must be published.

Guardrail:

- Check that the shipping rates table has active rows.
- Test the checkout page with real shipping before production.

### Sizes and colors not selectable

Problem:

- Some garments showed the color `Beige`, but their variants were stored as `Crudo`. The web looked for an exact match and disabled sizes.

Lesson:

- The public selector must resolve availability by real variant.
- Detect aliases and inconsistent data between the visible color and the variants.

Guardrail:

- A check that finds public colors with no buyable variants.
- Review each product by color and size during mobile QA.

### Stock and preorder misread

Problem:

- Active variants were `tracked` with zero availability, but the business sells made to order.

Lesson:

- For made to order sales, variants must be `made_to_order` or use an equivalent policy.
- Do not assume `available = 0` means sold out when the business model is preorder.

Guardrail:

- Check inventory policies against availability.

### Public errors leaked internal details

Problem:

- The Edge Function returned messages like `variant ... has 0 available` and SQLSTATE `23514`.

Lesson:

- The request can include the IDs it needs, but the public response must not leak internal details.

Guardrail:

- Public codes: `OUT_OF_STOCK`, `PRICES_CHANGED` and so on.
- An Edge Function invariant that blocks `error.message` and `error.details` in public responses.

### Domain live but SSL false

Problem:

- Netlify published the deploy, but `https://client.com` failed on its certificate.
- The domain was still delegated to the local registrar while Netlify showed `managed_dns: true`.
- `www` had a malformed CNAME: `client-site.netlify.app.client.com`.

Lesson:

- A live deploy and a ready final domain are different things.
- DNS and SSL must be checked after every production deploy.

Guardrail:

- Use `domain-dns-ssl-netlify.md`.
- Check `dig`, `curl`, `version.json` and `netlify api getSite`.
