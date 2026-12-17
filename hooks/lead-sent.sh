#!/usr/bin/env bash
# PostToolUse (send_message): in a Lead, a message to TARS leaves a marker that
# lead-stop.sh checks, so a stop without its WF-STATUS message is caught. Only a
# message carrying a valid WF-STATUS line counts. The sent text is kept in .last.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
is_lead_session || exit 0
is_tars_target "$(field .tool_input.session_id)" || exit 0
has_wf_status <<<"$(field .tool_input.message)" || exit 0
# .last keeps the block that was sent, so a later turn that only acknowledges a
# TARS message can stop without sending it again (lead-stop.sh).
field .tool_input.message >"$(lead_state_dir)/$CLAUDE_CODE_REMOTE_SESSION_ID.last"
: >"$(lead_state_dir)/$CLAUDE_CODE_REMOTE_SESSION_ID.sent"
exit 0
