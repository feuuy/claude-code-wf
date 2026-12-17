#!/usr/bin/env bash
# PostToolUse(Edit|Write): formats touched files with the repo's own
# Prettier. Does nothing outside repos that have Prettier installed.
set -euo pipefail
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"

read_input
paths=$(field .tool_input.file_path)
while IFS= read -r p; do
  [[ -f $p ]] || continue
  root=$(project_root "$p") || continue
  prettier="$root/node_modules/.bin/prettier"
  [[ -x $prettier ]] || continue
  (cd "$root" && "$prettier" --write --ignore-unknown --log-level warn "$p") >&2 || true
done <<<"$paths"
exit 0
