#!/usr/bin/env bash
# shellcheck disable=SC2016  # the fake gh is written with literal $ expressions
# Tests scripts/wf-labels.sh against a fake gh that lists a fixed label set.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}
mkdir -p "$work/bin"
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
[[ $1 == label && $2 == list ]] || exit 1
[[ $3 == -R && $4 == none/missing ]] && exit 1
if [[ $4 == o/empty ]]; then exit 0; fi
printf '%s\n' bug enhancement documentation chore question area:chat area:settings
GH
chmod +x "$work/bin/gh"
labels() { PATH="$work/bin:$PATH" "$repo/scripts/wf-labels.sh" "$@" 2>&1 | sed 's/ *$//'; }
check "fix with scope" [ "$(labels o/r 'fix(chat): keep the last message in view')" = '--label bug --label area:chat' ]
check "feat is enhancement" [ "$(labels o/r 'feat(settings): add a theme toggle')" = '--label enhancement --label area:settings' ]
check "docs" [ "$(labels o/r 'docs: explain the install')" = '--label documentation' ]
check "refactor is chore" [ "$(labels o/r 'refactor(chat): split the list')" = '--label chore --label area:chat' ]
check "breaking marker" [ "$(labels o/r 'feat(chat)!: drop the old API')" = '--label enhancement --label area:chat' ]
check "unknown area skipped" [ "$(labels o/r 'fix(billing): round totals')" = '--label bug' ]
check "issue title with --type" [ "$(labels o/r --type bug 'Approval sheet does not open')" = '--label bug' ]
check "issue title without a prefix" [ "$(labels o/r 'Approval sheet does not open')" = '' ]
check "repo with no labels" [ "$(labels o/empty 'fix(chat): x')" = '' ]
check "gh failure exits 1" bash -c 'PATH="$1/bin:$PATH" "$2/scripts/wf-labels.sh" none/missing "fix: x" >/dev/null 2>&1; [ $? = 1 ]' _ "$work" "$repo"
check "bad type exits 1" bash -c 'PATH="$1/bin:$PATH" "$2/scripts/wf-labels.sh" o/r --type nope "x" >/dev/null 2>&1; [ $? = 1 ]' _ "$work" "$repo"
echo "wf-labels: $pass passed, $fail failed"
((fail == 0))
