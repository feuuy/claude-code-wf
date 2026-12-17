#!/usr/bin/env bash
# Each agents/*.md model and effort must match its row in the wf:lead Roles table,
# and each agent row must name an agent file.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

fail=0
# Rows whose Agent column is `wf:<name>`: prints "<name>|<model, effort>".
rows=$(awk -F'|' '/^## Roles/{on=1; next} /^## /{on=0}
  on && $4 ~ /`wf:[a-z-]+`/ { a=$4; m=$5; gsub(/[ `]|wf:/, "", a); gsub(/^ +| +$/, "", m); print a "|" m }' skills/lead/SKILL.md)
[ -n "$rows" ] || { echo "FAIL: no agent rows in the wf:lead Roles table"; fail=1; }

# frontmatter <file> <key>: prints the key's value from the leading --- block.
frontmatter() { awk -v k="$2" 'NR==1 && /^---$/{on=1; next} on && /^---$/{exit} on && $0 ~ "^" k ":" {sub("^" k ":[ ]*", ""); print}' "$1"; }

for f in agents/*.md; do
  name=$(basename "$f" .md)
  row=$(grep "^$name|" <<<"$rows" | head -n 1)
  if [ -z "$row" ]; then echo "FAIL: $f has no row in the wf:lead Roles table"; fail=1; continue; fi
  # "Sonnet 5.5, high" -> claude-sonnet-5-5 and high.
  cell=${row#*|}
  family=$(awk '{print tolower($1)}' <<<"$cell")
  version=$(awk '{sub(",", "", $2); gsub(/\./, "-", $2); print $2}' <<<"$cell")
  want_model="claude-$family-$version"
  want_effort=${cell##*, }
  have_model=$(frontmatter "$f" model)
  have_effort=$(frontmatter "$f" effort)
  [ "$have_model" = "$want_model" ] || { echo "FAIL: $f model $have_model, table says $want_model"; fail=1; }
  [ "$have_effort" = "$want_effort" ] || { echo "FAIL: $f effort $have_effort, table says $want_effort"; fail=1; }
done
while IFS='|' read -r name _; do
  [ -z "$name" ] || [ -f "agents/$name.md" ] || { echo "FAIL: Roles row wf:$name has no agents/$name.md"; fail=1; }
done <<<"$rows"

[ "$fail" -eq 0 ] && echo "roles: $(grep -c . <<<"$rows") agents match" || exit 1
