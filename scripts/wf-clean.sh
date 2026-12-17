#!/usr/bin/env bash
# Removes stale, regenerable wf temp items, then prunes dead previews.
# Usage: wf-clean.sh [--dry-run]
# Candidates are the top-level entries of ~/.cache/wf/scratch, and /tmp/wf-* (roots: WF_CLEAN_ROOTS, ':'-separated; a root ending in /* means
# its matches). An entry is removed only when you own it, nothing in it changed
# for WF_CLEAN_DAYS (3) days (mtime and ctime, so a fresh copy with old mtimes stays), it holds no socket or lock file, and no process
# has a file in it open, mapped or as its working directory (a /proc scan).
# If the /proc scan finds nothing it stops and removes nothing (exit 1).
# It also prunes runner session folders: each <sessions>/cse_* (only when WF_CLEAN_SESSIONS_ROOT is set, e.g. <runner base-dir>/_sessions) and its
# .claude-config sibling, together, once nothing in either changed for WF_CLEAN_SESSIONS_DAYS (14) days. It skips the pinned
# TARS id, any id not in ~/.local/state/wf/archived-sessions (a missing or unreadable list or pin skips them all), anything a
# process holds, and any session whose children are not all clean git worktrees with HEAD on a remote. Then it runs
# `git worktree prune` in each source repo it touched. Lead markers in ~/.local/state/wf/lead (cse_<id> and cse_<id>.<suffix>)
# go once their cse_ id is in archived-sessions.
# --dry-run prints what would go and removes nothing.
set -uo pipefail

days=${WF_CLEAN_DAYS:-3}
sdays=${WF_CLEAN_SESSIONS_DAYS:-14}
sessions=${WF_CLEAN_SESSIONS_ROOT:-}   # unset: no session prune
state=${WF_STATE_DIR:-$HOME/.local/state/wf}
cache=${XDG_CACHE_HOME:-$HOME/.cache}
roots=${WF_CLEAN_ROOTS:-$cache/wf/scratch/*:/tmp/wf-*}
proc=${WF_CLEAN_PROC:-/proc}
dry_run=0
# Tests cannot back-date ctime; WF_CLEAN_CTIME=0 checks mtime only.
ctime=(-o -newerct "-$days days")
sctime=(-o -newerct "-$sdays days")
[[ ${WF_CLEAN_CTIME:-1} == 0 ]] && ctime=() sctime=()
case ${1:-} in
  '') ;;
  --dry-run) dry_run=1 ;;
  *) echo "usage: wf-clean.sh [--dry-run]" >&2; exit 2 ;;
esac

# Every path a process holds: open files, cwd, root and mapped files.
in_use=$(
  {
    find "$proc"/[0-9]*/fd "$proc"/[0-9]*/cwd "$proc"/[0-9]*/root -maxdepth 1 -type l -printf '%l\n' 2>/dev/null
    # Drop the first five fields; a loop, as mawk (Debian's awk) lacks {n} intervals.
    awk 'NF >= 6 { for (i = 0; i < 5; i++) sub(/^[^ ]+ +/, ""); if (/^\//) print }' "$proc"/[0-9]*/maps 2>/dev/null
  } | sort -u
)
# The scan always sees at least this shell's own cwd; empty means it failed.
[[ -n $in_use ]] || { echo "wf-clean: cannot read $proc; removing nothing" >&2; exit 1; }

busy() {
  local e=$1
  E=$1 awk 'BEGIN {e = ENVIRON["E"]} index($0, e) == 1 && (length($0) == length(e) || substr($0, length(e) + 1, 1) == "/") {f = 1; exit} END {exit !f}' <<<"$in_use"
}

removed=0 kept=0
IFS=: read -ra globs <<<"$roots"
shopt -s nullglob dotglob
for g in "${globs[@]}"; do
  for e in $g; do
    [[ -e $e && ! -L $e ]] || continue
    # Compare canonical paths with /proc's, in case a parent is a symlink.
    e=$(realpath -e -- "$e" 2>/dev/null) || continue
    [[ -O $e ]] || continue
    # Anything changed recently, any socket or lock, or anything not ours keeps it.
    if [[ -n $(find "$e" -xdev \( -newermt "-$days days" "${ctime[@]}" -o -type s -o -name '*.lock' -o -name lock -o ! -user "$(id -u)" \) -print -quit 2>/dev/null) ]] ||
      busy "$e"; then
      kept=$((kept + 1))
      continue
    fi
    if ((dry_run)); then
      printf 'would remove %s\n' "$e"
    else
      rm -rf --one-file-system -- "$e" && removed=$((removed + 1))
    fi
  done
