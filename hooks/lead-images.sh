#!/usr/bin/env bash
# PreToolUse Read: a Lead never opens screenshots or other images; wf:product-qa
# does (wf:lead Delegation). Subagents, TARS and other sessions are not affected.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
read_input
p=$(field .tool_input.file_path)
shopt -s nocasematch
[[ $p =~ \.(png|jpe?g|webp|gif|avif|bmp)$ ]] || exit 0
is_lead_session || exit 0
block "a Lead never opens images ($p). Hand screenshots to wf:product-qa; check fixes with DOM checks or the capture script's Checks."
