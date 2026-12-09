---
name: rapid-mvp
description: Plan and ship an MVP to production in under an hour on the Painted Birds stack (React, Vite, TypeScript, Tailwind 4, Supabase, Netlify) using Claude Code, optionally starting the UI in Lovable. Works local first, then production, with hard stops before anything that can leak data or break prod. Use when asked to "build an MVP", "quick prototype", "app in an hour", "start a new project", "validate an idea", "make a POC", "armar un MVP", or to combine Lovable with Claude Code and Netlify.
license: Apache-2.0. Copyright 2026 Painted Birds. See LICENSE and NOTICE.
---

# Rapid MVP

From idea to production in 60 minutes on the stack Painted Birds uses for client products: React, Vite, TypeScript, Tailwind 4, Supabase and Netlify. Not a throwaway prototype: it ships with migrations, RLS, security headers and a verified deploy, so the team can keep building on it.

Two modes. If the user does not say which, start with **Plan** and get an OK before **Execute**.

Read `references/local-first.md` before executing. It is the part that keeps us from leaking data or breaking production, and it lists every command that needs a hard stop.

## Plan mode

Ask at most these questions, all at once:

1. What problem it solves and for whom. One sentence.
2. The single flow that must work in the demo. Example: "a client books a slot and the owner sees it".
3. Whether it needs login and which roles exist.
4. Start the UI in Lovable or build everything in Claude Code. See "Pick a path".
5. Project name, and whether a custom domain already points to Netlify.

Write `PLAN.md` in the project folder from `references/plan-template.md`. The plan must fit in one hour. If it does not, cut scope, never stretch the time. Show it and wait for approval.

## Pick a path

| | Path L: Lovable + Claude Code | Path C: Claude Code only |
|---|---|---|
| When | Need a good looking UI fast, or the client wants to iterate visually | Logic matters more than UI, or a design system exists |
| UI | Lovable generates the first version | Claude Code with the project tokens |
| Code | Lovable syncs to GitHub, Claude Code clones and continues | Claude Code from scratch |
| Risk | Generated artifacts, two editors on `main`, Lovable writes straight to the remote database | More time on UI |

In both paths Supabase is a Painted Birds owned project, never Lovable Cloud, so migrations live in the repo and we have the full dashboard.

## Execute mode

Follow the plan with the time boxes below. After each block, say in one line what is done and how long it took. If a block runs more than 5 minutes over, stop and propose what to cut.

### 0 to 10 min. Base

- Run `bash scripts/where-am-i.sh` once to confirm tools and logins.
- Create the Supabase project in the region closest to the users, for example `sa-east-1` for South America.

```bash
supabase projects create <name> --org-id <org> --region <region> --db-password <password>
```

- **Path L:** paste the prompt from `references/lovable-prompt.md`, filled from the plan, into Lovable. Connect the Supabase project and GitHub from Lovable. Wait for the first sync.
- **Path C:** scaffold with the stack in `references/stack.md`:

```bash
npm create vite@latest <name> -- --template react-ts
cd <name>
npm i @supabase/supabase-js react-router lucide-react
npm i -D tailwindcss @tailwindcss/vite
```

- Before the first commit: `.gitignore` covers `.env`, `.env.*` except `.env.example`, and `supabase/.temp`.

### 10 to 25 min. Data, locally

- Clone the repo. On path L, from now on Claude Code is the only editor. Lovable and Claude Code sync on the same branch, so never edit in both at once.
- `supabase init` if the folder does not exist, then `supabase start`. Needs Docker running.
- `.env.local` points to the local stack only: URL `http://127.0.0.1:54321` and the local anon key from `supabase status`.
- First migration with `supabase migration new init`, starting from `assets/init-migration.sql`. Three tables at most. RLS and policies in the same migration, always.
- Apply locally with `supabase db reset`. It is local by default. Never add `--linked`.
- Fake data only in `supabase/seed.sql`. Never copy production data into seeds.
- Generate types from the local database: `supabase gen types typescript --local > src/types/supabase.ts`.
- One client in `src/lib/supabase.ts`, every query in `src/lib/data.ts`. No component calls `supabase.from` directly.

### 25 to 45 min. Main flow, locally

- Build only the planned flow, end to end, against the local Supabase.
- Loading, empty and error states on every screen in the flow.
- Mobile first at 390px.
- Login, if any, with Supabase Auth. Nothing homemade.
- Check RLS with two users: one must not see the other's rows.
- Anything outside the plan goes to `ROADMAP.md`.

### 45 to 55 min. Production

This is the only block that touches remote systems. Go through the gate in `references/local-first.md` first.

1. `bash scripts/where-am-i.sh`. The linked Supabase ref and the Netlify site must match the plan. If not, stop.
2. `bash scripts/preflight.sh`. Must pass.
3. Database first. Show what will run, then apply with the user's OK:

```bash
supabase db push --dry-run
supabase db push
```

4. Copy `assets/netlify.toml` and `assets/generate-version.mjs` into `scripts/`. Add `"prebuild": "node scripts/generate-version.mjs"` to `package.json`. Put the project ref in the CSP `connect-src`.
5. Create and link the site, set variables with an explicit context, and deploy a preview:

```bash
netlify sites:create --name <name>
netlify env:set VITE_SUPABASE_URL <url> --context production deploy-preview
netlify env:set VITE_SUPABASE_ANON_KEY <key> --context production deploy-preview
netlify deploy --build
```

6. Run the full flow on the preview URL with a real signup.
7. Production only with the user's explicit OK: `netlify deploy --build --prod`.

### 55 to 60 min. Verify and close

- `curl -sS https://<site>/version.json` shows the expected commit.
- Security headers present with `curl -sI`.
- Custom domain: `dig <domain> A +short`, `dig www.<domain> CNAME +short`, then `curl -sSI https://<domain>` and `curl -sSI https://www.<domain>`. Both hosts must answer over valid HTTPS. A CNAME that resolves to `<site>.netlify.app.<domain>` was entered without a trailing dot.
- `README.md` with how to run it locally, `ROADMAP.md` with what was left out, `.claude/project-context.md` with a short overview: what it is, repos, URLs, Supabase ref and Netlify site, so the next Claude session starts with context.
- Commit and push.

## Not in one hour

Payments, transactional email, multi tenancy, i18n, a separate admin app, third-party integrations and DNS for a brand new domain. Each goes to the roadmap as one line.

## Rules

`references/local-first.md` has the full list with the reason behind each one. The ones that bite most often:

- Every schema change is a migration in the repo, tried locally first. Never edit the schema in the production dashboard.
- Never `supabase db reset --linked`, `supabase db push --include-seed` or `supabase config push` without the user reading exactly what it will do.
- Never a production URL or key in `.env.local`. Never the service role key in any `VITE_` variable.
- Database before web, preview before production, a person approves production.
- If a secret reaches git, rotate it. Deleting the commit is not enough.

`references/lessons.md` explains which real project each rule came from.
