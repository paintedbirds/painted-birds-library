# Painted Birds stack

The stack our client products and sites share, from booking SaaS and e-commerce backoffices to marketing sites. We keep it the same on purpose, so patterns transfer between projects.

## Frontend

| Piece | Reference version | Why |
|---|---|---|
| React | 19 for new projects, 18 in older ones | The whole team knows it |
| Vite | 6 | Fast build, simple SPA for Netlify |
| TypeScript | 5.8, strict | Generated Supabase types |
| Tailwind CSS | 4 with `@tailwindcss/vite` | No config file, tokens in CSS |
| React Router | 7 | Routes and lazy loading |
| lucide-react | latest | Icons |
| framer-motion or motion | 11 or 12 | Only for real animation |
| Playwright | 1.x | Smoke tests against preview and production |

Tailwind 4 with Vite:

```ts
// vite.config.ts
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

export default defineConfig({ plugins: [react(), tailwindcss()] })
```

```css
/* src/index.css */
@import "tailwindcss";

@theme {
  --color-brand: #1f1e1b;
  --font-sans: "Inter", system-ui, sans-serif;
}
```

## Backend

- A Supabase project we own: Postgres, Auth, Storage and Edge Functions on Deno.
- Local stack with `supabase start` for all development. See `local-first.md`.
- Migrations in `supabase/migrations/`, named `YYYYMMDDHHMMSS_description.sql`, never edited after they ran on production.
- Types from the local database: `supabase gen types typescript --local > src/types/supabase.ts`.
- Edge Functions only for what cannot run in the browser: secrets, payments, email, webhooks.

## Layout

```
src/
  lib/supabase.ts     single client
  lib/data.ts         every query, one function per operation
  types/supabase.ts   generated
  pages/              one folder per route
  components/
supabase/
  migrations/
  functions/
  seed.sql            fake data only
scripts/generate-version.mjs
netlify.toml
.env.example
PLAN.md  README.md  ROADMAP.md
.claude/project-context.md
```

## Variables

| Variable | Local | Production |
|---|---|---|
| `VITE_SUPABASE_URL` | `.env.local`, `http://127.0.0.1:54321` | Netlify, with `--context` |
| `VITE_SUPABASE_ANON_KEY` | `.env.local`, from `supabase status` | Netlify, with `--context`. Public key, protected by RLS |
| Service role and third-party secrets | Never in the frontend | Supabase secrets for Edge Functions only |

## Deploy

Netlify with manual CLI deploys, no auto deploy from git, so production always goes through a person.

- `netlify deploy --build` for a preview.
- `netlify deploy --build --prod` for production, with approval.
- `version.json` generated on every build to know what is live.
- `index.html` and `version.json` never cached. `/assets/*` immutable.
