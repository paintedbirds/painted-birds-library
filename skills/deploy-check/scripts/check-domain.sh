#!/usr/bin/env bash
# Copyright 2026 Painted Birds
# SPDX-License-Identifier: Apache-2.0
# Checks that a Netlify domain is really ready after a deploy.
# Usage: bash check-domain.sh client.com [site.netlify.app]
# Read only: dig and curl. Changes nothing.

DOMAIN="${1:?Usage: bash check-domain.sh client.com [site.netlify.app]}"
NETLIFY_HOST="$2"
NETLIFY_APEX_IP="75.2.60.5"
fail=0

ok()   { echo "ok    $1"; }
bad()  { echo "FAIL  $1"; fail=1; }
info() { echo "info  $1"; }

echo "# $DOMAIN"
echo

ns=$(dig "$DOMAIN" NS +short | tr '\n' ' ')
info "NS: ${ns:-no answer}"
echo "$ns" | grep -qi 'nsone\|netlify' && info "model: Netlify DNS" || info "model: external DNS"

a=$(dig "$DOMAIN" A +short | tr '\n' ' ')
info "apex A: ${a:-no answer}"
if ! echo "$ns" | grep -qi 'nsone\|netlify'; then
  echo "$a" | grep -q "$NETLIFY_APEX_IP" && ok "apex points to $NETLIFY_APEX_IP" || bad "apex does not point to $NETLIFY_APEX_IP"
fi

aaaa=$(dig "$DOMAIN" AAAA +short | tr '\n' ' ')
[ -n "$aaaa" ] && info "apex AAAA: $aaaa check whether Netlify asked for them"

cname=$(dig "www.$DOMAIN" CNAME +short)
info "www CNAME: ${cname:-none}"
if echo "$cname" | grep -q "\.$DOMAIN\.\?$"; then
  bad "www CNAME entered as a relative value: $cname. Enter it with a trailing dot"
fi
if [ -n "$NETLIFY_HOST" ] && [ -n "$cname" ]; then
  echo "$cname" | grep -q "^$NETLIFY_HOST\.\?$" && ok "www points to $NETLIFY_HOST" || bad "www does not point to $NETLIFY_HOST"
fi

echo
for host in "$DOMAIN" "www.$DOMAIN"; do
  out=$(curl -sSI --max-time 15 "https://$host" 2>&1)
  if echo "$out" | grep -q '^curl:'; then
    bad "https://$host $(echo "$out" | grep '^curl:' | head -1)"
  else
    code=$(echo "$out" | head -1 | tr -d '\r')
    loc=$(echo "$out" | grep -i '^location:' | tr -d '\r' | cut -d' ' -f2)
    ok "https://$host $code${loc:+ -> $loc}"
  fi
done

echo
cc=$(curl -sSI --max-time 15 "https://$DOMAIN/" 2>/dev/null | grep -i '^cache-control:' | tr -d '\r')
info "index ${cc:-no cache-control}"
echo "$cc" | grep -qiE 'no-cache|no-store|max-age=0' || bad "index.html without no-cache. Users will see old builds"

ver=$(curl -sS --max-time 15 "https://$DOMAIN/version.json" 2>/dev/null)
if echo "$ver" | grep -q '{'; then
  ok "version.json: $(echo "$ver" | tr -d '\n' | cut -c1-160)"
else
  info "no version.json on the final domain"
fi

for f in robots.txt sitemap.xml; do
  body=$(curl -sS --max-time 15 "https://$DOMAIN/$f" 2>/dev/null)
  [ -z "$body" ] && { info "no $f"; continue; }
  echo "$body" | grep -qiE 'localhost|127\.0\.0\.1|example\.com|netlify\.app' && bad "$f mentions localhost, example.com or netlify.app" || ok "$f uses the final domain"
done

echo
[ $fail -eq 0 ] && echo "Domain ready." || echo "Problems found. See references/domain-dns-ssl-netlify.md"
exit $fail
