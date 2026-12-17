#!/usr/bin/env bash
# shellcheck disable=SC2016  # fake scripts are written with literal $ expressions
# Tests scripts/wf-clean.sh against a fake tree and a fake /proc.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
pass=0 fail=0
check() {
  local name=$1; shift
  if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $name"; fi
}

# Never reach the real session folders or state.
export WF_CLEAN_SESSIONS_ROOT=$work/no-sessions WF_STATE_DIR=$work/state
# A copy of the scripts so prune runs a fake wf-preview.
mkdir -p "$work/scripts" "$work/root" "$work/proc/42/fd" "$work/proc/43/fd"
cp "$repo/scripts/wf-clean.sh" "$work/scripts/"
printf '#!/usr/bin/env bash\necho "$@" >"%s/prune.argv"\n' "$work" >"$work/scripts/wf-preview.sh"
chmod +x "$work/scripts/"*
r=$work/root
old() { touch -d '5 days ago' "$@"; }
mkdir -p "$r/old-dir/sub" "$r/young-dir" "$r/open-dir" "$r/cwd-dir" "$r/map-dir" "$r/sock-dir" "$r/lock-dir" "$r/new-inside"
echo x >"$r/old-file"; echo x >"$r/old-dir/sub/f"; echo x >"$r/young-dir/f"
echo x >"$r/open-dir/f"; echo x >"$r/map-dir/lib.so"; echo x >"$r/lock-dir/run.lock"
echo x >"$r/new-inside/f"
python3 -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])' "$r/sock-dir/s"
ln -s "$r/old-dir" "$r/old-link"
find "$r" -mindepth 1 ! -path "$r/young-dir*" ! -path "$r/new-inside/f" -exec touch -h -d '5 days ago' {} +
old "$r/new-inside"
ln -s "$r/open-dir/f" "$work/proc/42/fd/3"
ln -s "$r/cwd-dir" "$work/proc/43/cwd"
printf '7f00-7f01 r-xp 0 08:01 1 %s\n' "$r/map-dir/lib.so" >"$work/proc/43/maps"
ln -s "$r/open-dirX" "$work/proc/42/fd/4"  # a prefix that is not the entry

export WF_CLEAN_ROOTS="$r/*" WF_CLEAN_PROC=$work/proc
WF_CLEAN_CTIME=1 "$work/scripts/wf-clean.sh" >/dev/null
check "fresh ctime keeps an entry with old mtimes" test -e "$r/old-file"
export WF_CLEAN_CTIME=0
rm -f "$work/prune.argv"
out=$("$work/scripts/wf-clean.sh" --dry-run)
check "dry-run lists old entries" bash -c 'grep -qx "would remove $1/old-file" <<<"$2" && grep -qx "would remove $1/old-dir" <<<"$2"' _ "$r" "$out"
check "dry-run removes nothing" test -e "$r/old-file"
check "dry-run skips prune" test ! -e "$work/prune.argv"

"$work/scripts/wf-clean.sh" >/dev/null
check "old file removed" test ! -e "$r/old-file"
check "old dir removed" test ! -e "$r/old-dir"
check "symlink entry left alone" test -L "$r/old-link"
check "young dir kept" test -e "$r/young-dir"
check "dir with a new file kept" test -e "$r/new-inside/f"
check "dir with an open file kept" test -e "$r/open-dir/f"
check "a process cwd kept" test -e "$r/cwd-dir"
check "a mapped file's dir kept" test -e "$r/map-dir/lib.so"
check "dir with a socket kept" test -S "$r/sock-dir/s"
check "dir with a lock kept" test -e "$r/lock-dir/run.lock"
check "prune ran" test "$(cat "$work/prune.argv")" = prune
check "bad flag exits 2" bash -c '"$1" --nope 2>/dev/null; test $? -eq 2' _ "$work/scripts/wf-clean.sh"

old "$r/young-dir"/f "$r/young-dir"
WF_CLEAN_PROC=$work/no-proc "$work/scripts/wf-clean.sh" >/dev/null 2>&1
check "unreadable /proc exits non-zero" test $? -ne 0
WF_CLEAN_PROC=$work/no-proc "$work/scripts/wf-clean.sh" --dry-run >/dev/null 2>&1
check "unreadable /proc removes nothing" test -e "$r/young-dir/f"
mkdir -p "$work/real/sp ace" "$work/proc/44"
echo x >"$work/real/sp ace/lib.so"; touch -d '5 days ago' "$work/real/sp ace/lib.so" "$work/real/sp ace"
ln -s "$work/real" "$work/linked"
printf '7f00-7f01 r-xp 0 08:01 1 %s\n' "$work/real/sp ace/lib.so" >"$work/proc/44/maps"
WF_CLEAN_ROOTS="$work/linked/*" "$work/scripts/wf-clean.sh" >/dev/null
check "a mapped path with a space via a symlinked root is kept" test -e "$work/real/sp ace/lib.so"

