<p align="center"><img src="assets/logo.svg" width="96" alt="rapid-mvp"></p>

<h1 align="center">rapid-mvp</h1>

<p align="center">Plan and ship an MVP to production in under an hour on the Painted Birds stack (React, Vite, TypeScript, Tailwind 4, Supabase, Netlify) using Claude Code, optionally starting the UI in Lovable.</p>

## When it applies

Works local first, then production, with hard stops before anything that can leak data or break prod. Use when asked to "build an MVP", "quick prototype", "app in an hour", "start a new project", "validate an idea", "make a POC", "armar un MVP", or to combine Lovable with Claude Code and Netlify.

## Use it

Copy this folder into `.claude/skills/` in your project, or into `~/.claude/skills/` to use it in every project. Claude Code picks it up when the task fits, or you can ask for it by name.

## What is inside

| File |
|---|
| `SKILL.md` |
| `references/lessons.md` |
| `references/local-first.md` |
| `references/lovable-prompt.md` |
| `references/plan-template.md` |
| `references/stack.md` |
| `scripts/preflight.sh` |
| `scripts/where-am-i.sh` |
| `assets/generate-version.mjs` |
| `assets/init-migration.sql` |
| `assets/netlify.toml` |

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
