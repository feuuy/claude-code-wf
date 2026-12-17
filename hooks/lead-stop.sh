#!/usr/bin/env bash
# Stop: a Lead ends a turn only after printing its WF-STATUS block and sending it
# to TARS with send_message. The block may be printed before the send (TARS can
# archive the session seconds after the send), so any assistant text in this
# turn counts. Blocks once per stop; silent elsewhere.
# Finish all tidy work before the final send: the send is the last action and
# nothing substantive follows it. A later turn that only reads a TARS message
# (no tool calls) and leaves the last sent block unchanged ends with a short
# "ack" text instead of sending the block again.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
is_lead_session || exit 0
marker="$(lead_state_dir)/$CLAUDE_CODE_REMOTE_SESSION_ID.sent"
sent=0
[[ -f $marker ]] && sent=1
rm -f -- "$marker"  # every pass clears it, so it never carries into the next turn
[[ $(field .stop_hook_active) == true ]] && exit 0
# Background work wakes the Lead later; that idle is not a stop.
[[ $(jq '(.background_tasks // []) | length' <<<"$INPUT") == 0 ]] || exit 0
last="$(lead_state_dir)/$CLAUDE_CODE_REMOTE_SESSION_ID.last"
if ((!sent)) && [[ -s $last ]]; then
  text=$(field .last_assistant_message)
  [[ -n $text ]] || text=$(turn_assistant_text "$(field .transcript_path)")
  if [[ $(turn_tool_use_count "$(field .transcript_path)") == 0 && ${#text} -le 300 ]] &&
    grep -Eiq '^[[:space:]*_]*ack\b' <<<"$text" && ! has_wf_status <<<"$text"; then
    exit 0
  fi
fi
missing=()
{ has_wf_status <<<"$(field .last_assistant_message)" || has_wf_status <<<"$(turn_assistant_text "$(field .transcript_path)")"; } ||
  missing+=("print the WF-STATUS block (status done-verified, waiting-operator or stuck) in your reply before the send")
((sent)) || missing+=("send the same WF-STATUS block to TARS with send_message as your last tool call")
((${#missing[@]})) || exit 0
reason="wf: a Lead stop needs its WF-STATUS block. Finish all tidy work first; the send is your last action and nothing substantive follows it. Before ending the turn: $(printf '%s; ' "${missing[@]}")then end the turn. (A turn that only read a TARS message, made no tool calls and leaves your last sent block unchanged may end with a short text starting 'ack' instead.)"
jq -n --arg r "${reason%; }" '{decision: "block", reason: $r}'
exit 0