# Session prune, against temporary repos.
export WF_CLEAN_ROOTS=$work/none WF_CLEAN_SESSIONS_ROOT=$work/sessions
st=$work/state ss=$work/sessions
mkdir -p "$st" "$ss"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git init -q --bare "$work/origin.git"
git clone -q "$work/origin.git" "$work/src" 2>/dev/null
git -C "$work/src" commit -q --allow-empty -m init && git -C "$work/src" push -q origin HEAD 2>/dev/null
mk() {  # mk <id>: a session with one detached worktree and a .claude-config sibling
  mkdir -p "$ss/$1" "$ss/$1.claude-config"
  git -C "$work/src" worktree add -q --detach "$ss/$1/repo" 2>/dev/null
  echo x >"$ss/$1.claude-config/settings.json"
}
for id in cse_tars cse_dirty cse_ahead cse_held cse_live cse_plain cse_clone cse_old cse_young; do mk "$id"; done
git clone -q "$work/origin.git" "$ss/cse_clone/full" 2>/dev/null
echo x >"$ss/cse_dirty/repo/new.txt"
git -C "$ss/cse_ahead/repo" commit -q --allow-empty -m local
mkdir "$ss/cse_plain/notes"
mkdir -p "$work/proc/45" && ln -s "$ss/cse_held/repo" "$work/proc/45/cwd"
find "$ss" -mindepth 1 ! -path "$ss/cse_young*" -exec touch -h -d '20 days ago' {} +
printf 'session_tars \r\n' >"$st/tars-session"
printf '%s\n' cse_tars cse_dirty cse_ahead cse_held cse_plain cse_clone cse_old cse_young >"$st/archived-sessions"
mkdir -p "$st/lead"
touch "$st/lead/cse_old" "$st/lead/cse_old.last" "$st/lead/cse_live" "$st/lead/cse_live.sent"
gone() { test ! -e "$ss/$1" && test ! -e "$ss/$1.claude-config"; }
kept() { test -e "$ss/$1/repo" && test -e "$ss/$1.claude-config"; }

mv "$st/archived-sessions" "$st/a"
"$work/scripts/wf-clean.sh" >/dev/null 2>&1
check "missing archived list prunes nothing" kept cse_old
mv "$st/a" "$st/archived-sessions"
chmod 000 "$st/archived-sessions"
if ! cat "$st/archived-sessions" >/dev/null 2>&1; then
  "$work/scripts/wf-clean.sh" >/dev/null 2>&1
  check "unreadable archived list prunes nothing" kept cse_old
fi
chmod 600 "$st/archived-sessions"
out=$("$work/scripts/wf-clean.sh" --dry-run)
check "dry-run lists an old clean session and its config" bash -c 'grep -qx "would remove $1/cse_old" <<<"$2" && grep -qx "would remove $1/cse_old.claude-config" <<<"$2"' _ "$ss" "$out"
check "dry-run removes no session" kept cse_old

"$work/scripts/wf-clean.sh" >/dev/null
check "old clean archived session pruned with its config" gone cse_old
check "worktree prune ran in the source repo" bash -c '! git -C "$1" worktree list | grep -q cse_old' _ "$work/src"
check "pinned TARS session kept" kept cse_tars
check "dirty worktree kept" kept cse_dirty
check "unpushed commits kept" kept cse_ahead
check "session a process holds kept" kept cse_held
check "session not listed as archived kept" kept cse_live
check "session with a non-git child kept" kept cse_plain
check "session with a full clone kept" kept cse_clone
check "recently changed session kept" kept cse_young
check "Lead markers of an archived session pruned" bash -c '! compgen -G "$1/lead/cse_old*" >/dev/null' _ "$st"
check "Lead markers of a live session kept" test -e "$st/lead/cse_live" -a -e "$st/lead/cse_live.sent"

echo "wf-clean: $pass passed, $fail failed"
((fail == 0))
