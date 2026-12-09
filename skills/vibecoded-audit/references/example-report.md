# Sample Booking App: Codebase Audit

This is a fictional example. The product, the files and the findings are invented to show the format of a report.

**Date:** 2026-01-15
**Auditor:** Painted Birds
**Playbooks applied:** `initial-codebase-audit.md`, `owasp-checklist.md`
**Scope:** an admin panel and a customer booking app sharing one Supabase project

---

## Executive Summary

2 High, 2 Medium, 2 Low findings. No Critical findings: the service role key never reaches the frontend, security headers are deployed, and every API route validates the JWT on the server.

The two urgent topics: an AI endpoint any logged in role can call, and public booking endpoints with no rate limiting.

**Pass rate by phase:** Project Health 5/7 | Security 8/10 | Database 4/5 | Edge Functions 4/7 | Frontend 3/6 | Integrations 2/4 | Observability 0/3

---

## Passed Checks

| Item | Notes |
|---|---|
| HTTP security headers | HSTS, CSP, X-Frame-Options, X-Content-Type-Options, Referrer-Policy and Permissions-Policy on both apps |
| Service role key never in frontend | Not in any `VITE_` variable, absent from the build output |
| JWT validated server-side | Every edge function route validates the token, no trust in client claims |
| Lockfile committed | Present in both projects |
| Supabase Auth used | No homemade auth or session tables |
| Soft deletes | `deleted_at` pattern, no hard deletes on user data |
| Single data access layer | Queries do not live inside components |

---

## High Findings

| ID | Finding | Location | Impact | Recommended Fix |
|---|---|---|---|---|
| H1 | AI summary endpoint allows any role | admin edge function, `/ai/summary` route | A staff member can read owner level analytics | Check the role before running the query and return 403 otherwise |
| H2 | No rate limiting on public booking endpoints | booking edge function, availability and create appointment routes | Slot generation is CPU heavy, so a script can degrade the service | Rate limit by IP and add a cache for availability |

---

## Medium Findings

| ID | Finding | Location | Impact | Recommended Fix |
|---|---|---|---|---|
| M1 | One 1500 line component holds the whole booking flow | booking app root component | Adding a step or auth behavior is risky | Split into one component per step and move state to a small store |
| M2 | Session timeout lives in localStorage | booking app root component | Clearing storage extends the session silently | Enforce the timeout from the token expiry on the server |

---

## Low Findings

| ID | Finding | Location | Notes |
|---|---|---|---|
| L1 | `.env` committed | admin panel root | Holds only public keys, but it sets a bad precedent. Move variables to the hosting dashboard and add `.env` to `.gitignore` |
| L2 | No error tracking | both projects | Edge function errors only reach the console. Add an error tracker |

---

## 12-Factor Violations

| Factor | Finding | ID |
|---|---|---|
| III, Config | `.env` committed to source | L1 |
| XI, Logs | `console.log` only, logs are not aggregated or searchable | L2 |

---

## Recommended Prioritization

**Fix before the next demo:**
- H1

**Fix in the next sprint:**
- H2, M2

**Backlog:**
- M1, L1, L2
