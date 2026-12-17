#!/usr/bin/env bash
# Runs Impeccable's anti-slop detector (wf:standards references/ui.md, Anti-slop checklist) on UI source and pages.
# Usage:
#   wf-detect.sh [--src <dir>]... [--url <base-url> [<route> ...]]
#     --src   source directory to scan without a browser (repeatable; default: the ones of
#             app src components that exist in the current directory)
#     --url   base URL of a running app; each route (default /) is scanned at 390x844 and 1440x900
# Exit: 0 clean, 2 findings, 1 a target could not be scanned (never read 1 as clean).
# Rendered scans need Chromium: IMPECCABLE_BROWSER if set, else the newest Playwright Chromium
# under ~/.cache/ms-playwright, else google-chrome or chromium on PATH.
set -euo pipefail

version=4.12.0
viewports=(390x844 1440x900)

usage() { sed -n '2,/^set -/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit "${1:-1}"; }

srcs=() base='' routes=()
while (($#)); do
  case $1 in
    -h | --help) usage 0 ;;
    --src) [ -n "${2:-}" ] || usage; srcs+=("$2"); shift 2 ;;
    --url) [ -n "${2:-}" ] || usage; base=${2%/}; shift 2 ;;
    -*) echo "wf-detect: unknown option $1" >&2; usage ;;
    *) [ -n "$base" ] || usage; routes+=("$1"); shift ;;
  esac
done
if ((${#srcs[@]} == 0)); then
  for d in app src components; do [ -d "$d" ] && srcs+=("$d"); done
fi
((${#srcs[@]} || ${#routes[@]})) || [ -n "$base" ] || { echo "wf-detect: nothing to scan" >&2; exit 1; }

rc=0
run() {
  local r=0
  echo "== impeccable detect $*"
  npx -y "impeccable@$version" detect --no-advisory "$@" || r=$?
  if ((r == 2)); then ((rc == 1)) || rc=2; elif ((r != 0)); then rc=1; fi
}

for s in "${srcs[@]}"; do run "$s"; done

if [ -n "$base" ]; then
  if [ -z "${IMPECCABLE_BROWSER:-}" ]; then
    b=$(find "$HOME/.cache/ms-playwright" -type f -name chrome -perm -u+x 2>/dev/null | sort -V | tail -n 1 || true)
    [ -n "$b" ] || b=$(command -v google-chrome || command -v chromium || true)
    [ -n "$b" ] || { echo "wf-detect: no Chromium found; set IMPECCABLE_BROWSER" >&2; exit 1; }
    export IMPECCABLE_BROWSER=$b
  fi
  ((${#routes[@]})) || routes=(/)
  for route in "${routes[@]}"; do
    [[ $route == /* ]] || route=/$route
    for vp in "${viewports[@]}"; do run --viewport "$vp" "$base$route"; done
  done
fi
exit "$rc"
