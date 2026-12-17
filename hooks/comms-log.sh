#!/usr/bin/env bash
# PostToolUse / PostToolUseFailure (create_session, send_message) and UserPromptSubmit:
# in the pinned TARS session only, appends every TARS<->Lead message to
# ~/.local/state/wf/comms.jsonl, one JSON object per line:
#   {"ts", "from", "to", "kind": "message"|"status"|"brief", "text" (first 4000 chars), "ok"}
# Only TARS logs, so nothing is logged twice. Secrets are masked before writing.
# Never blocks or fails a call: always exits 0, errors go to stderr.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"

# Masks token-like strings: ghp_/gho_/ghs_/github_pat_, sk-, xox?-, Bearer <x>, and
# any run of 32 or more hex, base64 or url-safe characters (a slash ends a run, so paths stay readable).
redact() {
  sed -E \
    -e 's/(gh[pousr]_|github_pat_|sk-|xox[a-z]-)[A-Za-z0-9_-]+/[redacted]/g' \
    -e 's/([Bb]earer)[[:space:]]+[A-Za-z0-9._~+\/=-]+/\1 [redacted]/g' \
    -e 's/[A-Za-z0-9+_=-]{32,}/[redacted]/g'
}

# Normalises a session id to its cse_ form.
cse_id() { printf 'cse_%s\n' "$(session_suffix "$1")"; }

# log_line <from> <to> <kind> <text> <ok>
log_line() {
  local dir=$HOME/.local/state/wf text
  # Cut first so a secret split by the cut cannot survive, then mask.
  text=$(printf '%s' "$4" | head -c 4000 | redact)
  (
    umask 077
    mkdir -p "$dir" && jq -nc --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg f "$1" --arg t "$2" \
      --arg k "$3" --arg x "$text" --argjson ok "$5" \
      '{ts: $ts, from: $f, to: $t, kind: $k, text: $x, ok: $ok}' >>"$dir/comms.jsonl"
  )
}

main() {
  read_input
  is_tars_session || return 0
  local event ok=true tool id text from
  event=$(field .hook_event_name)
  case $event in
    UserPromptSubmit)
      # Each <cross-session-message from-session="..."> block is one entry.
      local prompt block
      prompt=$(field .prompt)
      while IFS= read -r -d '' block; do
        from=$(grep -oE 'from-session="[^"]+"' <<<"$block" | head -n 1 | sed -E 's/from-session="([^"]+)"/\1/')
        [[ -n $from ]] || continue
        text=$(printf '%s' "$block" | sed -e '1d' -e '$d')
        kind=message
        grep -q 'WF-STATUS' <<<"$text" && kind=status
        log_line "$(cse_id "$from")" tars "$kind" "$text" true
      done < <(printf '%s' "$prompt" | awk '
        /^<cross-session-message[ >]/ { inb = 1; buf = "" }
        inb { buf = buf $0 "\n" }
        inb && /<\/cross-session-message>/ { printf "%s%c", buf, 0; inb = 0 }')
      ;;
    PostToolUse | PostToolUseFailure)
      [[ $event == PostToolUseFailure ]] && ok=false
      [[ $(jq -r '(.tool_response | if type == "object" then .is_error else null end) // empty' <<<"$INPUT") == true ]] && ok=false
      tool=$(field .tool_name)
      case $tool in
        *__send_message)
          id=$(field .tool_input.session_id)
          [[ -n $id ]] || return 0
          [[ $id == @* ]] || id=$(cse_id "$id")
          log_line tars "$id" message "$(field .tool_input.message)" "$ok"
          ;;
        *__create_session)
          id=$(jq -r '.tool_response // empty | if type == "string" then . else tojson end' <<<"$INPUT" |
            grep -oE '(cse|session)_[A-Za-z0-9]+' | head -n 1)
          [[ -n $id ]] && id=$(cse_id "$id") || id=unknown
          log_line tars "$id" brief "$(field .tool_input.prompt)" "$ok"
          ;;
      esac
      ;;
  esac
}

main 2>&1 >/dev/null | head -c 2000 >&2
exit 0
