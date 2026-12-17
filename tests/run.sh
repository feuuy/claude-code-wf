#!/usr/bin/env bash
# Runs every tests/*.test.sh and fails when any fails.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
failed=()
for t in ./*.test.sh; do
  echo "== ${t#./}"
  bash "$t" || failed+=("${t#./}")
done
if ((${#failed[@]})); then
  echo "tests: FAILED: ${failed[*]}"
  exit 1
fi
echo "tests: all passed"
