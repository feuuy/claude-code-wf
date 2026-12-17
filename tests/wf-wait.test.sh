#!/usr/bin/env bash
# shellcheck disable=SC2016  # the fake gh is written with literal $ expressions
# Tests scripts/wf-wait.sh against a fake gh that replays a sequence of check states.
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
# Each call prints the next line of $work/seq and exits 8 while anything is pending, like gh.
cat >"$work/bin/gh" <<'GH'
#!/usr/bin/env bash
n=$(cat "$WORK/n" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$WORK/n"
line=$(sed -n "${n}p" "$WORK/seq"); [[ -n $line ]] || line=$(tail -1 "$WORK/seq")
echo "$line"
[[ $line == *pending* ]] && exit 8
[[ $line == *fail* ]] && exit 1
exit 0
GH
chmod +x "$work/bin/gh"
run() { printf '%s\n' "$@" >"$work/seq"; rm -f "$work/n"; WORK=$work PATH="$work/bin:$PATH" WF_WAIT_INTERVAL=0 "$repo/scripts/wf-wait.sh" 7 o/r "${MIN:-1}" >/dev/null 2>&1; echo $?; }
P='[{"name":"ci/quality","bucket":"pending"}]'
OK='[{"name":"ci/quality","bucket":"pass"},{"name":"ci/e2e","bucket":"skipping"}]'
BAD='[{"name":"ci/quality","bucket":"pass"},{"name":"ci/e2e","bucket":"fail"}]'
check "passes after pending" [ "$(run "$P" "$P" "$OK")" = 0 ]
check "fails on a failed check" [ "$(run "$P" "$BAD")" = 1 ]
check "empty list keeps waiting, then times out" [ "$(MIN=0 run '[]')" = 8 ]
check "no checks yet keeps waiting" [ "$(run 'no checks reported on the x branch' "$OK")" = 0 ]
check "times out while pending" [ "$(MIN=0 run "$P")" = 8 ]
check "gh error exits 2" [ "$(run 'HTTP 404: no pending checks')" = 2 ]
check "usage error exits 2" bash -c '"$1/scripts/wf-wait.sh" x o/r >/dev/null 2>&1; [ $? = 2 ]' _ "$repo"
echo "wf-wait: $pass passed, $fail failed"
((fail == 0))
