#!/usr/bin/env bash
# Catch ordinary git/gh mistakes in literal commands, not deliberate evasion.
set -Eeuo pipefail
trap 'echo "wf: git-guard failed; blocking" >&2; exit 2' ERR
# shellcheck source=hooks/lib.sh
source "$(dirname -- "$0")/lib.sh"
# shellcheck source=hooks/gh-text.sh
source "$(dirname -- "$0")/gh-text.sh"
read_input
current_dir=$(field .cwd)
current_dir=${current_dir:-$PWD}
state_changed=0
directory_unresolved=0

check_commit() {
  local dir=$1 all=0 t flags k
  shift
  [[ $(git -C "$dir" branch --show-current) != @(main|master) ]] || block "commit on a feature branch, not main/master."
  while (($#)); do
    t=$1; shift
    case $t in
      --no-verify) block "--no-verify skips git hooks." ;;
      --all) all=1 ;;
      --include|--only|--pathspec-from-file|--pathspec-from-file=*|--patch|--interactive|--)
        block "stage the files, then commit." ;;
      -m|--message|-F|--file|-C|--reuse-message|-c|--reedit-message|-t|--template|--author|--date|--cleanup|--trailer|--fixup|--squash)
        (($# == 0)) || shift ;;
      --*) ;; # Abbreviated options are outside this guard's threat model.
      -*)
        flags=${t#-}
        for ((k=0; k<${#flags}; k++)); do
          case ${flags:k:1} in
            n) block "git commit -n skips git hooks." ;;
            a) all=1 ;;
            i|o|p) block "stage the files, then commit." ;;
            m|F|C|c|t) ((k+1 < ${#flags} || $# == 0)) || shift; break ;;
            S) break ;;
          esac
        done ;;
      *) block "stage the files, then commit." ;;
    esac
  done
  command -v gitleaks >/dev/null || block "gitleaks is required before committing."
  local diff_args=(--cached) scanner=(gitleaks stdin) status
  gitleaks stdin --help >/dev/null 2>&1 || scanner=(gitleaks detect --no-git --pipe)
  for t in staged tracked; do
    [[ $t != tracked ]] || { ((all)) || break; diff_args=(HEAD); }
    # Added lines allow secret removal; -a scans HEAD as well as the index.
    git -C "$dir" diff --no-ext-diff --no-textconv --unified=0 "${diff_args[@]}" -- |
      sed -n '/^+++ /d; s/^+//p' |
      (cd "$dir" && "${scanner[@]}" --redact --no-banner) >/dev/null 2>&1 && status=0 || status=$?
    ((status == 0)) || block "gitleaks found secrets or could not scan the changes."
  done
}

