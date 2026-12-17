#!/usr/bin/env bash
# Sends one signed report from TARS to the operator's notification webhook (WF_NOTIFY_URL). The operator's only report channel.
# Usage: wf-notify <needs-operator|done-verified|stuck> <text>
#        wf-notify --flush      (send only the spooled reports)
# needs-operator text must hold a "SESSION: <id>" line naming the waiting session.
# Runs only in the pinned TARS session or outside any runner session.
# Signing follows a generic webhook scheme: X-Webhook-Signature-V2 is the hex HMAC-SHA256 of
# "<X-Webhook-Timestamp>.<body>". node reads the key file itself, so the key never reaches argv or output.
# Sends are serialised with flock, at least 5 s apart, and numbered "#<n> ". A failed send is retried
# 3 times with backoff, then spooled to ~/.local/state/wf/notify-outbox.jsonl; later calls send it first.
# A report the assistant rejects for good (4xx other than 408/429) or a broken spool line goes to
# notify-rejected.jsonl instead, so it cannot block the reports behind it.
# Exit: 0 sent, 2 refused (usage, key file, session), 3 spooled or rejected, 1 lock timeout.
set -uo pipefail
umask 077
self=$(readlink -f -- "${BASH_SOURCE[0]}")
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$self")/../hooks/lib.sh"

url=${WF_NOTIFY_URL:-}
key_file=${WF_NOTIFY_KEY_FILE:-$HOME/.config/wf/notify-hmac}
gap=${WF_NOTIFY_GAP:-5}          # seconds between sends
backoff=${WF_NOTIFY_BACKOFF:-1}  # first retry delay in seconds, doubled each retry
state=$HOME/.local/state/wf
outbox=$state/notify-outbox.jsonl
rejected=$state/notify-rejected.jsonl

refuse() { echo "wf-notify: $*" >&2; exit 2; }

