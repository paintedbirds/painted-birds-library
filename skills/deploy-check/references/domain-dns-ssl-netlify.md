# Domains, DNS and SSL on Netlify

## Goal

Avoid publishing a site that is live on Netlify but fails on the final domain because of DNS, a badly entered CNAME or a pending SSL certificate.

## Concepts

- **Live deploy**: Netlify published a version. The `*.netlify.app` URL can work while the final domain is broken.
- **Apex domain**: the root domain, for example `client.com`.
- **WWW**: the `www.client.com` subdomain.
- **Delegated DNS**: the domain's real nameservers.
- **Netlify DNS**: Netlify manages the whole DNS zone.
- **External DNS**: GoDaddy, Cloudflare, a local registrar or another provider keeps the zone.
- **SSL true**: Netlify was able to issue a certificate for the domain.

## Pick one model

### Option A: external DNS

Use it when the client keeps the domain with another provider and we do not want to change nameservers.

Expected records:

```text
@     A      75.2.60.5
www   CNAME  netlify-site.netlify.app.
```

Notes:

- Some panels need a trailing dot on the CNAME value. Without it, it can end up as `netlify-site.netlify.app.client.com`, which is wrong.
- Delete `AAAA` records unless Netlify asks for them.
- Delete contradictory CNAME or A records.
- Do not set `www` as an A record unless it is an explicit decision.

### Option B: Netlify DNS

Use it when Netlify should manage everything.

Steps:

1. In Netlify, add the domain to the site.
2. Go to Domain management and copy the nameservers Netlify gives.
3. At the registrar, replace the domain's nameservers with Netlify's.
4. Wait for propagation.

Do not mix them: if Netlify says `managed_dns: true` but the domain is still delegated to another provider, review the zone because it can end up in a confusing state.

## DNS preflight

Before requesting SSL, check:

```bash
dig client.com NS +short
dig client.com A +short
dig www.client.com CNAME +short
```

Expected with external DNS:

```text
client.com A -> 75.2.60.5
www CNAME -> netlify-site.netlify.app.
```

Expected with Netlify DNS:

```text
NS -> Netlify nameservers
```

## Issue or renew SSL

After fixing DNS:

1. Netlify, Site, Domain management, HTTPS.
2. Click renew or provision certificate if the action appears.
3. Wait for Netlify to issue it.

Verification:

```bash
curl -sSI https://client.com
curl -sS https://client.com/version.json
netlify api getSite --data '{"site_id":"SITE_ID"}'
```

Success checklist:

- `curl` returns no certificate error.
- `getSite` shows `"ssl": true`.
- `version.json` has the expected build.
- Canonical and sitemap use the final domain.

## Common symptoms

### `curl: (60) SSL: no alternative certificate subject name matches target host`

The domain answers, but the certificate does not match the host.

Actions:

- review DNS;
- check that Netlify has the right custom domain;
- retry the certificate in Netlify;
- wait for propagation.

### `www` resolves as `site.netlify.app.client.com`

The CNAME was entered as a relative value.

Action:

- change it to `site.netlify.app.` or use the exact format the panel asks for.

### Netlify says `ssl: false`

Actions:

- confirm the deploy is published;
- confirm DNS is correct;
- confirm there are no conflicting `AAAA` records;
- request certificate renewal or provisioning;
- test again with `curl`.

## Required after every deploy

After `pnpm deploy:prod`:

```bash
curl -sSI https://client.com
curl -sS https://client.com/version.json
curl -sSI https://www.client.com
```

Do not close the deploy as done if the final domain has no valid HTTPS.
