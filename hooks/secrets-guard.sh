#!/usr/bin/env bash
# PreToolUse: keeps .env files, Claude's .credentials.json
# out of the model's context and unchanged.
# .env.example is allowed. Read/Edit/Write/Grep block by the target's name.
# Bash blocks words naming a secrets file (except --exclude/--exclude-dir
# arguments), and unquoted globs that expand to one in the hook's cwd.
# It skips quoted cat/tee heredoc bodies (literal text being written), so
# docs and config mentioning .env can be written. It does not see through
# variables, command substitution or quoting tricks; globs inside "$(...)"
# are skipped too. It catches mistakes, not deliberate evasion.
set -euo pipefail
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"

is_secret_file() {
  local b
  b=$(basename -- "$1")
  [[ $b == .env || ($b == .env.* && $b != .env.example) || $b == .credentials.json ]]
}

deny() { block "$1 is a secrets file. Ask the operator for the values you need, or use .env.example."; }

read_input
case $(field .tool_name) in
  Read | Edit | MultiEdit | Write | NotebookEdit)
    p=$(field .tool_input.file_path)
    [[ -n $p ]] && is_secret_file "$p" && deny "$p"
    ;;
  Grep)
    p=$(field .tool_input.path)
    g=$(field .tool_input.glob)
    [[ -n $p ]] && is_secret_file "$p" && deny "$p"
    [[ $g == *.env* && $g != *.env.example ]] && deny "$g"
    [[ $g == *credentials* ]] && deny "$g"
    # A search rooted at a Claude config directory would reach .credentials.json.
    [[ -n $p && -e $p/.credentials.json ]] && deny "$p/.credentials.json"
    ;;
  Bash)
    cmd=$(field .tool_input.command)
    cwd=$(field .cwd)
    cwd=${cwd:-$PWD}
    # Drops the body of a quoted heredoc fed to cat or tee: that body is
    # literal text written somewhere. Other heredocs may run as code (python,
    # bash) or expand $(...), so their bodies are still checked.
    cmd=$(strip_heredocs <<<"$cmd")
    previous=
    while IFS= read -r word; do
      if [[ $previous != --exclude && $previous != --exclude-dir && $word != *["*?["]* ]] && is_secret_file "$word"; then
        deny "$word"
      fi
      previous=$word
    done < <(grep -Eo "[^[:space:]\"'<>|;&()=:]+" <<<"$cmd" || true)
    # A placeholder keeps argument positions, so --exclude skips only its own word.
    unquoted=$(awk '
      { cmd = cmd $0 "\n" }
      END { gsub(/\\./, "", cmd); gsub(/"[^"]*"|\047[^\047]*\047/, "q", cmd); printf "%s", cmd }
    ' <<<"$cmd")
    previous=
    while IFS= read -r word; do
      if [[ $word == *["*?["]* ]]; then
        # Unquoted on purpose: the expansion is the glob match.
        # shellcheck disable=SC2086
        matches=$(cd -- "$cwd" 2>/dev/null && shopt -s nullglob && printf '%s\n' $word) || matches=
        while IFS= read -r m; do
          [[ -n $m ]] && is_secret_file "$m" && deny "$m"
        done <<<"$matches"
      fi
      previous=$word
    done < <(grep -Eo "[^[:space:]\"'<>|;&()=:]+" <<<"$unquoted" || true)
    ;;
esac
exit 0
