#!/usr/bin/env bash
# PreToolUse on the GitHub MCP tools that write PR, issue and review text: refuses a title or body
# with AI attribution (Claude-Session trailer, claude.ai/code/session_ link, "Generated with Claude
# Code" line, AI co-author). git-guard does the same for gh and git commit; both share
# has_ai_attribution in lib.sh.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
# Every string the call sends (title, body, comment text); an unreadable input blocks.
text=$(jq -r '[.tool_input | .. | strings] | join("\n")' <<<"$INPUT") ||
  block "could not read the GitHub tool input; blocking."
! has_ai_attribution <<<"$text" || block "$AI_ATTRIBUTION_FIX"
exit 0
