#!/usr/bin/env bash
# PreToolUse Agent: warn (never block) when a subagent launch sets no model and its
# type has no model in wf frontmatter, since nothing inherits (global/AGENTS.md).
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
[[ -z $(field .tool_input.model) ]] || exit 0
type=$(field .tool_input.subagent_type)
case $type in
  wf:worker | wf:explorer | wf:reviewer | wf:product-qa | fork) exit 0 ;;  # frontmatter sets it; a fork runs on the parent model
esac
msg="wf: this Agent call sets no model, so it runs on the parent's model and effort. Set model (and effort) per wf:lead Roles, or use a wf role agent."
jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $m}}'
exit 0