done
((dry_run)) || echo "wf-clean: removed $removed, kept $kept"

# True when worktree $1 has no uncommitted or untracked work and its HEAD is on a remote branch.
# Ignored files (.env, build output) do not count as work and go with the folder.
clean_worktree() {
  local status ahead
  status=$(git -C "$1" status --porcelain 2>/dev/null) || return 1
  [[ -z $status ]] || return 1
  ahead=$(git -C "$1" rev-list -n 1 HEAD --not --remotes 2>/dev/null) || return 1
  [[ -z $ahead ]]
}

prune_sessions() {
  [[ -n $sessions && -d $sessions ]] || return 0
  local tars archived s id cfg c repos=() pruned=0 skipped=0
  # Without the pin or the archived list nothing is provably safe to delete.
  # The pin may hold the cse_ or session_ form; compare the shared suffix, as hooks/lib.sh does.
  tars=$(head -n 1 -- "$state/tars-session" 2>/dev/null | tr -d '[:space:]') || tars=
  tars=${tars#cse_} tars=${tars#session_}
  if [[ -z $tars ]] || ! archived=$(cat -- "$state/archived-sessions" 2>/dev/null); then
    echo "wf-clean: no TARS pin or archived-sessions list; skipping session prune" >&2
    return 0
  fi
  for s in "$sessions"/cse_*; do
    [[ -d $s && ! -L $s && $s != *.claude-config ]] || continue
    s=$(realpath -e -- "$s" 2>/dev/null) || continue
    id=${s##*/} cfg=$s.claude-config
    if [[ ${id#cse_} == "$tars" ]] || ! grep -Fxq -- "$id" <<<"$archived"; then continue; fi
    local dirs=("$s") wts=() ok=1
    [[ -d $cfg && ! -L $cfg ]] && dirs+=("$cfg")
    for c in "${dirs[@]}"; do
      [[ -O $c ]] && ! busy "$c" &&
        [[ -z $(find "$c" -xdev \( -newermt "-$sdays days" "${sctime[@]}" -o ! -user "$(id -u)" \) -print -quit 2>/dev/null) ]] || ok=0
    done
    # Every child must be a clean, pushed git worktree (a .git file); a full clone or anything else may hold work.
    for c in "$s"/*; do
      [[ -f $c/.git ]] && clean_worktree "$c" && wts+=("$c") || ok=0
    done
    if ((!ok)); then
      skipped=$((skipped + 1))
      continue
    fi
    for c in "${wts[@]}"; do
      repos+=("$(git -C "$c" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")
    done
    if ((dry_run)); then
      printf 'would remove %s\n' "${dirs[@]}"
    else
      rm -rf --one-file-system -- "${dirs[@]}" && pruned=$((pruned + 1))
    fi
  done
  if ((!dry_run)); then
    local uniq=()
    ((${#repos[@]})) && mapfile -t uniq < <(printf '%s\n' "${repos[@]}" | sort -u)
    for c in "${uniq[@]}"; do
      [[ -d $c ]] && git --git-dir="$c" worktree prune
    done
    echo "wf-clean: pruned $pruned sessions, kept $skipped"
  fi
}
prune_sessions

prune_lead_markers() {
  local archived f id
  [[ -d $state/lead ]] && archived=$(cat -- "$state/archived-sessions" 2>/dev/null) || return 0
  for f in "$state"/lead/cse_*; do
    [[ -f $f && ! -L $f ]] || continue
    id=${f##*/} id=${id%%.*}
    grep -Fxq -- "$id" <<<"$archived" || continue
    if ((dry_run)); then
      printf 'would remove %s\n' "$f"
    else
      rm -f -- "$f"
    fi
  done
}
prune_lead_markers
((dry_run)) || "$(dirname -- "$0")/wf-preview.sh" prune
exit 0
