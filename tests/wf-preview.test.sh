#!/usr/bin/env bash
# shellcheck disable=SC2016  # fake scripts are written with literal $ expressions
# Tests scripts/wf-preview.sh with fake systemd-run, systemctl and tailscale.
set -uo pipefail
script=$(cd "$(dirname "$0")/.." && pwd)/scripts/wf-preview.sh
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}

mkdir -p "$work/bin" "$work/app"
export FAKE=$work/fake PATH="$work/bin:$PATH" WF_STATE_DIR="$work/state" WF_PREVIEW_WAIT=0
mkdir -p "$FAKE/units" "$FAKE/serve"
# Units are files in $FAKE/units; serve entries are files in $FAKE/serve.
cat >"$work/bin/systemd-run" <<'X'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$FAKE/run.argv"
[[ -n ${FAKE_RUN_FAIL:-} ]] && exit 1
[[ -n ${FAKE_DIE:-} ]] && exit 0
while (($#)); do [[ $1 == --unit ]] && touch "$FAKE/units/$2.service"; shift; done
X
cat >"$work/bin/systemctl" <<'X'
#!/usr/bin/env bash
case $2 in
  stop) rm -f "$FAKE/units/$3"; echo "$3" >>"$FAKE/stopped" ;;
  is-active) test -e "$FAKE/units/$4" ;;
esac
X
cat >"$work/bin/tailscale" <<'X'
#!/usr/bin/env bash
mkdir -p "$FAKE/serve"
if [[ $1 == status ]]; then echo '{"Self":{"DNSName":"box.tail.ts.net."}}'; exit; fi
if [[ $2 == status ]]; then
  [[ -n ${FAKE_STATUS_FAIL:-} ]] && exit 1
  tcp="" web="" sep=""
  for f in "$FAKE"/serve/*; do
    [[ -e $f ]] || continue
    tcp+="$sep\"${f##*/}\":{}"; web+="$sep\"box:${f##*/}\":{\"Handlers\":{\"/\":{\"Proxy\":\"$(cat "$f")\"}}}"; sep=,
  done
  echo "{\"TCP\":{$tcp},\"Web\":{$web}}"; exit
