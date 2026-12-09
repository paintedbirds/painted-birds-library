---
name: vibecoded-audit
description: Audit codebases built with AI tools (Lovable, Bolt, Claude, Cursor, Figma Make) on React + Supabase + Netlify, using the Painted Birds audit method. Use when asked to audit a client repo, run a technical diagnosis, check whether a "vibecoded" app is ready to scale, prepare a findings report for a client, or when someone mentions "audit", "codebase review", "health check", "RLS" or "is this ready for production" about someone else's project.
license: Apache-2.0. Copyright 2026 Painted Birds. See LICENSE and NOTICE.
---

# Vibecoded Audit

First pass audit for startups that built their product with AI tools. The goal is to find the highest impact issues fast, not to be exhaustive. The deliverable is a prioritized report the client can act on.

## Before starting

Confirm with the user:

1. Which repos are in scope. Usually several sharing one Supabase project.
2. Whether there is access to the Supabase project through the CLI or MCP. Without it, phases 3 and 4 are partial and the report must say so.
3. The production URL, if any.

The audit is read only. Do not fix anything during the audit unless the user asks.

## Flow

1. Run `bash scripts/quick-scan.sh <repo>` on each repo. It gives the static signals for all 7 phases in a minute.
2. Walk `references/initial-codebase-audit.md` phase by phase. The scan only points where to look. Confirm every finding by reading the code and record it as `file:line`.
3. Compare against `references/vibecoded-anti-patterns.md`. The 11 patterns show up in almost every vibecoded product.
4. For security, use `references/owasp-checklist.md` as the full checklist.
5. With Supabase linked, run the `supabase inspect db` suite and the RLS queries from phase 2. Read only. Never run a write or a reset against a client project.
6. With a production URL, check security headers and `index.html` caching with `curl -sSI`.
7. Write the report.

## Severity

| Severity | Definition |
|---|---|
| Critical | Security hole, data exposure, or active data loss |
| High | Will degrade the experience at twice the current load, or a real data bug |
| Medium | Code quality or architecture that slows development |
| Low | Cleanup, dead code, missing docs |

Phase 3 thresholds: cache hit under 99% is High. A query with mean over 100ms is High. No migrations is High. An unused index is Medium.

## Report

Follow `references/example-report.md`, a fictional example of the format:

1. Header with date, scope and playbooks applied.
2. Executive summary: count by severity, the 2 or 3 most urgent topics and why.
3. Pass rate by phase.
4. Checks that passed. They matter: they show the client everything was reviewed, not only what is broken.
5. Findings tables by severity with ID, finding, location, impact and recommended fix. IDs prefixed C1, H1, M1, L1.
6. 12-Factor violations, referencing finding IDs.
7. Prioritization in three tiers: before the next demo, next sprint, backlog.

Also produce a one page short version, `<client>-audit-<YYYY-MM>-quickref.md`, one line per finding.

Ask the user where to save both files, named `<client>-audit-<YYYY-MM>.md` and the quickref.

## Rules

- Every finding has a concrete location. Without `file:line` it does not go in the report.
- The recommended fix must be actionable. One line of code beats a paragraph of theory.
- Do not inflate severity. A committed `.env` with public keys is Low, not Critical.
- Say what could not be reviewed and why.
- The client reads Critical and High first. Medium and Low come after.
