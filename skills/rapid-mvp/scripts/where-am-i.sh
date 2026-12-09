#!/usr/bin/env bash
# Copyright 2026 Painted Birds
# SPDX-License-Identifier: Apache-2.0
# Shows where this folder points before running anything remote.
# Usage: bash where-am-i.sh [repo-path]
# Read only. Runs no remote command that changes anything.

ROOT="${1:-.}"
cd "$ROOT" || exit 1

line() { printf '%-22s %s\n' "$1" "$2"; }

echo "# Where am I: $(pwd)"
echo

for tool in node git supabase netlify docker; do
  if command -v "$tool" >/dev/null 2>&1; then line "$tool" "ok"; else line "$tool" "MISSING"; fi
done
docker info >/dev/null 2>&1 && line "docker daemon" "running" || line "docker daemon" "not running, local Supabase will not start"

echo
branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
if [ -n "$branch" ]; then
  dirty=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  line "git branch" "$branch"
  line "uncommitted files" "$dirty"
else
  line "git" "not a repo"
fi

echo
ref=$(cat supabase/.temp/project-ref 2>/dev/null)
line "supabase linked ref" "${ref:-not linked}"
if curl -s --max-time 2 http://127.0.0.1:54321 >/dev/null 2>&1; then
  line "local supabase" "running on 127.0.0.1:54321"
else
  line "local supabase" "not running"
fi

for f in .env.local .env; do
  [ -f "$f" ] || continue
  url=$(grep -E '^VITE_SUPABASE_URL=' "$f" | cut -d= -f2-)
  case "$url" in
    *127.0.0.1*|*localhost*) where="local" ;;
    "") where="empty" ;;
    *) where="REMOTE" ;;
  esac
  line "$f" "VITE_SUPABASE_URL is $where ${url}"
  [ "$f" = ".env.local" ] && [ "$where" = "REMOTE" ] && echo "WARNING .env.local points to a remote project. Local experiments will hit real data."
  grep -qiE '^VITE_[A-Z_]*(SERVICE_ROLE|SECRET)' "$f" && echo "WARNING $f has a VITE_ secret. Vite ships it to the browser."
  git ls-files --error-unmatch "$f" >/dev/null 2>&1 && echo "WARNING $f is tracked by git. Remove it and rotate every key in it."
done

echo
if [ -f .netlify/state.json ]; then
  site=$(node -e 'console.log(require("./.netlify/state.json").siteId||"")' 2>/dev/null)
  line "netlify site id" "${site:-unknown}"
  name=$(netlify status --json 2>/dev/null | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const j=JSON.parse(s);console.log((j.siteData&&j.siteData["site-name"])||"")}catch{console.log("")}})')
  [ -n "$name" ] && line "netlify site name" "$name"
else
  line "netlify" "not linked"
fi

echo
echo "Compare the Supabase ref and Netlify site with PLAN.md or .claude/project-context.md before any remote command."
