#!/usr/bin/env bash
# PermissionRequest: nobody answers prompts in a Lead, so deny the call and tell
# the Lead to stop with a RUN: line that TARS can run. Silent elsewhere, so TARS
# and operator sessions still prompt. Exit 2 is not a decision on this event.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
is_lead_session || exit 0
tool=$(field .tool_name)
msg="wf: this needs a permission no one can grant in a Lead. Do not retry or work around it. Stop now: send TARS WF-STATUS waiting-operator"
if [[ $tool == Bash ]]; then
  msg+=" with 'Next: RUN: cd <repo from your brief> && $(field .tool_input.command); VERIFY: <check>' (no secrets in it)"
else
  msg+=" with 'Questions:' naming the $tool action you need"
fi
msg+=", print it, end the turn."
jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny", message: $m}}}'
exit 0
