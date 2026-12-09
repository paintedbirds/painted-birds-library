#!/usr/bin/env bash
# Copyright 2026 Painted Birds
# SPDX-License-Identifier: Apache-2.0
# First static pass of a vibecoded audit.
# Usage: bash quick-scan.sh [repo-path]
# Touches nothing: reads the repo and prints signals to review by hand.

ROOT="${1:-.}"
cd "$ROOT" || exit 1

SRC_GLOBS=(--include=*.ts --include=*.tsx --include=*.js --include=*.jsx --include=*.mjs)
EXCLUDES=(--exclude-dir=node_modules --exclude-dir=dist --exclude-dir=build --exclude-dir=.next --exclude-dir=.git)

section() { printf '\n## %s\n' "$1"; }
hits() { grep -rnE "$1" . "${SRC_GLOBS[@]}" "${EXCLUDES[@]}" 2>/dev/null | head -"${2:-20}"; }
count() { grep -rnE "$1" . "${SRC_GLOBS[@]}" "${EXCLUDES[@]}" 2>/dev/null | wc -l | tr -d ' '; }

echo "# Quick scan: $(pwd)"

section "Phase 1. Project health"
for f in README.md .env.example; do
  [ -e "$f" ] && echo "ok   $f" || echo "MISS $f"
done
if [ -e .env ]; then
  git ls-files --error-unmatch .env >/dev/null 2>&1 && echo "FAIL .env is committed" || echo "ok   .env exists but is not in git"
fi
locks=$(ls package-lock.json pnpm-lock.yaml yarn.lock bun.lockb 2>/dev/null)
[ -n "$locks" ] && echo "ok   lockfile $locks" || echo "MISS lockfile"
if [ -f package.json ]; then
  deps=$(node -e 'const p=require("./package.json");console.log(Object.keys(p.dependencies||{}).length+Object.keys(p.devDependencies||{}).length)' 2>/dev/null)
  echo "info direct dependencies: ${deps:-?}"
  node -e 'const n=require("./package.json").name||"";if(/figma|make-file|lovable|bolt|vite-react-typescript-starter/i.test(n))console.log("FAIL package.json name looks generated: "+n)' 2>/dev/null
fi
if git rev-parse --git-dir >/dev/null 2>&1; then
  leaks=$(git log -p --all 2>/dev/null | grep -E '^\+' | grep -E '(sk_live_[A-Za-z0-9]{10,}|[A-Z0-9_]*(SERVICE_ROLE|SECRET|PRIVATE_KEY|API_KEY|TOKEN)[A-Z0-9_]*\s*[=:]\s*["'"'"']?[A-Za-z0-9_.-]{16,})' | grep -viE 'example|your[_-]|xxx|<' | head -5)
  [ -n "$leaks" ] && { echo "FAIL possible secrets in git history:"; echo "$leaks" | cut -c1-160; } || echo "ok   no obvious secrets in git history"
fi

section "Phase 2. Security"
echo "service_role in code:"
hits 'service_role|SERVICE_ROLE' | cut -c1-160
echo
echo "VITE_ or NEXT_PUBLIC_ variables that look like secrets:"
grep -rhoE '(VITE|NEXT_PUBLIC)_[A-Z0-9_]*(SECRET|SERVICE|PRIVATE|TOKEN)[A-Z0-9_]*' . "${SRC_GLOBS[@]}" "${EXCLUDES[@]}" --include=.env* 2>/dev/null | sort -u
echo
echo "Open CORS:"
hits "Access-Control-Allow-Origin['\"]?\s*[:,]\s*['\"]\*|origin:\s*['\"]\*" 10 | cut -c1-160
echo
echo "Bypass through query param or mock mode:"
hits 'mock\s*===?\s*["'"'"']?true|searchParams\.get\(["'"'"'](mock|debug|bypass)' 10 | cut -c1-160
echo
echo "Rate limiting: $(count 'rate.?limit|ratelimit|RateLimit') mentions"

section "Phase 3. Database"
[ -d supabase/migrations ] && echo "ok   supabase/migrations with $(ls supabase/migrations | wc -l | tr -d ' ') files" || echo "MISS supabase/migrations"
ls src/lib/database.types.ts src/types/supabase.ts src/integrations/supabase/types.ts 2>/dev/null | sed 's/^/ok   generated types /'
echo "select('*'): $(count "select\((['\"])\*\1\)|select\(\)") calls"
hits "select\((['\"])\*\1\)" 10 | cut -c1-160

section "Phase 4. Edge Functions"
if [ -d supabase/functions ]; then
  for d in supabase/functions/*/; do
    n=$(basename "$d"); [ "$n" = "_shared" ] && continue
    t=$(grep -rlE 'AbortController|AbortSignal\.timeout|signal:' "$d" 2>/dev/null | wc -l | tr -d ' ')
    z=$(grep -rlE "from ['\"].*zod" "$d" 2>/dev/null | wc -l | tr -d ' ')
    f=$(grep -rcE 'fetch\(' "$d" 2>/dev/null | awk -F: '{s+=$2} END {print s+0}')
    echo "fn $n: fetch=$f timeouts=$t zod=$z"
  done
  echo
  echo "error.message returned to the client:"
  grep -rnE 'error\.(message|details)' supabase/functions 2>/dev/null | grep -iE 'json|Response|return' | head -10 | cut -c1-160
else
  echo "no supabase/functions"
fi

section "Phase 5. Frontend"
echo "useEffect: $(count 'useEffect\(') | supabase.from in components: $(grep -rlE 'supabase\s*\.\s*from\(' . --include=*.tsx --include=*.jsx "${EXCLUDES[@]}" 2>/dev/null | wc -l | tr -d ' ') files"
ls -d src/lib/dal.ts src/dal.ts src/lib/api.ts src/api.ts src/services 2>/dev/null | sed 's/^/ok   data layer /'
grep -qE '"(@tanstack/react-query|swr)"' package.json 2>/dev/null && echo "ok   client data cache present" || echo "MISS React Query or SWR"
echo "Files over 600 lines:"
find . \( -name node_modules -o -name dist -o -name .git \) -prune -o \( -name '*.tsx' -o -name '*.ts' \) -type f -print 2>/dev/null | xargs wc -l 2>/dev/null | awk '$1>600 && $2!="total"' | sort -rn | head -10

section "Phase 6. Integrations and dead code"
echo "console.log: $(count 'console\.log\(') | TODO/FIXME: $(count 'TODO|FIXME')"
if [ -f .env.example ] || [ -f .env ]; then
  echo "Declared variables not used in code:"
  for v in $(grep -hoE '^[A-Z][A-Z0-9_]+' .env.example .env 2>/dev/null | sort -u); do
    grep -rqF "$v" . "${SRC_GLOBS[@]}" "${EXCLUDES[@]}" --include=*.toml --include=*.json 2>/dev/null || echo "  $v"
  done
fi

section "Phase 7. Observability"
grep -qE '"@sentry/|logflare|posthog|datadog' package.json 2>/dev/null && echo "ok   error tracking present" || echo "MISS error tracking"

echo
echo "Done. This is only the static pass. Phases 3 and 4 need access to the Supabase project."
