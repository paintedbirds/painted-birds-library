# Lovable prompt

Fill it in from the plan and paste it as the first message of a new Lovable project. It is written so the UI Lovable generates fits our stack and Claude Code can continue without rewriting it.

```
Build the UI for <name>: <problem in one sentence>.

Only one flow matters for this version:
1. <step>
2. <step>
3. <step>

Screens:
- <route>: <what it shows>
- <route>: <what it shows>

Tech rules:
- React with TypeScript, Vite, Tailwind CSS, React Router.
- Mobile first at 390px wide, then desktop.
- Every screen has loading, empty and error states.
- Put all data access in src/lib/data.ts, one exported function per operation. Components never call the database directly.
- Use mock data inside src/lib/data.ts for now. We will connect Supabase in the next step.
- No auth bypasses, no mock query params, no hardcoded users.
- Name the package "<name>" in package.json.

Visual direction: <2 or 3 concrete references or adjectives, for example "editorial, lots of white, one sans typeface, olive green accent">.
Real copy in <language and variant, for example Rioplatense Spanish or US English>, no lorem ipsum.
```

## After the first result

1. Connect GitHub from Lovable. Sync goes both ways on a single branch, the default branch unless changed.
2. Connect the Supabase project we own, not Lovable's built-in backend.
3. Lovable runs schema changes directly on that remote project and saves them in `supabase/migrations/`. Approve only migrations that ship RLS and policies.
4. Read the "Lovable and the remote database" section in `local-first.md`. Once a real user exists, Lovable must not touch that project.
5. Clone the repo locally. From here Claude Code edits. To go back to Lovable, push everything local first, then do not touch local until you pull.
6. Check `package.json`: package name, unused dependencies, scripts.
