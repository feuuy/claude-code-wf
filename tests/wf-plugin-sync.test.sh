#!/usr/bin/env bash
# wf-plugin-sync: fast-forwards the clone, refuses a dirty or diverged one.
set -euo pipefail

repo="$(cd "$(dirname -- "$0")/.." && pwd)"
work=$(mktemp -d)
work=$(cd "$work" && pwd -P)
trap 'rm -r -- "$work"' EXIT
export HOME=$work/home GIT_CONFIG_NOSYSTEM=1
unset CLAUDE_CONFIG_DIR
clone=$HOME/.local/share/wf/plugin
marker='<!-- installed by claude-code-wf; edits are overwritten -->'

mkdir -p "$work/bin" "$HOME"
printf '#!/bin/sh\necho "$*" >>"%s/claude-calls"\n' "$work" >"$work/bin/claude"
chmod +x "$work/bin/claude"
export PATH="$work/bin:$PATH"
git config --global user.email test@example.invalid
git config --global user.name test

origin=$work/origin
git init -q -b main "$origin"
mkdir -p "$origin/global"
echo 'rules v1' >"$origin/global/AGENTS.md"
git -C "$origin" add -A
git -C "$origin" commit -qm v1
git clone -q --branch main "$origin" "$clone"
sync() { bash "$repo/scripts/wf-plugin-sync.sh"; }

# Fast-forward to the new origin commit, refresh the plugin, copy the instructions.
echo 'rules v2' >"$origin/global/AGENTS.md"
git -C "$origin" commit -qam v2
sync >"$work/out"
[[ $(git -C "$clone" rev-parse HEAD) == "$(git -C "$origin" rev-parse HEAD)" ]]
grep -Fxq 'plugin marketplace update claude-code-wf' "$work/claude-calls"
grep -Fxq 'plugin update wf@claude-code-wf' "$work/claude-calls"
[[ $(<"$HOME/.claude/CLAUDE.md") == "$marker"$'\n''rules v2' ]]
sync >"$work/out"
grep -Fq 'already at origin/main' "$work/out"
grep -Fq 'already up to date' "$work/out"
echo 'wf-plugin-sync: fast-forward, plugin refresh and instructions copy passed'

# refused <message>: the sync fails with the message and leaves HEAD where it was.
refused() {
  local head
  head=$(git -C "$clone" rev-parse HEAD)
  if sync >"$work/out" 2>&1; then
    echo "wf-plugin-sync: accepted a clone it must refuse ($1)" >&2
    exit 1
  fi
  grep -Fq "$1" "$work/out"
  [[ $(git -C "$clone" rev-parse HEAD) == "$head" ]]
}

echo 'rules v3' >"$origin/global/AGENTS.md"
git -C "$origin" commit -qam v3
touch "$clone/stray"
refused 'has local changes'
rm -- "$clone/stray"
echo 'wf-plugin-sync: dirty clone refused'

echo local >"$clone/local"
git -C "$clone" add local
git -C "$clone" commit -qm local
refused 'has commits origin/main lacks'
[[ $(<"$HOME/.claude/CLAUDE.md") == "$marker"$'\n''rules v2' ]]
echo 'wf-plugin-sync: diverged clone refused'
