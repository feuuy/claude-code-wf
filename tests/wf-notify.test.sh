#!/usr/bin/env bash
# shellcheck disable=SC2016  # bash -c bodies take their values as arguments
# Tests scripts/wf-notify.sh against a local stub webhook. The stub checks the
# generic V2 signature the way the receiver does (hex HMAC-SHA256 of "<timestamp>.<body>", timestamp within
# 300 s) and records each request; a counter file makes it fail the next N requests with 500.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
stub_pid=
trap '[[ -n $stub_pid ]] && kill "$stub_pid" 2>/dev/null; rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}

export HOME=$work/home
mkdir -p "$HOME/.config/wf" "$HOME/.local/state/wf"
key=$HOME/.config/wf/notify-hmac
printf 'test-secret-0123456789' >"$key"
chmod 600 "$key"
log=$work/requests.jsonl
: >"$log"; echo 0 >"$work/fail"

cat >"$work/stub.js" <<'JS'
const http = require("http"), fs = require("fs"), crypto = require("crypto");
const [keyFile, logFile, failFile, portFile] = process.argv.slice(2);
http.createServer((req, res) => {
  const chunks = [];
  req.on("data", (c) => chunks.push(c));
  req.on("end", () => {
    const body = Buffer.concat(chunks);
    const ts = req.headers["x-webhook-timestamp"] || "";
    const sig = req.headers["x-webhook-signature-v2"] || "";
    const key = fs.readFileSync(keyFile, "utf8");
    const want = crypto.createHmac("sha256", key).update(Buffer.concat([Buffer.from(ts + "."), body])).digest("hex");
    const fresh = Math.abs(Date.now() / 1000 - Number(ts)) <= 300;
    let failures = Number(fs.readFileSync(failFile, "utf8"));
    const ok = sig === want && fresh;
    const code = !ok ? 401 : failures > 0 ? 500 : 202;
    if (ok && failures > 0) fs.writeFileSync(failFile, String(failures - 1));
    fs.appendFileSync(logFile, JSON.stringify({
      at: Date.now(), method: req.method, path: req.url, id: req.headers["x-request-id"] || "",
      type: req.headers["content-type"] || "", sig_ok: ok, body: body.toString(), code,
    }) + "\n");
    res.writeHead(code).end();
  });
}).listen(0, "127.0.0.1", function () { fs.writeFileSync(portFile, String(this.address().port)); });
JS
node "$work/stub.js" "$key" "$log" "$work/fail" "$work/port" &
stub_pid=$!
for _ in $(seq 50); do [[ -s $work/port ]] && break; sleep 0.1; done
port=$(cat "$work/port")
export WF_NOTIFY_URL="http://127.0.0.1:$port/webhooks/tars" WF_NOTIFY_GAP=1 WF_NOTIFY_BACKOFF=0
unset CLAUDE_CODE_REMOTE_SESSION_ID WF_NOTIFY_KEY_FILE
outbox=$HOME/.local/state/wf/notify-outbox.jsonl

report() { "$repo/scripts/wf-notify.sh" "$@" >/dev/null 2>&1; echo $?; }
count() { wc -l <"$log" | tr -d ' '; }
req() { sed -n "${1}p" "$log" | jq -r "$2"; }  # field of the n-th request (1-based)

# Usage and status rules send nothing.
check "unknown status exits 2" [ "$(report "done" "x")" = 2 ]
check "missing text exits 2" [ "$(report stuck)" = 2 ]
check "needs-operator without SESSION exits 2" [ "$(report needs-operator "pick a concept")" = 2 ]
check "refusals sent nothing" [ "$(count)" = 0 ]

# Signature, headers and body.
check "done-verified sends" [ "$(report done-verified "S1 merged")" = 0 ]
check "signature valid and fresh" [ "$(req 1 .sig_ok)" = true ]
check "POST to the route path" [ "$(req 1 '.method + " " + .path')" = "POST /webhooks/tars" ]
check "JSON content type" [ "$(req 1 .type)" = application/json ]
check "request id set" [ -n "$(req 1 .id)" ]
check "body is status and numbered text" [ "$(req 1 .body)" = '{"status":"done-verified","text":"#1 S1 merged"}' ]

# Numbering, gap and the SESSION rule.
check "needs-operator with SESSION sends" [ "$(report needs-operator $'Pick a concept\nSESSION: cse_01abc')" = 0 ]
check "counter numbers the next report" [ "$(req 2 '.body | fromjson | .text | split(" ")[0]')" = "#2" ]
check "new report gets a new id" [ "$(req 1 .id)" != "$(req 2 .id)" ]
check "sends are at least the gap apart" [ $(($(req 2 .at) - $(req 1 .at))) -ge 1000 ]

