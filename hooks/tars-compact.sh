#!/usr/bin/env bash
# SessionStart (compact): after a manual /compact (when auto-compact is off and
# an external tool manages context) TARS reloads its skill and rewrites its pin.
# Silent unless this is the pinned TARS session (lib.sh is_tars_session); Lead
# runner sessions have the same runner variables but another session id.
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
is_tars_session || exit 0
echo "wf: context was compacted. Reload the wf:tars skill."
echo "wf: rewrite the pin with this session's id."
exit 0
