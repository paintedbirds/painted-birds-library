# Local first, then production

Most of our production scares came from the same mistake: a command that looked local ran against the real project, or a change went straight to production without passing through a local copy first. This file is the rule set. Claude must follow it and must warn the user, in plain words, before every step marked STOP.

## The model

| | Local | Production |
|---|---|---|
| Database | `supabase start` in Docker | The linked Supabase project |
| Env file | `.env.local` | Netlify variables only |
| Data | Fake rows from `supabase/seed.sql` | Real users. Never copied out |
| Who runs commands | Claude, freely | Claude proposes, the user approves each one |
| Reset | `supabase db reset` any time | Never |

Everything is built and tested locally. Production receives only migrations that already ran clean locally and a build that already worked on a preview.

## STOP: commands that can break production

Before running any of these, Claude stops, says what the command will do in one sentence, shows the exact command, and waits for an explicit yes. A yes earlier in the session does not cover a later run.

| Command | What can go wrong |
|---|---|
| `supabase db reset --linked` | Wipes the remote database and rebuilds it from migrations. All real data is gone. Never run it on production. |
| `supabase db push` | Applies migrations to the linked project. Always run `supabase db push --dry-run` first and show the list. |
| `supabase db push --include-seed` | Loads fake seed rows into production. Never on production. |
| `supabase config push` | Pushes local `config.toml` defaults to the real project. On one of our projects it turned off MFA and email confirmation in production. The prompt defaults to yes. Read the diff and fix `config.toml` first. |
| SQL in the production dashboard or SQL editor | The change exists in production but not in the repo, so local and production drift. Write a migration instead. |
| `netlify deploy --prod` | Publishes to the live site. Only after the same build was checked on a preview. |
| `netlify env:set` without `--context` | Sets the variable for every context, so previews hit the same backend as production. Say which contexts on purpose. |
| `git push --force` on `main` | Rewrites shared history. On path L it also rewrites what Lovable syncs. |

## Where am I pointing

Run `bash scripts/where-am-i.sh` before the first remote command in a session and again before deploying. It prints:

- the Supabase project ref the folder is linked to;
- the Supabase URL in `.env.local` and whether it is local or remote;
- the Netlify site the folder is linked to;
- the current git branch and whether the tree is clean.

If the linked ref or the site is not the one in `PLAN.md` or `.claude/project-context.md`, stop. Linking the wrong project is how a "local" reset becomes a production wipe.

## Environment files

- `.env.local` only ever holds the local stack values from `supabase status`. A production URL in `.env.local` makes every local experiment hit real data.
- `.env.example` is committed, with keys and empty values.
- `.env` and `.env.*` are in `.gitignore` before the first commit. Check with `git check-ignore .env.local`.
- The service role key never goes in a `VITE_` variable, a `.env` read by Vite, or frontend code. Vite ships every `VITE_` value to the browser.
- Secrets for Edge Functions live in Supabase secrets, not in Netlify and not in the repo.
- If any secret reaches a commit, even for a minute, rotate it in the provider. Removing the commit does not remove it from forks, caches or clones.

## Data

- Seeds are fake. No real names, emails, phones or addresses in `seed.sql`, even from a friendly client.
- Never dump production into local to debug. Reproduce with fake data. If there is truly no other way, ask the user, anonymize, and delete the dump after.
- Test RLS locally with at least two users before any real person signs up.

## Migrations

- Every schema change is a new file from `supabase migration new <name>`.
- Never edit a migration that already ran on production. Add a new one.
- Run `supabase db reset` locally after writing a migration, to prove the whole chain applies from zero.
- Destructive changes such as `drop table`, `drop column` or type changes go in their own migration, with a note on how to roll back, and only with the user's OK.
- After the first real user, a migration that deletes or rewrites data needs a backup first. Free tier projects have no point in time recovery.

## Lovable and the remote database

On path L, Lovable is connected to a remote Supabase project and runs its migrations there directly. That project is effectively production the moment a real user signs up.

- Before the first real user: Lovable may use the project. Its migrations still land in `supabase/migrations/`, so pull before working locally.
- After the first real user: disconnect Lovable from that project, or point Lovable at a separate dev project. From then on, schema changes only go through local migrations and `supabase db push`.
- Never approve a Lovable migration that creates a table without RLS and policies.

## Deploy order

1. `bash scripts/preflight.sh` passes.
2. `supabase db push --dry-run`, user approves, `supabase db push`.
3. Edge Functions, if any changed.
4. `netlify deploy --build` and test the preview against the production database.
5. User approves, `netlify deploy --build --prod`.
6. Verify `version.json`, headers and the domain.

Web before database breaks the live site for everyone until the migration lands. This happened to us on an e-commerce launch.

## When something already went wrong

1. Stop running commands. Do not try to fix production with more commands in a hurry.
2. Tell the user exactly what ran and against which project.
3. For a bad deploy, roll back the Netlify deploy from the dashboard first. It is instant.
4. For data loss, check Supabase backups in the dashboard before anything else.
5. For a leaked secret, rotate it, then clean history.
6. Write it down in `ROADMAP.md` or the project incidents file, with a guardrail so it cannot happen the same way twice.
