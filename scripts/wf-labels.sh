#!/usr/bin/env bash
# Prints the --label flags for a PR or issue (skills/standards/references/github-writing.md, Labels).
# Usage: wf-labels <owner/repo> [--type bug|enhancement|documentation|chore] "<title>"
# The type comes from --type, else from the title's conventional prefix: fix -> bug, feat|perf ->
# enhancement, docs -> documentation, chore|refactor|test|build|ci -> chore. The area is
# area:<scope> from the title's `type(scope):`, else from an area: label named in the title.
# Only labels that already exist in the repo are printed (read-only; creates nothing), so the output
# is empty when the repo has none. Exit 0 always on a readable repo, 1 on usage or gh errors.
set -euo pipefail

usage() { sed -n '2,/^set -/p' "$0" | sed '$d; s/^# \{0,1\}//' >&2; exit "${1:-1}"; }
case ${1:-} in -h | --help) usage 0 ;; esac
repo=${1:-}; shift || usage
type=
if [[ ${1:-} == --type ]]; then type=${2:-}; shift 2 || usage; fi
title=${1:-}
[[ $# -eq 1 && $repo == */* ]] || usage
case $type in '' | bug | enhancement | documentation | chore) ;; *) usage ;; esac

if [[ -z $type ]]; then
  case ${title%%[(:!]*} in
    fix) type=bug ;;
    feat | perf) type=enhancement ;;
    docs) type=documentation ;;
    chore | refactor | test | build | ci) type=chore ;;
  esac
fi
scope=
if [[ $title =~ ^[a-z]+\(([a-z0-9._/-]+)\)!?: ]]; then scope=${BASH_REMATCH[1]}; fi

labels=$(gh label list -R "$repo" --limit 300 --json name --jq '.[].name') || { echo "wf-labels: cannot list labels for $repo" >&2; exit 1; }
has() { grep -Fxq -- "$1" <<<"$labels"; }
for l in "$type" "${scope:+area:$scope}"; do
  [[ -n $l ]] && has "$l" && printf -- '--label %s ' "$l"
done
printf '\n'