check_push() {
  local dir=$1 force=0 repo='' t branch src dst positional=()
  shift
  while (($#)); do
    t=$1; shift
    case $t in
      --no-verify) block "--no-verify skips git hooks." ;;
      --force|-f) force=1 ;;
      --mirror|--all|--tags|--follow-tags) block "git push $t is not allowed." ;;
      --repo) repo=${1:-}; (($# == 0)) || shift ;;
      --repo=*) repo=${t#*=} ;;
      -o|--push-option|--receive-pack|--exec) (($# == 0)) || shift ;;
      -*) [[ $t == --* || $t != *f* ]] || force=1 ;;
      *) positional+=("$t") ;;
    esac
  done
  branch=$(git -C "$dir" branch --show-current 2>/dev/null || true)
  local refs=("${positional[@]}")
  [[ -n $repo ]] || refs=("${positional[@]:1}")
  ((${#refs[@]})) || refs=("$branch")
  for t in "${refs[@]}"; do
    if [[ $t == +* ]]; then force=1; t=${t#+}; fi
    src=${t%%:*}; dst=${t##*:}
    [[ $dst != HEAD ]] || dst=$branch
    [[ $dst != @(main|master|refs/heads/main|refs/heads/master) ]] || block "pushing to main/master is not allowed."
    [[ $src != refs/tags/* && $dst != refs/tags/* ]] || block "pushing tags is not allowed."
    if [[ -n $src ]] && git -C "$dir" show-ref --verify --quiet "refs/tags/$src" &&
      ! git -C "$dir" show-ref --verify --quiet "refs/heads/$src"; then
      block "pushing tags is not allowed."
    fi
  done
  # Explicit force also overrides a stale lease.
  ((force == 0)) || block "use --force-with-lease without --force, -f or +refspecs."
}

check_tag() {
  local list=0 create=0 named=0 t
  while (($#)); do
    t=$1; shift
    case $t in
      -l|--list|-n*|-v|--verify|-d|--delete|--contains=*|--no-contains=*|--merged=*|--no-merged=*|--points-at=*) list=1 ;;
      --contains|--no-contains|--merged|--no-merged|--points-at) list=1; (($# == 0)) || shift ;;
      --sort|--format) (($# == 0)) || shift ;;
      -a|--annotate|-s|--sign|-f|--force|-m|--message*|-F|--file*|-u|--local-user*|--trailer*|-e|--edit) create=1 ;;
      --*) ;;
      -*) [[ ${t#-} != *[asfmFue]* ]] || create=1 ;;
      *) named=1 ;;
    esac
  done
  { ((create == 0)) && { ((list)) || ((named == 0)); }; } || block "creating tags is not allowed; releases run as one approved release command (wf:ship references/release.md)."
}

check_gh_api() {
  local write=0 release=0 t
  while (($#)); do
    t=$1; shift
    case $t in
      -X|--method) if [[ ${1^^} == GET ]]; then write=-1; elif ((write >= 0)); then write=1; fi; (($# == 0)) || shift ;;
      -X*|--method=*) t=${t#-X}; t=${t#--method=}; if [[ ${t^^} == GET ]]; then write=-1; elif ((write >= 0)); then write=1; fi ;;
      -f|-F|--field|--raw-field|--input|-f?*|-F?*|--field=*|--raw-field=*|--input=*) ((write < 0)) || write=1; [[ $t == *?=* || $t == -[fF]?* ]] || { (($# == 0)) || shift; } ;;
      -*) ;;
      *) [[ $t != */releases* && $t != */git/refs* && $t != releases* && $t != git/refs* ]] || release=1 ;;
    esac
  done
  ((write <= 0 || release == 0)) || block "gh api writes to releases or git refs are not allowed; releases run as one approved release command (wf:ship references/release.md)."
}

# TARS, a Lead or a Lead's subagent: the agent_id exclusion in is_lead_session
# is dropped here, so a delegate cannot send into another session either.
tars_or_lead() {
  is_tars_session && return 0
  local INPUT=$INPUT
  INPUT=$(jq -c 'del(.agent_id)' <<<"$INPUT")
  is_lead_session
}

check_command() {
  local dir=$current_dir dir_unresolved=$directory_unresolved t sub i=0 config_read=0 config_write=0
  while [[ ${words[i]:-} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do
    case ${words[i]%%=*} in
      GH_CONFIG_DIR|GIT_SSH_COMMAND|GH_TOKEN|GITHUB_TOKEN) block "do not change the configured GitHub account." ;;
    esac
    i=$((i+1))
  done
  set -- "${words[@]:i}"
  (($#)) || return 0
  case $1 in
    unset|export|env)
      for t in "${@:2}"; do
        case ${t%%=*} in
          GH_CONFIG_DIR|GIT_SSH_COMMAND|GH_TOKEN|GITHUB_TOKEN) block "do not change the configured GitHub account." ;;
        esac
      done ;;
    cd)
      t=
      if (($# == 2)) && [[ $2 != -* ]]; then t=$2
      elif (($# == 3)) && [[ $2 == -- ]]; then t=$3
      fi
      if ((directory_unresolved == 0)) && [[ -n $t && $t != - && $t != *[\$\`\*\?\[\]\{\}\~]* ]]; then
        current_dir=$(cd -- "$dir" && cd -- "$t" && pwd) || directory_unresolved=1
      else directory_unresolved=1
      fi
      return 0 ;;
    pushd|popd)
      directory_unresolved=1
      return 0 ;;
    claude|*/claude)
      # --cloud sends into another session, the path the assistant uses to speak as the operator.
      for t in "${@:2}"; do
        [[ $t != --cloud && $t != --cloud=* ]] || ! tars_or_lead ||
          block "claude --cloud is off in TARS and Leads; only the operator, through their assistant, sends into sessions. Use send_message."
      done ;;
    gh)
      [[ ${2:-} != auth || ${3:-} == status ]] || block "only gh auth status is allowed."
      # The guard reads its own env, so an inline assignment does not unlock releases.
      [[ ${2:-} != release || ${3:-} != @(create|upload|edit) ]] || is_tars_session || block "only TARS runs releases; hand the approved command over per wf:ship references/release.md."
      [[ ${2:-} != api ]] || check_gh_api "${@:3}"
      if [[ ${2:-} == pr && ${3:-} == merge ]]; then
        for t in "${@:4}"; do [[ $t != --admin ]] || block "--admin bypasses required checks and reviews."; done
      fi ;;
  esac
  if [[ $1 == git ]]; then
    shift
    while (($#)); do
      case $1 in
        -C|-C?*)
          t=${1#-C}; shift
          if [[ -z $t ]]; then t=${1:-}; (($# == 0)) || shift; fi
          [[ $t != *[\$\`\*\?\[\]\{\}\~]* ]] || dir_unresolved=1
          [[ $t == /* ]] && dir=$t || dir="$dir/$t" ;;
        -c|-c?*)
          t=${1#-c}; shift
          if [[ -z $t ]]; then t=${1:-}; (($# == 0)) || shift; fi
          [[ ${t,,} != core.sshcommand=* ]] || block "do not change core.sshCommand." ;;
        -*) shift ;;
        *) break ;;
      esac
    done
    sub=${1:-}; (($# == 0)) || shift
    if [[ $sub == config ]]; then
      for t in "$@"; do
        case $t in
          --get|--get-all|--get-regexp|--get-urlmatch|--list|-l) config_read=1 ;;
          --add|--replace-all|--unset|--unset-all|--rename-section|--remove-section|set|unset) config_write=1 ;;
        esac
      done
      for t in "$@"; do
        [[ ${t,,} == core.sshcommand* ]] || continue
        { ((config_write == 0)) && { ((config_read)) || [[ $t == "${!#}" ]]; }; } || block "do not change core.sshCommand."
      done
    fi
    if [[ $sub == @(commit|push) ]]; then
      ((dir_unresolved == 0)) || block "could not follow the directory change; run it and git commit/push in separate tool calls with a literal working directory."
      ((state_changed == 0)) || block "run other git commands and git commit/push in separate tool calls."
    fi
    # Earlier mutations have not run yet, so later checks would use stale state.
    case $sub in
      status|diff|log|show|rev-parse|ls-files) ;;
      tag) check_tag "$@"; (($# == 0)) || state_changed=1 ;;
      remote) [[ $# == 0 || ( $# == 1 && $1 == -v ) || ${1:-} == @(show|get-url) ]] || state_changed=1 ;;
      branch)
        for t in "$@"; do [[ $t == @(-a|-r|-v|-vv|--list|--merged|--no-merged|--contains|--show-current) || $t == @(--merged|--no-merged|--contains)=* ]] || state_changed=1; done ;;
      stash) [[ ${1:-} == @(list|show) ]] || state_changed=1 ;;
      config) ((config_write == 0)) && { ((config_read)) || [[ $# == 1 && $1 != -* && $1 == *.* ]]; } || state_changed=1 ;;
      commit) check_attribution "$raw_command"; check_message_files "$dir" "$@"; check_gh_text "$dir" commit "$@"; check_commit "$dir" "$@" ;;
      push) check_push "$dir" "$@" ;;
      *) state_changed=1 ;;
    esac
  elif [[ $1 == gh && ${2:-} == @(pr|issue|release|api) ]]; then
    check_attribution "$raw_command"
    # gh api -F is a field, not a file.
    [[ $2 == api ]] || check_message_files "$dir" "${@:3}"
    [[ $2 != @(pr|issue|release) || ${3:-} != @(create|edit) ]] || check_gh_text "$dir" "$2" "${@:4}"
  fi
  return 0
}

# Reads the message file named by -F|--file|--body-file|--notes-file; expands a leading ~/,
# skips stdin and unreadable files.
check_message_files() {
  local dir=$1 t file
  shift
  while (($#)); do
    t=$1; shift; file=
    case $t in
      -F|--file|--body-file|--notes-file) file=${1:-}; (($# == 0)) || shift ;;
      --file=*|--body-file=*|--notes-file=*) file=${t#*=} ;;
      -F?*) file=${t#-F} ;;
      # Combined short flags (-sF file, -sFfile), as check_commit walks them.
      -[!-]*F*) file=${t#*F}; [[ -n $file ]] || { file=${1:-}; (($# == 0)) || shift; } ;;
    esac
    [[ -n $file && $file != - ]] || continue
    [[ $file != \~/* ]] || file=$HOME/${file#\~/}
    [[ $file == /* ]] || file=$dir/$file
    [[ -f $file && -r $file ]] || continue
    check_attribution "$(<"$file")"
  done
}

# Style check of the title and body of a gh pr|issue|release create|edit or a git commit
# (hooks/gh-text.sh; skills/standards/references/github-writing.md). Inline values and
# readable message files are checked; stdin and unreadable files are skipped.
check_gh_text() {
  local dir=$1 kind=$2 t v file title='' body='' out
  shift 2
  while (($#)); do
    t=$1; shift; v=; file=
    case $t in
      --title=*|--message=*|--body=*|--notes=*|--body-file=*|--notes-file=*|--file=*) v=${t#*=} ;;
      --title|--message|--body|--notes|--body-file|--notes-file|--file) v=${1:-}; (($# == 0)) || shift ;;
      -m|-t|-b|-n|-F|-[!-]*[mF]) v=${1:-}; (($# == 0)) || shift ;;
      -m?*|-t?*|-b?*|-F?*) v=${t:2} ;;
    esac
    # Text built by a command substitution is not known yet.
    # shellcheck disable=SC2016
    [[ -n $v && $v != *'$('* ]] || continue
    # gh -m is a milestone and git -t a template, not text.
    [[ $t != -m* || $kind == commit ]] || continue
    [[ $t != -t || $kind != commit ]] || continue
    case $t in
      --body-file|--notes-file|--file|-F|-F?*|--body-file=*|--notes-file=*|--file=*) file=$v ;;
      -[!-]*F) file=$v ;;
    esac
    if [[ -n $file ]]; then
      [[ $file != - ]] || continue
      [[ $file != \~/* ]] || file=$HOME/${file#\~/}
      [[ $file == /* ]] || file=$dir/$file
      [[ -f $file && -r $file ]] || continue
      body+=$(<"$file")$'\n'
      continue
    fi
    case $t in
      --title|--title=*|-t|-t?*) title=$v ;;
      -m|--message|--message=*|-m?*|-[!-]*m)
        # The first -m is the subject; later ones are body paragraphs.
        if [[ $kind == commit && -z $title ]]; then title=${v%%$'\n'*}; [[ $v != *$'\n'* ]] || body+=${v#*$'\n'}$'\n'; else body+=$v$'\n'; fi ;;
      *) body+=$v$'\n' ;;
    esac
  done
  out=$(gh_text_check "$kind" "$title" "$body") && return 0
  block "the GitHub text reads as internal; fix it (skills/standards/references/github-writing.md):
$out"
}

check_attribution() {
  ! has_ai_attribution <<<"$1" || block "$AI_ATTRIBUTION_FIX"
}
raw_command=$(field .tool_input.command)
# Keep sequence state in one consumer; pipefail also blocks on tokenizer failure.
shell_segments <<<"$raw_command" | {
  words=()
  while IFS= read -r -d '' token; do
    if [[ -n $token ]]; then words+=("${token:1}"); else check_command; words=(); fi
  done
}
