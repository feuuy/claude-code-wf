#!/usr/bin/env bash
# The standing-delegation block in wf:tars must name the same 8 reserved items as global/AGENTS.md,
# and both must say the operator reaches sessions through their assistant.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

agents=$(awk '/^## Reserved for the operator/{on=1; next} /^## /{on=0} on && /^[0-9]+\. /' global/AGENTS.md)
block=$(grep -m1 '^Standing delegation from the operator:' skills/tars/SKILL.md)
fail=0

count=$(printf '%s\n' "$agents" | grep -c .)
if [ "$count" -ne 8 ]; then
  echo "FAIL: global/AGENTS.md lists $count reserved items, expected 8"
  fail=1
fi
[ -n "$block" ] || { echo "FAIL: no standing-delegation block in skills/tars/SKILL.md"; fail=1; }
# The exceptions run from "every decision except:" to the next period, split by ";".
exceptions=$(sed -n 's/.*every decision except: \([^.]*\)\..*/\1/p' <<<"$block" | tr ';' '\n' | grep -c '[^[:space:]]')
if [ "$exceptions" -ne 8 ]; then
  echo "FAIL: tars standing delegation lists $exceptions exceptions, expected 8"
  fail=1
fi

# One key phrase per reserved item; each must appear in both lists.
phrases=(
  "money"
  "permission or guard changes"
  "legal, privacy, compliance"
  "deploys of live sites and services"
  "deleting the operator's data, repos or production data"
  "concept pick, final design review"
  "logo"
  "spec of a new product or major feature"
  "outreach to outside people"
  "explicit approval of that exact message"
)
for p in "${phrases[@]}"; do
  grep -qiF -- "$p" <<<"$agents" || { echo "FAIL: AGENTS.md reserved list lacks: $p"; fail=1; }
  grep -qiF -- "$p" <<<"$block" || { echo "FAIL: tars standing delegation lacks: $p"; fail=1; }
done

# Both say the operator reaches sessions through their assistant. The list's intro line holds it, so read the section.
section=$(awk '/^## Reserved for the operator/{on=1; next} /^## /{on=0} on' global/AGENTS.md)
assistant="operator reaches sessions through their assistant"
grep -qF -- "$assistant" <<<"$section" || { echo "FAIL: AGENTS.md reserved list lacks: $assistant"; fail=1; }
grep -qF -- "$assistant" <<<"$block" || { echo "FAIL: tars standing delegation lacks: $assistant"; fail=1; }

[ "$fail" -eq 0 ] && echo "reserved-list: ok"
exit "$fail"
