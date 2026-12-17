#!/usr/bin/env bash
# The claude the self-hosted runner starts (--exec-path), installed by install.sh as
# ~/.local/bin/wf-runner-claude. Adds --permission-mode auto to every session it spawns.
# It runs ~/.local/bin/claude by that path, never resolved further, so the updater's newest
# version always runs.
set -euo pipefail
claude="__HOME__/.local/bin/claude"
self=$(realpath -e -- "$0")
if [[ $(realpath -e -- "$claude" 2>/dev/null) == "$self" ]]; then
  echo "wf-runner-claude: $claude is this wrapper; refusing to loop" >&2
  exit 1
fi
exec "$claude" --permission-mode auto "$@"
