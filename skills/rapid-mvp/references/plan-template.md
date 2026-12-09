# PLAN: <project name>

Date: <YYYY-MM-DD>
Path: <L: Lovable + Claude Code | C: Claude Code only>
Goal: live in production in 60 minutes.

## Problem

<One sentence: what it solves and for whom.>

## Demo flow

<The single flow that must work end to end, step by step.>

1. <step>
2. <step>
3. <step>

## Users and access

- Login: <yes or no>
- Roles: <list, or "just one">

## Data

Three tables at most.

| Table | Key columns | Who reads | Who writes |
|---|---|---|---|
| <table> | <id, ..., created_at> | <role> | <role> |

## Screens

| Route | Shows | Empty state |
|---|---|---|
| `/` | <...> | <...> |

## Time boxes

| Block | Minutes | Deliverable |
|---|---|---|
| Base | 0 to 10 | Supabase project created, repo on the stack, `.gitignore` ready |
| Data, local | 10 to 25 | Migration with RLS applied locally, seed, types, data layer |
| Flow, local | 25 to 45 | Demo flow working against local Supabase, RLS checked with two users |
| Production | 45 to 55 | `db push` approved, preview tested, production approved |
| Close | 55 to 60 | version.json, headers, README, ROADMAP, project-context |

## Out of scope

- <what goes to the roadmap>

## Infra

| | Value |
|---|---|
| Supabase project | <name>, ref <ref>, region <region> |
| Netlify site | <name> |
| Domain | <none, or a domain already pointed> |
| Repo | <org/name> |

`where-am-i.sh` must show this exact Supabase ref and Netlify site before any remote command.
