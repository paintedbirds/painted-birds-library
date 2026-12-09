<p align="center"><img src="assets/banner-library.png" alt="Painted Birds Library" width="100%"></p>

# Painted Birds Library

Claude Code skills from Painted Birds, a design and development studio. Each one comes from real client work and works on any project.

Licensed under [Apache-2.0](LICENSE). See [NOTICE](NOTICE).

## Skills

| Skill | Use for |
|---|---|
| [`rapid-mvp`](skills/rapid-mvp/SKILL.md) | Plan and ship an MVP to production in under an hour on React, Vite, TypeScript, Tailwind and Supabase |
| [`vibecoded-audit`](skills/vibecoded-audit/SKILL.md) | Audit a codebase built with AI tools (Lovable, Bolt, Claude, Cursor) on React, Supabase and Netlify, and write the report |
| [`deploy-check`](skills/deploy-check/SKILL.md) | Go to production without surprises: backend first, live data, public errors, DNS and SSL |
| [`human-writing`](skills/human-writing/SKILL.md) | Write, audit or rewrite copy so it does not sound AI generated, in English or Spanish |
| [`geo-aeo`](skills/geo-aeo/SKILL.md) | Write or rewrite content so AI engines cite it and answer boxes feature it |

## Use a skill

Copy the skill folder into `.claude/skills/` in your project, or into `~/.claude/skills/` to use it everywhere. Claude Code picks it up when the task fits.

## Agents

Role specialists named after birds. Copy a file from `agents/` into `.claude/agents/` in your project.

| Agent | Role | Use for |
|---|---|---|
| `owl-pm` | Product manager | Plan features, write user stories, sync roadmap and Notion |
| `hummingbird-designer` | Designer | Design screens, review UI consistency, create components |
| `weaver-backend` | Backend | Supabase queries, migrations, RLS, edge functions |
| `magpie-reviewer` | Reviewer | Review PRs and diffs, catch bugs before deploy |
| `swift-deployer` | Deployer | Ship features, Gitflow or trunk-based merges, deploy and verify |
| `goose-install-guard` | Security gate | Research a package, tool, model or script before it gets installed on a server. Never installs |

Agents hold no project data. Each project keeps its facts in `.claude/project-context.md`. Agents look for it in the current directory and its parents, and read `## Overview` plus their own section:

```markdown
# <Project> project context
## Overview
## Product (owl-pm)
## Design system (hummingbird-designer)
## Backend (weaver-backend)
## Review (magpie-reviewer)
## Deploy (swift-deployer)
```

If a project has none, the agent asks and offers to create it.

## Routines

`routines/project-health.md` has six templates for scheduled cloud runs: security audit, daily build, roadmap digest, production health, maintenance and branch review. Fill in the placeholders, then in Claude Code say "Read <file> and create these routines with RemoteTrigger".

More skills will be added here one at a time.