flush_only=0
if [[ ${1:-} == --flush && $# == 1 ]]; then
  flush_only=1
else
  status=${1:-} text=${2:-}
  [[ $# == 2 && -n $text ]] || refuse "usage: wf-notify <needs-operator|done-verified|stuck> <text> | --flush"
  case $status in
    needs-operator)
      grep -Eq '^SESSION: [^[:space:]]+' <<<"$text" || refuse "needs-operator text needs a 'SESSION: <id>' line" ;;
    done-verified | stuck) ;;
    *) refuse "status must be needs-operator, done-verified or stuck, not '$status'" ;;
  esac
fi

if [[ -n ${CLAUDE_CODE_REMOTE_SESSION_ID:-} ]] && ! is_tars_session; then
  refuse "only TARS reports to the assistant; a Lead reports to TARS with its WF-STATUS"
fi
[[ -n $url ]] || refuse "WF_NOTIFY_URL is not set (see docs/integrations.md)"
[[ -f $key_file ]] || refuse "key file $key_file is missing"
[[ -s $key_file ]] || refuse "key file $key_file is empty"
[[ -O $key_file ]] || refuse "key file $key_file is not owned by $(id -un)"
mode=$(stat -c %a -- "$key_file" 2>/dev/null || stat -f %Lp -- "$key_file")
[[ $mode == 600 ]] || refuse "key file $key_file has mode $mode, not 600"

mkdir -p -- "$state"
exec 9>>"$state/notify.lock"
flock -w 600 9 || { echo "wf-notify: timed out waiting for $state/notify.lock" >&2; exit 1; }

# Prints "<timestamp> <signature>" and writes the body to $2. Argument 3 is the report JSON.
# shellcheck disable=SC2016  # JavaScript, not shell expansion
sign='const fs = require("fs"), crypto = require("crypto");
const [keyFile, bodyFile, report] = process.argv.slice(1);
const r = JSON.parse(report);
const body = JSON.stringify({ status: r.status, text: r.text });
const key = fs.readFileSync(keyFile, "utf8").replace(/\n$/, "");
const ts = String(Math.floor(Date.now() / 1000));
fs.writeFileSync(bodyFile, body, { mode: 0o600 });
console.log(ts + " " + crypto.createHmac("sha256", key).update(ts + "." + body).digest("hex"));'

now_us() { echo "${EPOCHREALTIME//[!0-9]/}"; }

wait_gap() {
  local last wait_us
  last=$(cat -- "$state/notify-last-send" 2>/dev/null) || return 0
  [[ $last =~ ^[0-9]+$ ]] || return 0
  wait_us=$((last + gap * 1000000 - $(now_us)))
  ((wait_us > 0)) && sleep "$(printf '%d.%06d' $((wait_us / 1000000)) $((wait_us % 1000000)))"
  return 0
}

# Sends one report JSON line: 1 try plus 3 retries. The ID stays; timestamp and signature are fresh each try.
# Returns 0 sent, 1 failed (worth retrying later), 2 rejected for good or not a valid report line.
# Retries wait at least the send gap, so the backoff is real.
send() {
  local report=$1 id ts sig code try delay=$((backoff > gap ? backoff : gap)) body
  id=$(jq -er .id <<<"$report" 2>/dev/null) || return 2
  body=$(mktemp "$state/notify-body.XXXXXX")
  for try in 1 2 3 4; do
    wait_gap
    code=000
    if read -r ts sig < <(node -e "$sign" "$key_file" "$body" "$report") && [[ -n $sig ]]; then
      code=$(curl -q -sS -o /dev/null -w '%{http_code}' --max-time 15 \
        -H 'Content-Type: application/json' -H "X-Request-ID: $id" \
        -H "X-Webhook-Timestamp: $ts" -H "X-Webhook-Signature-V2: $sig" \
        --data-binary "@$body" -- "$url" 2>/dev/null) || code=000
    fi
    now_us >"$state/notify-last-send"
    if [[ $code == 2?? ]]; then rm -f -- "$body"; return 0; fi
    ((try < 4)) && sleep "$delay" && delay=$((delay * 2))
  done
  rm -f -- "$body"
  echo "wf-notify: send of $id failed (last HTTP status $code)" >&2
  [[ $code == 4?? && $code != 408 && $code != 429 ]] && return 2
  return 1
}

reject() {
  printf '%s\n' "$1" >>"$rejected"
  chmod 600 -- "$rejected"
  echo "wf-notify: moved a rejected report to $rejected" >&2
}

# Sends the spooled reports in order, dropping each from the outbox once sent.
flush() {
  local line rc
  while [[ -s $outbox ]]; do
    line=$(head -n 1 -- "$outbox")
    send "$line"
    rc=$?
    ((rc == 1)) && return 1
    ((rc == 2)) && reject "$line"
    tail -n +2 -- "$outbox" >"$outbox.tmp" && mv -- "$outbox.tmp" "$outbox"
  done
  rm -f -- "$outbox"
}

spool() {
  printf '%s\n' "$1" >>"$outbox"
  chmod 600 -- "$outbox"
}

if ((flush_only)); then
  flush || { echo "wf-notify: outbox kept at $outbox" >&2; exit 3; }
  exit 0
fi

n=$(cat -- "$state/notify-counter" 2>/dev/null)
[[ $n =~ ^[0-9]+$ ]] || n=0
n=$((n + 1))
echo "$n" >"$state/notify-counter"
id=$(node -e 'console.log(require("crypto").randomUUID())')
report=$(jq -nc --arg id "$id" --arg status "$status" --arg text "#$n $text" '{id: $id, status: $status, text: $text}')

if flush; then
  send "$report"
  rc=$?
  ((rc == 0)) && { echo "wf-notify: sent #$n"; exit 0; }
  ((rc == 2)) && { reject "$report"; exit 3; }
fi
spool "$report"
echo "wf-notify: #$n spooled to $outbox; the next call or --flush sends it" >&2
exit 3
