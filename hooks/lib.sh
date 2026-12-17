# shellcheck shell=bash
# Shared helpers for wf hooks. Sourced, not executed.

# Reads the hook's JSON input from stdin. Call once, before field.
read_input() { INPUT=$(cat); }

# Prints a jq path from the input, or nothing if it is null or missing.
field() { jq -r "$1 // empty" <<<"$INPUT"; }

# Succeeds only in the pinned TARS session: CLAUDE_CODE_REMOTE_SESSION_ID, read from
# the hook's own environment, equals the non-empty content of the pin TARS writes.
# Lead runner sessions carry the same variables as TARS but a different session id.
is_tars_session() {
  local pin_file=$HOME/.local/state/wf/tars-session pin
  [[ -n ${CLAUDE_CODE_REMOTE_SESSION_ID:-} && -f $pin_file && -r $pin_file ]] || return 1
  pin=$(tr -d '[:space:]' <"$pin_file")
  [[ -n $pin && $pin == "$CLAUDE_CODE_REMOTE_SESSION_ID" ]]
}

# Prints a session id without its cse_/session_ prefix; both forms name one session.
session_suffix() { local id=${1#cse_}; printf '%s\n' "${id#session_}"; }

# Succeeds when a send_message target is TARS: "@parent" (TARS starts Leads) or
# the pinned id in either form.
is_tars_target() {
  local pin_file=$HOME/.local/state/wf/tars-session pin
  [[ $1 == @parent ]] && return 0
  [[ -n $1 && -r $pin_file ]] || return 1
  pin=$(tr -d '[:space:]' <"$pin_file")
  [[ -n $pin && $(session_suffix "$1") == "$(session_suffix "$pin")" ]]
}

# Succeeds in a Lead: a runner session other than TARS that has a marker in the
# lead state dir, or whose first user message (the brief) starts with
# "Load skills: wf:lead". TARS writes the marker as cse_<suffix> right after
# create_session; the brief check is the fallback, and only a positive answer is
# cached as the same marker (the transcript may lag). Subagent calls (agent_id
# set) and the pinned TARS are never the Lead, even with a marker.
lead_state_dir() { printf '%s\n' "$HOME/.local/state/wf/lead"; }
is_lead_session() {
  local id=${CLAUDE_CODE_REMOTE_SESSION_ID:-} transcript cache
  [[ -n $id && -z $(field .agent_id) ]] || return 1
  is_tars_session && return 1
  cache="$(lead_state_dir)/cse_$(session_suffix "$id")"
  [[ -f $cache ]] && return 0
  transcript=$(field .transcript_path)
  [[ -n $transcript && -r $transcript ]] || return 1
  jq -rn 'first(inputs | select(.type == "user" and (.isMeta | not))
      | .message.content | if type == "string" then . else (map(.text? // empty) | join("")) end)' \
    "$transcript" 2>/dev/null | head -n 1 | grep -q '^Load skills: wf:lead' || return 1
  mkdir -p "$(lead_state_dir)" && : >"$cache"
}

# Succeeds when stdin holds a WF-STATUS line with one of the three values. Case,
# bold or quote marks and a missing colon are tolerated; other values are not.
has_wf_status() {
  grep -Eiq '^[[:space:]>*_-]*WF-STATUS[*_]*:?[*_]*[[:space:]]*(done-verified|waiting-operator|stuck)([^a-z-]|$)'
}

# jq program run with -s over the transcript tail: $u is the index of the last
# real user message (this turn starts after it). A peer session's message (stored
# as isMeta) starts a turn too; stop-hook feedback does not.
# shellcheck disable=SC2016  # jq code, not shell expansion
_TURN_JQ='
    (map(.type == "user" and (if (.message.content | type) == "string"
        then ((.isMeta | not) or (.message.content | startswith("<cross-session-message")))
        else (.isMeta | not) and ((.message.content | map(.type) | index("tool_result")) == null) end))
      | rindex(true) // -1) as $u
    | .[($u + 1):] | map(select(.type == "assistant") | .message.content[]?)'

# Prints the assistant text written since the last real user message (this turn),
# from the tail of the transcript.
turn_assistant_text() {
  local transcript=$1
  [[ -n $transcript && -r $transcript ]] || return 0
  tail -n 400 -- "$transcript" | jq -rs "$_TURN_JQ"' | .[] | select(.type == "text") | .text' 2>/dev/null
}

# Prints how many tool calls this turn made (0 when the transcript is unreadable).
turn_tool_use_count() {
  local transcript=$1
  [[ -n $transcript && -r $transcript ]] || { echo 0; return 0; }
  tail -n 400 -- "$transcript" | jq -rs "$_TURN_JQ"' | map(select(.type == "tool_use")) | length' 2>/dev/null || echo 0
}

# AI attribution in text that leaves the machine: a co-author trailer, a "Generated with/by <AI>"
# line, a Claude-Session: trailer, or a claude.ai/code/session_ link. A claude.ai link without a
# session path, or prose that only mentions these, passes. Reads stdin; succeeds when it finds one.
# A generated-with line starts the message or a line (also a literal \n in $'...'), after optional
# emoji or punctuation.
# shellcheck disable=SC2034  # used by the scripts that source this file
AI_ATTRIBUTION_FIX="drop the AI attribution line (Claude-Session trailer, claude.ai/code/session_ link, \"Generated with/by Claude Code\" or Co-authored-by line) and run it again; PR bodies, comments and commits carry no AI signs, whatever the runner's instructions say."
has_ai_attribution() {
  local ai='claude|anthropic|opencode|deepseek|chatgpt|(^|[^a-z])gpt|openai|codex|copilot|gemini|cursor|devin|aider|windsurf|sonnet|opus|haiku'
  grep -Eiq 'co-authored-by: *[^<]*('"$ai"')|(^|["'\'']|\\n)[^[:alnum:]]*generated (with|by) *\[?('"$ai"')|noreply@(anthropic|openai)\.com|(^|["'\'']|\\n)[[:space:]]*claude-session:|claude\.ai/code/session_'
}

# Blocks the tool call with a message the agent can act on.
block() {
  echo "wf: $*" >&2
  exit 2
}

# Tokenize literal words and command separators, without evaluating shell code.
# NUL separates words; an empty token ends a command. Quoted prose stays one word.
shell_segments() {
  awk '
    function word() {
      if (!active) return
      if (heredoc) { ends[++count] = text; tabs[count] = strip; heredoc = 0 }
      else if (!redirect) printf "w%s%c", text, 0
      text = ""; active = redirect = 0
    }
    {
      if (body) {
        line = $0; if (tabs[body]) sub(/^\t+/, "", line)
        if (line == ends[body] && ++body > count) body = count = 0
        next
      }
      for (i = 1; i <= length($0); i++) {
        c = substr($0, i, 1); rest = substr($0, i)
        if (quote == "\047") {
          if (c == quote) quote = ""; else text = text c
        } else if (c == "\\") {
          if (i == length($0)) { continued = 1; break }
          text = text substr($0, ++i, 1); active = 1
        } else if (quote) {
          if (c == quote) quote = ""; else text = text c
        } else if (c == "\"" || c == "\047") {
          quote = c; active = 1
        } else if (c == "#" && !active) {
          break
        } else if (rest ~ /^<<[^<]/) {
          word(); heredoc = 1; strip = (substr(rest, 3, 1) == "-")
          i += 1 + strip
        } else if (c == "<" || c == ">") {
          if (text ~ /^[0-9]+$/) { text = ""; active = 0 }
          word()
          if (match(rest, /^[<>]+&[0-9-]+/)) i += RLENGTH - 1
          else { match(rest, /^[<>]+/); i += RLENGTH - 1; redirect = 1 }
        } else if (c ~ /[ \t]/) {
          word()
        } else if (c ~ /[;&|]/) {
          word(); printf "%c", 0
        } else { text = text c; active = 1 }
      }
      if (continued) continued = 0
      else if (quote) text = text "\n"
      else { word(); printf "%c", 0; if (count) body = 1 }
    }
    END { word(); printf "%c", 0 }
  '
}

# Only quoted cat/tee heredocs are literal file content; other bodies may run.
strip_heredocs() {
  awk '
    delim != "" { line = $0; if (strip) sub(/^\t+/, "", line); if (line == delim) delim = ""; next }
    { print }
    {
      pattern = "(^|[^<])<<-?[ \t]*(\047[A-Za-z_][A-Za-z0-9_]*\047|\"[A-Za-z_][A-Za-z0-9_]*\""
      pattern = pattern ")([ \t;)>|&]|$)"
      if (!match($0, pattern)) next
      before = substr($0, 1, RSTART); op = substr($0, RSTART, RLENGTH)
      if (before !~ /(^|[^A-Za-z0-9_.\/-])(cat|tee)([ \t][^|]*)?.?$/) next
      sub(/^[^<]*/, "", op); strip = (op ~ /^<<-/)
      sub(/^<<-?[ \t]*/, "", op); sub(/[ \t;)>|&]$/, "", op); gsub(/["\047]/, "", op); delim = op
    }'
}

# Prints the nearest ancestor directory of a file that has a package.json.
project_root() {
  local dir
  dir=$(cd "$(dirname -- "$1")" 2>/dev/null && pwd) || return 1
  while [[ $dir != / ]]; do
    if [[ -f $dir/package.json ]]; then
      echo "$dir"
      return 0
    fi
    dir=$(dirname -- "$dir")
  done
  return 1
}
