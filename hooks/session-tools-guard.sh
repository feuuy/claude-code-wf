#!/usr/bin/env bash
# PreToolUse PushNotification|AskUserQuestion: TARS and Leads reach the operator
# only through their assistant, so neither pushes to the phone nor asks in its own pane.
# The operator's own sessions, local or on the runner, keep both tools.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
tool=$(field .tool_name)
if is_tars_session; then
  block "$tool is off in TARS. Report to the operator with wf-notify (needs-operator, done-verified or stuck; wf:tars Notifications)."
fi
is_lead_session || exit 0
block "$tool is off in a Lead. Ask through your stop: WF-STATUS: waiting-operator with Questions: or Next: APPROVAL:, sent to TARS (wf:lead Operator questions)."