fi
[[ -n ${FAKE_SERVE_FAIL:-} ]] && exit 1
for a; do [[ $a == --https=* ]] && p=${a#--https=}; done
if [[ ${*: -1} == off ]]; then rm -f "$FAKE/serve/$p"; else echo "${*: -1}" >"$FAKE/serve/$p"; fi
X
cat >"$work/bin/journalctl" <<'X'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$FAKE/journal.argv"
[[ -n ${FAKE_JOURNAL_FAIL:-} ]] && { echo 'No journal files were found.' >&2; exit 1; }
cat "$FAKE/journal" 2>/dev/null || true
X
chmod +x "$work/bin/"*
url=$("$script" start empty 7000 "$work/app" -- true 2>/dev/null)
check "start works with no serve entries" test "$url" = https://box.tail.ts.net:8450
"$script" stop empty
echo http://127.0.0.1:9999 >"$FAKE/serve/8450"  # an entry someone else owns

url=$("$script" start demo-app 5173 "$work/app" -- npm run preview 2>/dev/null)
check "start prints the URL on the first free port" test "$url" = https://box.tail.ts.net:8451
check "start serves the local port" test "$(cat "$FAKE/serve/8451")" = http://127.0.0.1:5173
check "unit is named per project" test -e "$FAKE/units/wf-preview-demo-app.service"
check "unit binds localhost and gets PORT" bash -c 'grep -qx -- --setenv=HOST=127.0.0.1 "$1" && grep -qx -- --setenv=PORT=5173 "$1"' _ "$FAKE/run.argv"
check "unit gets the caller's PATH" grep -qx -- "--setenv=PATH=$PATH" "$FAKE/run.argv"
check "unit allows the tailnet host as a dev origin" grep -qx -- --setenv=PREVIEW_ALLOWED_ORIGINS=box.tail.ts.net "$FAKE/run.argv"
check "unit has a TTL" grep -qx -- --property=RuntimeMaxSec=12h "$FAKE/run.argv"
check "command follows --" test "$(tail -3 "$FAKE/run.argv" | tr '\n' ' ')" = "npm run preview "
check "list shows it active" test "$("$script" list | cut -f1-3)" = "demo-app	active	https://box.tail.ts.net:8451"

check "check passes on a clean journal" "$script" check demo-app
check "check reads the unit's journal since start" bash -c 'grep -qx -- wf-preview-demo-app.service "$1" && grep -q -- " UTC$" "$1"' _ "$FAKE/journal.argv"
echo '⚠ Blocked cross-origin request from box.tail.ts.net to /_next/* resource.' >"$FAKE/journal"
check "check fails on a blocked-origin warning" bash -c '! "$1" check demo-app 2>/dev/null' _ "$script"
check "check names the fix" bash -c '"$1" check demo-app 2>&1 | grep -q allowedDevOrigins' _ "$script"
rm "$FAKE/journal"
check "check fails when the journal cannot be read" bash -c '! FAKE_JOURNAL_FAIL=1 "$1" check demo-app 2>/dev/null' _ "$script"
check "check fails for an unknown project" bash -c '! "$1" check nothing 2>/dev/null' _ "$script"

url=$("$script" start demo-app 5174 "$work/app" -- npm run preview 2>/dev/null)
check "restart keeps one row" test "$(wc -l <"$WF_STATE_DIR/previews.tsv")" -eq 1
check "restart frees the old port" test "$url" = https://box.tail.ts.net:8451
check "restart serves the new port" test "$(cat "$FAKE/serve/8451")" = http://127.0.0.1:5174

PREVIEW_ALLOWED_ORIGINS=a.example "$script" start demo-app 5174 "$work/app" -- npm run preview >/dev/null 2>&1
check "dev origins append to the caller's value" grep -qx -- --setenv=PREVIEW_ALLOWED_ORIGINS=a.example,box.tail.ts.net "$FAKE/run.argv"

"$script" start blog 3000 "$work/app" -- node server.js >/dev/null 2>&1
"$script" stop demo-app
check "check fails after stop" bash -c '! "$1" check demo-app 2>/dev/null' _ "$script"
check "stop removes the unit" test ! -e "$FAKE/units/wf-preview-demo-app.service"
check "stop removes its serve entry" test ! -e "$FAKE/serve/8451"
check "stop keeps others' entries" test -e "$FAKE/serve/8450"
check "stop drops the row" test "$(cut -f1 "$WF_STATE_DIR/previews.tsv")" = blog
check "stop of an unknown project succeeds" "$script" stop nothing

rm -f "$FAKE/units/wf-preview-blog.service"
check "list marks a dead unit gone" test "$("$script" list | cut -f2)" = gone
"$script" prune
check "prune drops dead entries" test ! -s "$WF_STATE_DIR/previews.tsv"
check "prune removes their serve entry" test ! -e "$FAKE/serve/8452"

# A row whose port someone else took later: stop must leave that entry.
printf 'old\thttps://box:8460\t4000\t8460\tT\n' >>"$WF_STATE_DIR/previews.tsv"
echo http://127.0.0.1:5555 >"$FAKE/serve/8460"
"$script" stop old
check "stop leaves an entry that no longer proxies to its port" test -e "$FAKE/serve/8460"
check "stop still drops that row" test ! -s "$WF_STATE_DIR/previews.tsv"
rm -f "$FAKE/serve/8460"

FAKE_STATUS_FAIL=1 "$script" start y 1 "$work/app" -- true 2>/dev/null
check "serve status failure refuses to pick a port" test $? -ne 0
check "serve status failure starts nothing" test ! -e "$FAKE/units/wf-preview-y.service"
FAKE_DIE=1 "$script" start z 1 "$work/app" -- true 2>/dev/null
check "a command that dies fails start" test $? -ne 0
check "a command that dies records nothing" test ! -s "$WF_STATE_DIR/previews.tsv"

FAKE_SERVE_FAIL=1 "$script" start x 1 "$work/app" -- true 2>/dev/null
check "serve failure exits non-zero" test $? -ne 0
check "serve failure stops the unit" test ! -e "$FAKE/units/wf-preview-x.service"
check "serve failure records nothing" test ! -s "$WF_STATE_DIR/previews.tsv"
check "bad project name is refused" bash -c '! "$1" start "a/b" 1 "$2" -- true 2>/dev/null' _ "$script" "$work/app"
check "missing -- is refused" bash -c '! "$1" start a 1 "$2" true 2>/dev/null' _ "$script" "$work/app"

url=$(WF_PREVIEW_SERVE=local "$script" start loc 3299 "$work/app" -- true 2>/dev/null)
check "local mode serves on 127.0.0.1 without tailscale" test "$url" = http://127.0.0.1:3299
"$script" stop loc
check "local mode stop drops the row" test ! -s "$WF_STATE_DIR/previews.tsv"

echo "wf-preview: $pass passed, $fail failed"
((fail == 0))
