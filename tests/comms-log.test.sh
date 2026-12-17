#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2016  # sed indents output; test inputs hold literal $
# Checks hooks/comms-log.sh: what it logs, redaction, file mode, and that it never fails.
# Usage: tests/comms-log.test.sh
set -uo pipefail

hooks="$(cd "$(dirname -- "$0")/../hooks" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/.local/state/wf"
printf 'cse_tars\n' >"$work/.local/state/wf/tars-session"
log="$work/.local/state/wf/comms.jsonl"
pass=0 fail=0

# hook <session id> <json> -> sets code and out
hook() {
  out=$(printf '%s' "$2" | env HOME="$work" CLAUDE_CODE_REMOTE_SESSION_ID="$1" "$hooks/comms-log.sh" 2>&1)
  code=$?
}
ok() { # ok <description> <command...>
  local d=$1
  shift
  if "$@"; then ((pass++)); else ((fail++)); echo "FAIL: $d"; [[ -n $out ]] && sed 's/^/    /' <<<"$out"; fi
}
lines() { [[ -f $log ]] && wc -l <"$log" | tr -d ' ' || echo 0; }
last() { tail -n 1 "$log" | jq -r "$1"; }

post() { jq -nc --arg e "${3:-PostToolUse}" --arg n "$1" --argjson i "$2" --arg r "${4:-ok}" \
  '{hook_event_name: $e, tool_name: $n, tool_input: $i, tool_response: $r}'; }
prompt() { jq -nc --arg p "$1" '{hook_event_name: "UserPromptSubmit", prompt: $p}'; }

# Silent outside TARS.
hook cse_lead1 "$(post mcp__claude-code-remote__send_message '{"session_id":"cse_x","message":"hi"}')"
ok "a Lead logs nothing" test "$(lines)" == 0 -a $code == 0

# send_message -> message, to as cse_.
hook cse_tars "$(post mcp__claude-code-remote__send_message '{"session_id":"session_abc123","message":"APPROVED: go"}')"
ok "send_message logs one line" test "$(lines)" == 1
ok "send_message fields" test "$(last '[.from, .to, .kind, .text, .ok] | join("|")')" == 'tars|cse_abc123|message|APPROVED: go|true'
ok "ts is ISO UTC" grep -Eq "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$" <<<"$(last .ts)"
ok "log mode is 600" test "$(stat -c %a "$log" 2>/dev/null || stat -f %Lp "$log")" == 600

# create_session -> brief, to from the tool result.
hook cse_tars "$(post mcp__claude-code-remote__create_session '{"prompt":"Load skills: wf:lead"}' PostToolUse '{"id":"cse_new42","status":"idle"}')"
ok "create_session fields" test "$(last '[.from, .to, .kind, .text, .ok] | join("|")')" == 'tars|cse_new42|brief|Load skills: wf:lead|true'

# A failed call is logged with ok false.
hook cse_tars "$(post mcp__claude-code-remote__send_message '{"session_id":"cse_abc123","message":"x"}' PostToolUseFailure)"
ok "failure logs ok false" test "$(last .ok)" == false

hook cse_tars "$(jq -c '.tool_response = {is_error: true}' <<<"$(post mcp__claude-code-remote__send_message '{"session_id":"cse_abc123","message":"x"}')")"
ok "an error response logs ok false" test "$(last .ok)" == false

# Other tools are ignored.
before=$(lines)
hook cse_tars "$(post mcp__claude-code-remote__get_session '{"session_id":"cse_abc123"}')"
ok "other tools are not logged" test "$(lines)" == "$before"

# Incoming blocks: from the id, to tars; WF-STATUS makes a status.
before=$(lines)
hook cse_tars "$(prompt $'<cross-session-message from-session="session_lead9">\nWF-STATUS: done-verified\nPR: none\n</cross-session-message>\n<cross-session-message from-session="cse_lead8">\nquestion?\n</cross-session-message>')"
ok "two blocks, two lines" test "$(lines)" == $((before + 2))
ok "status block" test "$(tail -n 2 "$log" | head -n 1 | jq -r '[.from, .to, .kind] | join("|")')" == 'cse_lead9|tars|status'
ok "status text excludes the tags" test "$(tail -n 2 "$log" | head -n 1 | jq -r .text)" == $'WF-STATUS: done-verified\nPR: none'
ok "message block" test "$(last '[.from, .to, .kind, .text] | join("|")')" == 'cse_lead8|tars|message|question?'
before=$(lines)
hook cse_tars "$(prompt 'plain operator message')"
ok "operator prompt is not logged" test "$(lines)" == "$before"

# Redaction and the 4000 character cap.
secret="gh"'p_AbCdEf0123456789AbCdEf0123456789AbCd'
long=$(printf 'a%.0s' $(seq 1 5000))
hook cse_tars "$(post mcp__claude-code-remote__send_message "$(jq -nc --arg m "token $secret Bearer abc.def-ghi key sk-live_123 hex 0123456789abcdef0123456789abcdef path /home/u/proj" '{session_id:"cse_r1", message:$m}')")"
ok "tokens are masked" test "$(last .text)" == 'token [redacted] Bearer [redacted] key [redacted] hex [redacted] path /home/u/proj'
hook cse_tars "$(post mcp__claude-code-remote__send_message "$(jq -nc --arg m "x $long" '{session_id:"cse_r2", message:$m}')")"
ok "text is capped at 4000 characters" test "$(last '.text | length')" -le 4000
ok "every line is valid JSON" jq -e . "$log" >/dev/null

# Never fails: bad input, unwritable log.
hook cse_tars 'not json'
ok "bad input exits 0" test $code == 0
chmod 500 "$work/.local/state/wf"
chmod 400 "$log"
hook cse_tars "$(post mcp__claude-code-remote__send_message '{"session_id":"cse_w","message":"x"}')"
ok "unwritable log exits 0" test $code == 0
chmod 700 "$work/.local/state/wf"
chmod 600 "$log"

ok "hooks.json registers the three events" jq -e '
  ([.hooks.PostToolUse[] | select(.hooks[0].command | test("comms-log.sh")) | .matcher] | length) == 1
  and (.hooks.PostToolUseFailure[0].hooks[0].command | test("comms-log.sh"))
  and (.hooks.UserPromptSubmit[0].hooks[0].command | test("comms-log.sh"))' "$hooks/hooks.json" >/dev/null

echo "comms-log: $pass passed, $fail failed"
((fail == 0))
