#!/usr/bin/env bash
# Waits for a PR's checks to settle, quietly, so a Lead can run it in the background and be woken once.
# Usage: wf-wait.sh <pr-number> <owner/repo> [minutes]   (default 75)
# Polls `gh pr checks` every WF_WAIT_INTERVAL (60) seconds. Prints one summary at the end.
# Exit: 0 all passed, 1 a check failed, 8 timed out with checks pending, 2 usage or gh error.
set -uo pipefail
pr=${1:-}; repo=${2:-}; minutes=${3:-75}
interval=${WF_WAIT_INTERVAL:-60}
[[ $pr =~ ^[0-9]+$ && $repo == */* && $minutes =~ ^[0-9]+$ ]] || { echo "usage: wf-wait.sh <pr-number> <owner/repo> [minutes]" >&2; exit 2; }
deadline=$((SECONDS + minutes * 60))
while :; do
  out=$(gh pr checks "$pr" -R "$repo" --json name,bucket 2>&1)
  [[ $out == *"no checks reported"* ]] && out='[]'  # CI has not registered yet
  jq -e 'type == "array"' <<<"$out" >/dev/null 2>&1 || { echo "wf-wait: gh failed: $out" >&2; exit 2; }
  summary=$(jq -r 'map("\(.bucket)\t\(.name)") | .[]' <<<"$out")
  if jq -e 'length > 0 and all(.bucket != "pending")' <<<"$out" >/dev/null; then
    echo "$summary"
    jq -e 'any(.bucket == "fail" or .bucket == "cancel")' <<<"$out" >/dev/null && exit 1
    exit 0
  fi
  if ((SECONDS >= deadline)); then
    echo "$summary"; echo "wf-wait: timed out after $minutes min with checks pending" >&2; exit 8
  fi
  sleep "$interval"
done
