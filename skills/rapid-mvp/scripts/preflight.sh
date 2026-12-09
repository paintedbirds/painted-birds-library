#!/usr/bin/env bash
# Copyright 2026 Painted Birds
# SPDX-License-Identifier: Apache-2.0
# Quick check before an MVP goes to production.
# Usage: bash preflight.sh [repo-path]
# Read only, except `npm run build`, which writes dist/.

ROOT="${1:-.}"
cd "$ROOT" || exit 1
fail=0
ok()  { echo "ok    $1"; }
bad() { echo "FAIL  $1"; fail=1; }
LOG=$(mktemp)

echo "# MVP preflight: $(pwd)"
echo

# Repo
[ -f .env.example ] && ok ".env.example" || bad "missing .env.example"
for f in .env .env.local .env.production; do
  [ -f "$f" ] || continue
  git ls-files --error-unmatch "$f" >/dev/null 2>&1 && bad "$f is tracked by git. Remove it and rotate every key in it" || ok "$f not tracked"
done
git check-ignore -q .env.local 2>/dev/null && ok ".gitignore covers .env.local" || bad ".gitignore does not cover .env.local"
[ -d supabase ] && { git check-ignore -q supabase/.temp 2>/dev/null && ok ".gitignore covers supabase/.temp" || bad ".gitignore does not cover supabase/.temp"; }
for f in README.md ROADMAP.md netlify.toml; do [ -f "$f" ] && ok "$f" || bad "missing $f"; done
[ -f .claude/project-context.md ] && ok ".claude/project-context.md" || bad "missing .claude/project-context.md"

name=$(node -e 'console.log(require("./package.json").name||"")' 2>/dev/null)
echo "$name" | grep -qiE 'figma|make-file|vite-project|vite-react|lovable|gptengineer|^my-app$' && bad "generic package.json name: $name" || ok "package.json name: $name"

# Env files
if [ -f .env.local ]; then
  url=$(grep -E '^VITE_SUPABASE_URL=' .env.local | cut -d= -f2-)
  case "$url" in
    *127.0.0.1*|*localhost*|"") ok ".env.local points to local Supabase" ;;
    *) bad ".env.local points to a remote project: $url. Local work must use the local stack" ;;
  esac
fi
grep -lqE '^VITE_[A-Z_]*(SERVICE_ROLE|SECRET)' .env* 2>/dev/null && bad "a VITE_ variable holds a secret. Vite ships it to the browser"

# Supabase
if [ -d supabase ]; then
  migs=$(ls supabase/migrations/*.sql 2>/dev/null | wc -l | tr -d ' ')
  [ "$migs" -gt 0 ] && ok "$migs migrations" || bad "no migrations in supabase/migrations"
  for f in supabase/migrations/*.sql; do
    [ -f "$f" ] || continue
    for t in $(grep -oiE 'create table (if not exists )?(public\.)?[a-z_]+' "$f" | awk '{print $NF}' | sed 's/public\.//'); do
      grep -qiE "alter table (public\.)?$t enable row level security" supabase/migrations/*.sql || bad "table $t has no RLS"
      grep -qiE "create policy [^;]* on (public\.)?$t" supabase/migrations/*.sql || bad "table $t has no policies"
    done
  done
  grep -rqE 'kv_store_|make-server-' supabase 2>/dev/null && bad "generated artifacts in supabase/"
  if [ -f supabase/seed.sql ]; then
    real=$(grep -oiE '[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}' supabase/seed.sql | grep -viE '@(example\.(com|org)|test\.com|demo\.)' | head -3)
    [ -n "$real" ] && bad "seed.sql has emails that look real: $(echo $real | tr '\n' ' ')"
  fi
else
  echo "info  no supabase folder"
fi

# Code
src_hits() { grep -rnE "$1" src --include=*.ts --include=*.tsx 2>/dev/null | head -5; }
h=$(src_hits 'service_role|SERVICE_ROLE'); [ -n "$h" ] && { bad "service role in src:"; echo "$h" | sed 's/^/      /'; } || ok "no service role in src"
h=$(src_hits "mock=true|searchParams\.get\(['\"](mock|bypass|debug)"); [ -n "$h" ] && { bad "auth bypass via query param:"; echo "$h" | sed 's/^/      /'; } || ok "no query param bypass"
h=$(src_hits 'https://[a-z0-9]{20}\.supabase\.co'); [ -n "$h" ] && { bad "hardcoded Supabase URL in src, use VITE_SUPABASE_URL:"; echo "$h" | sed 's/^/      /'; }
h=$(grep -rlE 'supabase\s*\.\s*from\(' src --include=*.tsx 2>/dev/null | head -5); [ -n "$h" ] && { bad "components query the database directly:"; echo "$h" | sed 's/^/      /'; } || ok "queries live outside components"
big=$(find src -name '*.tsx' -type f 2>/dev/null | xargs wc -l 2>/dev/null | awk '$1>400 && $2!="total"{print $2" "$1}')
[ -n "$big" ] && { echo "info  components over 400 lines:"; echo "$big" | sed 's/^/      /'; }

# Netlify
if [ -f netlify.toml ]; then
  grep -q '<PROJECT_REF>' netlify.toml && bad "netlify.toml still has <PROJECT_REF>"
  grep -q 'Content-Security-Policy' netlify.toml && ok "CSP" || bad "netlify.toml has no CSP"
  grep -qE 'from *= *"/\*"' netlify.toml && ok "SPA fallback" || bad "netlify.toml has no SPA fallback"
fi
grep -q '"prebuild"' package.json 2>/dev/null && ok "prebuild generates version.json" || bad "missing prebuild with generate-version"

# Build
echo
if npm run build >"$LOG" 2>&1; then
  ok "npm run build"
  [ -f dist/version.json ] && ok "dist/version.json" || bad "build has no version.json"
  grep -rqE 'localhost:[0-9]+|127\.0\.0\.1' dist 2>/dev/null && bad "dist points to localhost. Production build used local env" || ok "dist has no localhost"
else
  bad "npm run build failed. See $LOG"
fi

echo
[ $fail -eq 0 ] && echo "Ready for a preview deploy." || echo "Fix the failures before publishing."
exit $fail
