#!/usr/bin/env bash
# PreToolUse: no session starts a production deploy or runs arbitrary pipeline code on Jenkins.
# MCP: replay, trigger, rebuild, create and update are blocked; reads stay open. Builds and scans
# go through wf-jenkins, which only rebuilds PR jobs with DEPLOY_PRODUCTION=false.
# Bash: blocks any literal command that sets DEPLOY_PRODUCTION to a true value (heredoc bodies
# written with cat/tee are text, so Jenkinsfiles can still be written). It catches mistakes, not
# deliberate evasion.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
tool=$(field .tool_name)
case $tool in
  Bash) ;;
  *) # only wired on the blocked MCP tools; an unreadable tool name blocks too
    block "this Jenkins tool is blocked: it can start a production deploy or run arbitrary pipeline code. Use wf-jenkins rebuild <job>/PR-<n> or wf-jenkins scan <job>; anything else goes to the operator."
    ;;
esac
cmd=$(field .tool_input.command | strip_heredocs)
if grep -Eiq '(^|[^A-Za-z0-9_])DEPLOY_PRODUCTION["'\'']?[[:space:]]*[=:][[:space:]]*["'\'']?(true|1|yes|on)([^A-Za-z0-9_]|$)' <<<"$cmd" ||
  grep -Eiq 'DEPLOY_PRODUCTION["'\'']?[[:space:]]*,[[:space:]]*["'\'']?value["'\'']?[[:space:]]*:[[:space:]]*["'\'']?(true|1|yes|on)' <<<"$cmd"; then
  block "DEPLOY_PRODUCTION=true starts a production deploy, which only the operator runs (global/AGENTS.md, Reserved)."
fi
exit 0