# Session rule: TARS may send, a Lead may not.
echo cse_tars >"$HOME/.local/state/wf/tars-session"
check "Lead session exits 2" [ "$(CLAUDE_CODE_REMOTE_SESSION_ID=cse_lead report stuck "x")" = 2 ]
check "TARS session sends" [ "$(CLAUDE_CODE_REMOTE_SESSION_ID=cse_tars report stuck "blocked")" = 0 ]
check "Lead refusal sent nothing" [ "$(count)" = 3 ]

# Retry keeps one id; the signature is recomputed each time.
echo 2 >"$work/fail"
check "send after two failures succeeds" [ "$(report stuck "retry me")" = 0 ]
check "three attempts made" [ "$(count)" = 6 ]
check "retries reuse the id" [ "$(sed -n '4,6p' "$log" | jq -r .id | sort -u | wc -l | tr -d ' ')" = 1 ]
check "every attempt signed" [ "$(sed -n '4,6p' "$log" | jq -s 'all(.sig_ok)')" = true ]

# Four failures spool the report.
echo 4 >"$work/fail"
check "four failures exit 3" [ "$(report stuck "spool me")" = 3 ]
check "four attempts made" [ "$(count)" = 10 ]
check "outbox holds one report" [ "$(wc -l <"$outbox" | tr -d ' ')" = 1 ]
check "outbox mode 600" [ "$(stat -c %a "$outbox")" = 600 ]
check "outbox keeps the id" [ "$(jq -r .id "$outbox")" = "$(req 10 .id)" ]
check "key not in outbox" bash -c '! grep -q test-secret "$1"' _ "$outbox"
spooled_id=$(jq -r .id "$outbox")

# The next call sends the spool first, then its own report.
check "next call sends" [ "$(report done-verified "after")" = 0 ]
check "spooled report sent first" [ "$(req 11 .id)" = "$spooled_id" ]
check "spooled body kept its number" [ "$(req 11 '.body | fromjson | .text')" = "#5 spool me" ]
check "new report sent second" [ "$(req 12 '.body | fromjson | .text')" = "#6 after" ]
check "outbox emptied" [ ! -e "$outbox" ]

# --flush sends only the outbox.
check "flush with empty outbox exits 0" [ "$(report --flush)" = 0 ]
check "empty flush sent nothing" [ "$(count)" = 12 ]
echo 4 >"$work/fail"
report stuck "flush me" >/dev/null
check "flush sends the spool" [ "$(report --flush)" = 0 ]
check "flushed report reached the stub" [ "$(req 17 '.body | fromjson | .text') $(req 17 .code)" = "#7 flush me 202" ]
check "flush emptied the outbox" [ ! -e "$outbox" ]

# Key file checks.
chmod 644 "$key"
check "key mode 644 exits 2" [ "$(report stuck "x")" = 2 ]
chmod 600 "$key"
check "missing key file exits 2" [ "$(WF_NOTIFY_KEY_FILE=$work/none report stuck "x")" = 2 ]
: >"$work/empty"; chmod 600 "$work/empty"
check "empty key file exits 2" [ "$(WF_NOTIFY_KEY_FILE=$work/empty report stuck "x")" = 2 ]
check "key refusals sent nothing" [ "$(count)" = 17 ]

# A report the assistant rejects for good (401) goes to the rejected file, not the outbox.
rejected=$HOME/.local/state/wf/notify-rejected.jsonl
printf 'wrong-secret' >"$work/wrong"; chmod 600 "$work/wrong"
check "rejected report exits 3" [ "$(WF_NOTIFY_KEY_FILE=$work/wrong report stuck "bad key")" = 3 ]
check "rejected report was tried four times" [ "$(count)" = 21 ]
check "rejected report not spooled" [ ! -e "$outbox" ]
check "rejected file holds it, mode 600" [ "$(jq -r .text "$rejected") $(stat -c %a "$rejected")" = "#8 bad key 600" ]

# A broken outbox line is set aside and does not block the reports behind it.
printf 'not json\n' >"$outbox"
check "broken spool line does not block" [ "$(report done-verified "unblocked")" = 0 ]
check "broken line moved to rejected file" [ "$(tail -n 1 "$rejected")" = "not json" ]
check "report behind it sent" [ "$(req 22 '.body | fromjson | .text')" = "#9 unblocked" ]
check "outbox emptied after broken line" [ ! -e "$outbox" ]

echo "wf-notify: $pass passed, $fail failed"
((fail == 0))
