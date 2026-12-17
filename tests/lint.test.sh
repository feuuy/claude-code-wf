#!/usr/bin/env bash
# Runs shellcheck on the scripts, hooks, tests and installer.
# Fails when shellcheck is absent, unless WF_LINT_SKIP=1.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
if ! command -v shellcheck >/dev/null; then
  if [[ ${WF_LINT_SKIP:-} == 1 ]]; then
    echo "lint: SKIPPED (WF_LINT_SKIP=1)"
    exit 0
  fi
  echo "lint: FAILED, shellcheck not installed (pacman -S shellcheck, or a release binary on PATH; WF_LINT_SKIP=1 skips)"
  exit 1
fi
if shellcheck scripts/*.sh hooks/*.sh tests/*.sh install.sh; then
  echo "lint: shellcheck passed"
else
  echo "lint: FAILED"
  exit 1
fi
