#!/usr/bin/env bash
# Copyright 2026 Painted Birds
# SPDX-License-Identifier: Apache-2.0
# Flags mechanical AI writing tells in a text file: dashes, chatbot leftovers, filler and stock phrases.
# Usage: bash scan.sh <file> [more files]
# Read only. Structure, voice and invented facts still need a human read.

if [ "$#" -eq 0 ]; then
  echo "usage: bash scan.sh <file> [more files]" >&2
  exit 2
fi

found=0

check() {
  local label="$1" pattern="$2" file="$3" hits
  hits=$(grep -n -i -E "$pattern" "$file")
  if [ -n "$hits" ]; then
    found=1
    echo "== $label"
    echo "$hits" | sed 's/^/   /'
  fi
}

for f in "$@"; do
  if [ ! -r "$f" ]; then
    echo "cannot read $f" >&2
    found=1
    continue
  fi
  echo "# $f"
  check "dashes" "—|–" "$f"
  check "chatbot leftovers" "great question|hope this helps|as an ai|excelente pregunta|espero que (te|le) sirva|como modelo de lenguaje" "$f"
  check "filler intensifiers" "\b(truly|genuinely|really|definitely)\b|de verdad|realmente|sin duda|definitivamente" "$f"
  check "formal transitions" "\b(moreover|furthermore|additionally|indeed)\b|asimismo|cabe destacar|es importante mencionar|en este sentido" "$f"
  check "stock openers" "in today's|in the world of|ever-evolving|en el mundo actual|en la era digital|hoy m[aá]s que nunca" "$f"
  check "brand filler" "\b(leverage|empower|seamless|unlock|elevate|delve|tapestry|testament to|next level)\b|potenciar|impulsar|soluciones a medida|experiencias [uú]nicas|siguiente nivel" "$f"
  check "not X but Y" "not (just|only|merely) .*(but|it's|it is)|no es solo .*(es|sino)|no se trata de .* sino" "$f"
  check "question then answer" "(^|[.!:] |¿)[^?.!¿]{1,15}\?[[:space:]]+[^.?!¿]{1,40}\." "$f"
  check "closing summary" "in short|at the end of the day|en resumen|al final del d[ií]a|en definitiva" "$f"
done

if [ "$found" -eq 0 ]; then
  echo "no mechanical tells found. Still read it for threes, invented facts and voice."
fi
exit "$found"
