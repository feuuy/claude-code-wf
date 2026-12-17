#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2015,SC2016,SC2319  # sed indents output; pass/fail counters use A && B || C with
# pass=$((pass + 1)), which never fails; hook inputs hold literal $; check helpers read $? of [[ ]] on purpose
# Feeds hook inputs to each hook script and checks allow/block decisions.
# Runs in a throwaway git repo. Usage: tests/hooks.test.sh
set -uo pipefail

hooks="$(cd "$(dirname -- "$0")/../hooks" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

repo="$work/repo"
git init -q -b main "$repo"
printf 'clean base\n' >"$repo/tracked.txt"
git -C "$repo" add tracked.txt
git -C "$repo" -c user.email=t@t -c user.name=t commit -q -m init
git -C "$repo" tag v1.0.0
git -C "$repo" switch -q -c feat/x

pass=0 fail=0

# run <hook> <json> -> sets code and out
run() {
  out=$(printf '%s' "$2" | "$hooks/$1" 2>&1)
  code=$?
}

bash_input() { jq -nc --arg c "$1" --arg d "${2:-$repo}" --arg a "${3:-}" \
  '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d, session_id: "s1"} + (if $a == "" then {} else {agent_type: $a} end)'; }
file_input() { jq -nc --arg t "$1" --arg p "$2" '{tool_name: $t, tool_input: {file_path: $p}, cwd: "/", session_id: "s1"}'; }

expect() { # expect <allow|block> <description> <hook> <json>
  run "$3" "$4"
  if [[ $1 == block && $code == 2 ]] || [[ $1 == allow && $code == 0 ]]; then
    ((pass++))
  else
    ((fail++))
    echo "FAIL: $2 (expected $1, exit $code)"
    [[ -n $out ]] && sed 's/^/    /' <<<"$out"
  fi
}

# git-guard: ordinary pushes and protected destinations.
for args in '-u origin feat/x' '--force-with-lease origin feat/x' '--force-with-lease=feat/x origin feat/x' 'origin "feat/x"' ''; do
  expect allow "feature push: $args" git-guard.sh "$(bash_input "git push $args")"
done
for ref in main master HEAD:main x:refs/heads/main +main '"main"' "'master'" :main refs/heads/master; do
  expect block "protected destination: $ref" git-guard.sh "$(bash_input "git push origin $ref")"
done
for args in '--force origin feat/x' '-f origin feat/x' 'origin +feat/x' '--force --force-with-lease=feat/x origin feat/x' '--force-with-lease --force origin feat/x' '--force-with-lease -f origin feat/x' '--force-with-lease -uf origin feat/x' '--force-with-lease origin +feat/x' '--force-if-includes -f origin feat/x' '--no-verify origin feat/x' '--mirror' '--all' '--tags' '--follow-tags origin feat/x' 'origin refs/tags/v1' 'origin feat/x:refs/tags/v1' 'origin v1.0.0' '--delete origin main' '--force-with-lease origin main'; do
  expect block "unsafe push: $args" git-guard.sh "$(bash_input "git push $args")"
done
expect block "repo option still checks destination" git-guard.sh "$(bash_input 'git push --repo=origin main')"
expect block "separate repo option checks destination" git-guard.sh "$(bash_input 'git push --repo origin main')"
expect block "trailing repo option preserves refspecs" git-guard.sh "$(bash_input 'git push origin main --repo=origin')"
expect allow "push option value is not a refspec" git-guard.sh "$(bash_input 'git push -o main origin feat/x')"
expect block "a cancelled lease does not protect force" git-guard.sh "$(bash_input 'git push --force-with-lease --no-force-with-lease -f origin feat/x')"
for branch in main master; do
  [[ $branch != master ]] || git -C "$repo" branch master
  git -C "$repo" switch -q "$branch"
  expect block "bare push on $branch" git-guard.sh "$(bash_input 'git push')"
  expect block "remote-only push on $branch" git-guard.sh "$(bash_input 'git push origin')"
  expect block "commit on $branch" git-guard.sh "$(bash_input 'git commit -m x')"
  expect allow "explicit feature push from $branch" git-guard.sh "$(bash_input 'git push origin feat/x')"
done
git -C "$repo" switch -q feat/x

# All supported separators and leading assignments reach the command.
for sep in '&&' '||' ';' '|' $'\n'; do
  expect block "push after $sep" git-guard.sh "$(bash_input "true $sep git push origin main")"
  expect block "commit skips hooks after $sep" git-guard.sh "$(bash_input "true $sep git commit -n -m x")"
done
expect block "assignment before git" git-guard.sh "$(bash_input 'FOO=1 BAR="two words" git push origin main')"
expect allow "ordinary status with assignment" git-guard.sh "$(bash_input 'FOO=1 git status')"
expect block "git after a quoted separator" git-guard.sh "$(bash_input 'printf "%s" "x; y || z"; git push origin main')"
expect block "git after a comment" git-guard.sh "$(bash_input $'# git push --no-verify\n git push origin main')"
expect block "continued git command" git-guard.sh "$(bash_input $'git commit \\\n --no-verify -m x')"

# Earlier mutations must finish before state-dependent checks can be trusted.
expect block "switch before commit" git-guard.sh "$(bash_input 'git switch main && git commit -m x')"
[[ $out == *"separate tool calls"* ]] || { ((fail++)); echo "FAIL: compound mutation should explain separate calls"; }
expect block "switch before implicit push" git-guard.sh "$(bash_input 'git switch main && git push origin')"
expect block "branch rename before commit" git-guard.sh "$(bash_input 'git branch -M main && git commit -m x')"
expect block "branch rename before push" git-guard.sh "$(bash_input 'git branch --move main && git push origin HEAD')"
expect block "staged restore before commit" git-guard.sh "$(bash_input 'git restore --staged --source=HEAD~1 a.txt && git commit -m x')"
expect block "stash branch before commit" git-guard.sh "$(bash_input 'git stash branch main && git commit -m x')"
expect block "stash with options before commit" git-guard.sh "$(bash_input 'git stash -u && git commit -m x')"
expect block "three-way apply before commit" git-guard.sh "$(bash_input 'git apply -3 p.diff && git commit -m x')"
expect allow "stash list before commit" git-guard.sh "$(bash_input 'git stash list && git commit -m x')"
expect allow "branch listing before commit" git-guard.sh "$(bash_input 'git branch -a && git commit -m x')"
expect block "combined short rename before commit" git-guard.sh "$(bash_input 'git branch -fM main && git commit -m x')"
expect block "index update before commit" git-guard.sh "$(bash_input 'git update-index --add f && git commit -m x')"
expect block "ref update before push" git-guard.sh "$(bash_input 'git update-ref refs/heads/x HEAD && git push')"
expect block "tag fetch before push" git-guard.sh "$(bash_input 'git fetch origin --tags && git push origin v99')"
for command in 'git branch new-branch' 'git remote -v add upstream url' 'git config user.name example' 'git config --edit'; do
  expect block "non-listing git before commit: $command" git-guard.sh "$(bash_input "$command && git commit -m x")"
done
for command in 'git status' 'git diff --cached' 'git remote -v' 'git config --get user.name' 'git config user.name' 'pnpm test'; do
  expect allow "inspection before commit: $command" git-guard.sh "$(bash_input "$command && git commit -m x")"
done
expect allow "branch listing before push" git-guard.sh "$(bash_input 'git branch --show-current && git push origin HEAD')"
expect allow "commit before push" git-guard.sh "$(bash_input 'git commit -m x && git push')"
expect allow "staging alone" git-guard.sh "$(bash_input 'git add x')"
expect allow "branch switch alone" git-guard.sh "$(bash_input 'git switch main')"
expect allow "stash inspection before push" git-guard.sh "$(bash_input 'git stash list && git push origin')"
expect block "worktree patch before push" git-guard.sh "$(bash_input 'git apply patch.diff && git push origin')"

# Real worktrees: branch selection follows cwd, literal cd and git -C.
main_tree="$work/main tree"
feature_tree="$work/feature tree"
git -C "$repo" worktree add -q "$main_tree" main
git -C "$repo" worktree add -q -b feat/other "$feature_tree"
expect allow "literal cd into feature worktree" git-guard.sh "$(bash_input "cd '$feature_tree' && git commit -m x" "$main_tree")"
expect block "literal cd into main worktree" git-guard.sh "$(bash_input "cd '$main_tree' && git commit -m x")"
expect block "cd -- into main worktree" git-guard.sh "$(bash_input "cd -- '$main_tree' && git commit -m x")"
expect allow "cd -- into feature worktree status" git-guard.sh "$(bash_input "cd -- '$feature_tree' && git status" "$main_tree")"
expect allow "cd -- into feature worktree commit" git-guard.sh "$(bash_input "cd -- '$feature_tree' && git commit -m x" "$main_tree")"
expect block "push after cd uses main branch" git-guard.sh "$(bash_input "cd '$main_tree'; git push origin")"
expect block "failed cd blocks following push" git-guard.sh "$(bash_input "cd '$work/missing'; git push origin main")"
expect allow "relative cd into feature worktree" git-guard.sh "$(bash_input "cd '../feature tree'; git commit -m x" "$main_tree")"
expect block "relative -C uses cd directory" git-guard.sh "$(bash_input "cd '$work' && git -C 'main tree' commit -m x")"
expect allow "quoted -C into feature worktree" git-guard.sh "$(bash_input "git -C '$feature_tree' commit -m x" "$main_tree")"
expect block "attached -C into main worktree" git-guard.sh "$(bash_input "git -C'$main_tree' push")"
expect block "-C explicit protected push" git-guard.sh "$(bash_input "git -C '$feature_tree' push origin main")"
expect allow "-C does not change following command cwd" git-guard.sh "$(bash_input "git -C '$main_tree' status; git commit -m x")"
for change in 'cd -P .' 'cd "$TARGET"' 'cd ../*' 'pushd .' 'popd' 'cd'; do
  expect block "unresolved directory before commit: $change" git-guard.sh "$(bash_input "$change && git commit -m x")"
  [[ $out == *"directory change"* && $out == *"separate tool calls"* ]] || { ((fail++)); echo "FAIL: unresolved directory should explain separate calls: $change"; }
  expect allow "unresolved directory without guarded git: $change" git-guard.sh "$(bash_input "$change && git status")"
done
expect block "unresolved directory before push" git-guard.sh "$(bash_input 'cd "$TARGET"; git push origin')"
expect block "unresolved -C before commit" git-guard.sh "$(bash_input 'git -C "$TARGET" commit -m x')"

# Prose is data. Only actual command words and Git operands are checked.
for command in 'git log --oneline -5' 'git diff main...HEAD' 'git status' 'pnpm typecheck' 'printf "%s" "git push origin main; git commit --no-verify"' "echo 'gh auth switch; core.sshCommand; GH_TOKEN=example'"; do
  expect allow "harmless command: $command" git-guard.sh "$(bash_input "$command")"
done
for message in 'main push --no-verify' 'if then fi' 'git push origin main; git commit -n' '--include --only --interactive' 'then && git push --tags'; do
  expect allow "message remains data: $message" git-guard.sh "$(bash_input "git commit -m '$message'")"
done
expect allow "attached short message remains data" git-guard.sh "$(bash_input 'git commit -m"--no-verify"')"
expect allow "equals message remains data" git-guard.sh "$(bash_input 'git commit --message="main; --no-verify"')"
expect allow "multiline quoted prose" git-guard.sh "$(bash_input $'printf "%s" "notes:\ngit push origin main\ngit commit --no-verify"')"
expect allow "multiline commit message" git-guard.sh "$(bash_input $'git commit -m "notes:\ngit push origin main\ngit commit --no-verify"')"
for opener in "cat <<'EOF'" 'cat <<EOF' 'wc -c <<"EOF"' "tee notes.md <<-'EOF'"; do
  expect allow "heredoc body is data: $opener" git-guard.sh "$(bash_input "$opener"$'\ngit push origin main\ngit commit --no-verify\nEOF')"
done
expect allow "tab-stripped heredoc" git-guard.sh "$(bash_input $'cat <<-EOF\n\tgit push origin main\n\tEOF')"
expect block "command after heredoc" git-guard.sh "$(bash_input $'cat <<EOF\ngit commit --no-verify\nEOF\ngit push origin main')"
expect block "command on heredoc opener" git-guard.sh "$(bash_input $'cat <<EOF; git push origin main\nprose\nEOF')"
expect allow "quoted heredoc marker is prose" git-guard.sh "$(bash_input $'echo "<<EOF"\ngit status')"
expect block "quoted marker does not hide next command" git-guard.sh "$(bash_input $'echo "<<EOF"\ngit push origin main')"
expect allow "herestring is data" git-guard.sh "$(bash_input 'cat <<<"git push origin main"')"
expect block "command after herestring" git-guard.sh "$(bash_input $'cat <<<word\ngit push origin main')"
printf -v long_arg '%020000d' 0
expect allow "large quoted prose" git-guard.sh "$(bash_input "printf '%s' '$long_arg'")"
expect block "push after large quoted prose" git-guard.sh "$(bash_input "printf '%s' '$long_arg'; git push origin main")"

# Commits select the index; other selection modes require explicit staging.
for args in '--no-verify -m x' '-n -m x' '-an -m x' '"--no-verify" -m x'; do
  expect block "commit skips hooks: $args" git-guard.sh "$(bash_input "git commit $args")"
done
for args in 'tracked.txt -m x' '-m x -- tracked.txt' '--include tracked.txt' '--only tracked.txt' '--pathspec-from-file paths.txt' '--pathspec-from-file=paths.txt' '-p' '--patch' '--interactive' '-i tracked.txt' '-o tracked.txt'; do
  expect block "selection must be staged: $args" git-guard.sh "$(bash_input "git commit $args")"
  [[ $out == *"stage the files, then commit"* ]] || { ((fail++)); echo "FAIL: selection should explain staging: $args"; }
done
for args in '-m x' '--amend --no-edit' '--author "Test User <t@t>" -m x' '--trailer "Reviewed-by: main" -m x' '-am x' '--all -m x'; do
  expect allow "clean commit: $args" git-guard.sh "$(bash_input "git commit $args")"
done
expect allow "ordinary git config option" git-guard.sh "$(bash_input 'git -c user.name=x commit -m y')"
expect allow "redirected clean commit" git-guard.sh "$(bash_input 'git commit -m x > commit.log 2>&1')"

# Real gitleaks scanning: index, tracked worktree, alternate repo and removal.
if command -v gitleaks >/dev/null; then
  printf '%s\n' 'github_token = "ghp_''Zq8Lm2Rt7Vx4Nc9Kp3Wb6Hd1Fj5Gs0Ty8Ue2"' >"$repo/secret.txt"
  expect block "stage secret before commit" git-guard.sh "$(bash_input 'git add secret.txt && git commit -m x')"
  git -C "$repo" add secret.txt
  expect block "staged secret" git-guard.sh "$(bash_input 'git commit -m x')"
  [[ $out == *gitleaks* ]] || { ((fail++)); echo "FAIL: staged secret must reach gitleaks"; }
  expect block "staged secret with all" git-guard.sh "$(bash_input 'git commit -am x')"
  expect block "staged secret after cd" git-guard.sh "$(bash_input "cd '$repo' && git commit -m x" "$feature_tree")"
  expect block "staged secret with -C" git-guard.sh "$(bash_input "git -C '$repo' commit -m x" "$feature_tree")"
  git -C "$repo" rm -q --cached secret.txt
  cp "$repo/secret.txt" "$repo/tracked.txt"
  expect allow "unstaged secret outside plain commit" git-guard.sh "$(bash_input 'git commit -m x')"
  expect block "tracked secret with -a" git-guard.sh "$(bash_input 'git commit -a -m x')"
  expect block "tracked secret with --all" git-guard.sh "$(bash_input 'git commit --all -m x')"
  expect block "tracked secret with combined -am" git-guard.sh "$(bash_input 'git commit -am x')"
  git -C "$repo" restore tracked.txt
  expect allow "untracked secret outside all commit" git-guard.sh "$(bash_input 'git commit -am x')"

  # A separate synthetic history proves deleting a secret is permitted.
  removal="$work/removal"
  git init -q -b feat/removal "$removal"
  cp "$repo/secret.txt" "$removal/old.txt"
  git -C "$removal" add old.txt
  git -C "$removal" -c user.email=t@t -c user.name=t commit -q -m fixture
  printf 'clean\n' >"$removal/old.txt"
  git -C "$removal" add old.txt
  expect allow "remove a committed secret" git-guard.sh "$(bash_input 'git commit -m cleanup' "$removal")"
else
  ((fail++)); echo "FAIL: gitleaks is required for the secret-scanning regressions"
fi

# Scanner absence and failure must block rather than silently permit a commit.
scan_bin="$work/scan-bin"
mkdir "$scan_bin"
for utility in bash cat dirname jq git awk grep sed mktemp rm; do
  ln -s "$(command -v "$utility")" "$scan_bin/$utility"
done
scan_input=$(bash_input 'git commit -m x')
PATH="$scan_bin" expect block "missing gitleaks" git-guard.sh "$scan_input"
cat >"$scan_bin/gitleaks" <<'EOF'
#!/usr/bin/env bash
[[ $* != *--help* ]] || exit 0
exit 2
EOF
chmod +x "$scan_bin/gitleaks"
PATH="$scan_bin" expect block "gitleaks operational failure" git-guard.sh "$scan_input"

# Token inspection must not depend on mktemp or writable scratch storage.
rm "$scan_bin/mktemp"
printf '#!/usr/bin/env bash\necho "mktemp: synthetic token storage unavailable" >&2\nexit 1\n' >"$scan_bin/mktemp"
chmod +x "$scan_bin/mktemp"
for command in '' 'printf "%s" hello' 'git status'; do
  TMPDIR="$work/missing" PATH="$scan_bin" expect allow "inspection without temporary storage: $command" git-guard.sh "$(bash_input "$command")"
done
TMPDIR="$work/missing" PATH="$scan_bin" expect block "protected push without temporary storage" git-guard.sh "$(bash_input 'git push origin main')"
[[ $out == *"pushing to main/master is not allowed"* ]] || { ((fail++)); echo "FAIL: unavailable storage must not replace the policy denial"; }

rm "$scan_bin/mktemp"
ln -s "$(command -v mktemp)" "$scan_bin/mktemp"
rm "$scan_bin/awk"
printf '#!/usr/bin/env bash\nexit 1\n' >"$scan_bin/awk"
chmod +x "$scan_bin/awk"
PATH="$scan_bin" expect block "tokenizer failure blocks commands" git-guard.sh "$(bash_input 'git status')"
cat >"$scan_bin/awk" <<'EOF'
#!/usr/bin/env bash
printf 'wgit\0wstatus\0\0'
exit 1
EOF
PATH="$scan_bin" expect block "tokenizer failure after a complete segment blocks commands" git-guard.sh "$(bash_input 'git status')"

# Preserve account, config, review, release and attribution protections.
for command in 'GH_CONFIG_DIR=other gh pr list' 'GIT_SSH_COMMAND=ssh git status' 'GH_TOKEN=example gh api user' 'GITHUB_TOKEN=example gh api user' 'unset GH_CONFIG_DIR' 'export GIT_SSH_COMMAND=ssh' 'env -u GH_CONFIG_DIR gh pr list' 'git -c core.sshCommand=ssh status' 'git -ccore.sshCommand=ssh status' 'git config --local core.sshCommand ssh' 'git config --unset core.sshCommand'; do
  expect block "account change: $command" git-guard.sh "$(bash_input "$command")"
done
for args in '--get core.sshCommand' '--get-all core.sshCommand' '--list' '-l' '--show-origin --get core.sshCommand' '--show-origin core.sshCommand' 'core.sshCommand'; do
  expect allow "read SSH config: $args" git-guard.sh "$(bash_input "git config $args")"
done
for action in login logout switch token refresh setup-git; do
  expect block "gh auth $action" git-guard.sh "$(bash_input "gh auth $action")"
done
expect block "bare gh auth" git-guard.sh "$(bash_input 'gh auth')"
expect allow "gh auth status" git-guard.sh "$(bash_input 'gh auth status')"
expect block "gh pr merge admin" git-guard.sh "$(bash_input 'gh pr merge 3 --squash --admin')"
expect allow "gh pr merge auto" git-guard.sh "$(bash_input 'gh pr merge --auto --squash')"
# Releases: only the pinned TARS session; the hook reads its own env and the pin file under
# $HOME/.local/state. HOME points at the work dir until the message-file tests end.
real_home=$HOME
export HOME="$work"
mkdir -p "$HOME/.local/state/wf"
pin="$HOME/.local/state/wf/tars-session"
rm -f "$pin"
unset CLAUDE_CODE_REMOTE_SESSION_ID
for action in create upload edit; do
  expect block "gh release $action without the variable" git-guard.sh "$(bash_input "gh release $action v1")"
  expect block "gh release $action with inline assignment" git-guard.sh "$(bash_input "CLAUDE_CODE_REMOTE_SESSION_ID=tars-1 gh release $action v1")"
done
export CLAUDE_CODE_REMOTE_SESSION_ID=tars-1
for action in create upload edit; do
  expect block "gh release $action with a missing pin" git-guard.sh "$(bash_input "gh release $action v1")"
done
printf '\n' >"$pin"
expect block "gh release create with an empty pin" git-guard.sh "$(bash_input 'gh release create v1')"
printf 'lead-2\n' >"$pin"
expect block "gh release create in a session that is not pinned" git-guard.sh "$(bash_input 'gh release create v1')"
printf ' tars-1 \n' >"$pin"
for action in create upload edit; do
  expect allow "gh release $action in the pinned session" git-guard.sh "$(bash_input "gh release $action v1")"
done
unset CLAUDE_CODE_REMOTE_SESSION_ID
expect block "gh release create with the pin but no variable" git-guard.sh "$(bash_input 'gh release create v1')"
export CLAUDE_CODE_REMOTE_SESSION_ID=tars-1
expect block "gh api release write in the pinned session" git-guard.sh "$(bash_input 'gh api repos/o/r/releases -f tag_name=v1')"
expect block "tag push in the pinned session" git-guard.sh "$(bash_input 'git push origin refs/tags/v1')"
expect block "tag create in the pinned session" git-guard.sh "$(bash_input 'git tag v1')"
expect allow "gh release view" git-guard.sh "$(bash_input 'gh release view v1')"
expect block "commit co-author trailer" git-guard.sh "$(bash_input $'git commit -m "feat: x\n\nCo-Authored-By: Claude <noreply@anthropic.com>"')"
expect block "commit heredoc co-author trailer" git-guard.sh "$(bash_input $'git commit -F - <<\'EOF\'\nfeat: x\n\nCo-authored-by: Claude\nEOF')"
expect block "pr generated-with line" git-guard.sh "$(bash_input 'gh pr create --body "Generated with [Claude Code]"')"
for line in 'Co-authored-by: opencode <noreply@opencode.ai>' 'Co-Authored-By: DeepSeek V4.1' 'Co-authored-by: GPT-5 <x@y>' 'Co-authored-by: Codex <noreply@openai.com>' 'Generated with OpenCode' 'Generated by Gemini' 'Generated with [Cursor](https://cursor.com)' 'Co-authored-by: GPT <a@b>' '🤖 Generated by GPT' 'Generated with Devin'; do
  expect block "attribution: $line" git-guard.sh "$(bash_input "git commit -m \"feat: x

$line\"")"
done
expect allow "human co-author" git-guard.sh "$(bash_input $'git commit -m "feat: x\n\nCo-authored-by: Ana <ana@example.com>"')"
expect block "ansi-c generated-with line" git-guard.sh "$(bash_input "git commit -m \$'x\\n\\nGenerated with Claude'")"
expect allow "generated-by prose" git-guard.sh "$(bash_input 'git commit -m "fix: selection generated by cursor drag"')"
expect allow "generated file mention" git-guard.sh "$(bash_input 'git commit -m "chore: regenerate the generated with care lockfile"')"
expect block "commit session trailer" git-guard.sh "$(bash_input $'git commit -m "feat: x\n\nClaude-Session: https://claude.ai/code/session_01abc"')"
expect block "pr body session link" git-guard.sh "$(bash_input 'gh pr create --title x --body "Summary

https://claude.ai/code/session_01abc"')"
expect block "pr merge body session link" git-guard.sh "$(bash_input 'gh pr merge 1 --squash --body "x https://claude.ai/code/session_01abc"')"
expect allow "session trailer prose" git-guard.sh "$(bash_input 'gh pr create --title x --body "Blocks the Claude-Session: trailer"')"
# Message files are read too: git commit -F|--file and gh pr|issue|release --body-file|-F|--notes-file.
printf 'feat: x\n\nClaude-Session: https://claude.ai/code/session_01abc\n' >"$repo/bad-msg.txt"
printf 'see https://claude.ai/code/session_01abc\n' >"$repo/bad-body.md"
printf 'feat: x\n\nPlain message\n' >"$repo/ok-msg.txt"
for form in '-F bad-msg.txt' '--file bad-msg.txt' '--file=bad-msg.txt' "-F $repo/bad-msg.txt"; do
  expect block "commit message file: $form" git-guard.sh "$(bash_input "git commit $form")"
done
expect allow "clean commit message file" git-guard.sh "$(bash_input 'git commit -F ok-msg.txt')"
expect allow "commit message from stdin is skipped" git-guard.sh "$(bash_input 'git commit -F -')"
expect allow "missing commit message file is skipped" git-guard.sh "$(bash_input 'git commit -F nope.txt')"
expect block "commit message file relative to git -C" git-guard.sh "$(bash_input "git -C $repo commit -F bad-msg.txt" /)"
for cmd in 'gh pr create --title x --body-file bad-body.md' 'gh pr create --title x --body-file=bad-body.md' 'gh issue create --title x -F bad-body.md' 'gh pr comment 1 --body-file bad-body.md' 'gh release create v1 --notes-file bad-body.md' 'gh release create v1 -F bad-body.md' 'git commit -sF bad-msg.txt' 'git commit -sFbad-msg.txt' 'gh pr create -dF bad-body.md'; do
  # The gh release cases reach the file check because the pinned TARS env from above is still set.
  expect block "message file: $cmd" git-guard.sh "$(bash_input "$cmd")"
done
mkdir -p "$HOME/wf-test-scratch" && cp "$repo/bad-body.md" "$HOME/wf-test-scratch/"
expect block "message file under ~/" git-guard.sh "$(bash_input 'gh pr create --title x --body-file ~/wf-test-scratch/bad-body.md')"
export HOME="$real_home"
expect allow "gh pr clean body file" git-guard.sh "$(bash_input 'gh pr create --title x --body-file ok-msg.txt')"
expect allow "gh pr body from stdin is skipped" git-guard.sh "$(bash_input 'gh pr create --title x --body-file -')"
expect allow "unrelated claude.ai link" git-guard.sh "$(bash_input 'gh pr create --title x --body "See https://claude.ai/settings"')"
for args in 'v1' 'v1 HEAD' '-a v1 -m x' '-s v1' '-f v1' '-am x v1' '--annotate v1' '-m x v1'; do
  expect block "tag create: $args" git-guard.sh "$(bash_input "git tag $args")"
done
for args in '' '-l' '--list "v*"' '-n' '-n5' '--contains HEAD' '--points-at HEAD' '--merged main' '-v v1' '-d v1' '--sort=-v:refname'; do
  expect allow "tag read: $args" git-guard.sh "$(bash_input "git tag $args")"
done
for args in 'repos/o/r/releases -f tag_name=v1' 'repos/o/r/releases -X POST' '-X POST repos/o/r/git/refs -f ref=refs/tags/v1 -f sha=abc' '--method PATCH /repos/o/r/releases/1' 'repos/o/r/releases/1 -XDELETE' 'repos/o/r/git/refs/tags/v1 --method=DELETE' 'repos/o/r/releases --input body.json' 'repos/o/r/releases -F draft=true'; do
  expect block "gh api write: $args" git-guard.sh "$(bash_input "gh api $args")"
done
for args in 'repos/o/r/releases' 'repos/o/r/releases/latest --jq .tag_name' 'repos/o/r/git/refs/tags' '-X GET repos/o/r/releases -f per_page=5' 'repos/o/r/issues -f title=x' 'repos/o/r/pulls/3 -X PATCH -f state=closed' 'user'; do
  expect allow "gh api allowed: $args" git-guard.sh "$(bash_input "gh api $args")"
done
expect allow "mentioning an API" git-guard.sh "$(bash_input 'git commit -m "call the claude api"')"

# secrets-guard
expect block "Read .env" secrets-guard.sh "$(file_input Read /app/.env)"
expect block "Read .env.local" secrets-guard.sh "$(file_input Read /app/.env.local)"
expect block "Write .env.production" secrets-guard.sh "$(file_input Write /app/.env.production)"
expect allow "Read .env.example" secrets-guard.sh "$(file_input Read /app/.env.example)"
expect allow "Read .envrc" secrets-guard.sh "$(file_input Read /app/.envrc)"
expect allow "Read normal file" secrets-guard.sh "$(file_input Read /app/src/env.ts)"
expect block "Grep .env" secrets-guard.sh '{"tool_name":"Grep","tool_input":{"pattern":"KEY","path":"/app/.env"}}'
expect block "Grep glob .env*" secrets-guard.sh '{"tool_name":"Grep","tool_input":{"pattern":"KEY","glob":"**/.env*"}}'
# Bash blocks words naming a secrets file and globs that match one in the cwd;
# quoted cat/tee heredoc bodies are skipped.
sec="$work/sec"
mkdir -p "$sec" "$work/nosec"
touch "$sec/.env" "$sec/.env.local" "$sec/.env.example"
sb() { bash_input "$1" "${2:-$sec}"; }
expect block "cat .env" secrets-guard.sh "$(sb 'cat .env')"
expect block "source .env.local" secrets-guard.sh "$(sb 'source ./.env.local && pnpm dev')"
expect block "grep in absolute .env" secrets-guard.sh "$(sb "grep KEY $sec/.env" /)"
expect block "cat .env*" secrets-guard.sh "$(sb 'cat .env*')"
expect block "cat .env.l?cal" secrets-guard.sh "$(sb 'cat .env.l?cal')"
expect block "cat .env.[l]ocal" secrets-guard.sh "$(sb 'cat .env.[l]ocal')"
expect block "cat .*" secrets-guard.sh "$(sb 'cat .*')"
expect block "cat quoted .env" secrets-guard.sh "$(sb 'cat ".env"')"
expect allow "seed output regex" secrets-guard.sh "$(sb 'npx -y yarn@1 seed 2>&1 | grep -oE "Seed complete.*|Error: .*" | head -3')"
expect allow "rsync quoted exclude glob" secrets-guard.sh "$(sb "rsync -a --exclude='.env*' src/ dst/")"
expect allow "tar exclude equals" secrets-guard.sh "$(sb 'tar --exclude=.env -czf a.tgz .')"
expect block "tar unquoted exclude glob" secrets-guard.sh "$(sb 'tar --exclude=.env* -czf a.tgz .')"
expect block "rsync unquoted exclude glob" secrets-guard.sh "$(sb 'rsync -a --exclude .* src/ dst/')"
expect block "rsync unquoted equals exclude glob" secrets-guard.sh "$(sb 'rsync -a --exclude=.* src/ dst/')"
expect allow "rsync single-quoted exclude glob" secrets-guard.sh "$(sb "rsync -a --exclude '.*' src/ dst/")"
expect allow "rsync double-quoted equals exclude glob" secrets-guard.sh "$(sb 'rsync -a --exclude=".*" src/ dst/')"
expect allow "unquoted exclude glob without matches" secrets-guard.sh "$(sb 'rsync -a --exclude .* src/ dst/' "$work/nosec")"
expect allow "regex with escaped quote" secrets-guard.sh "$(sb 'pnpm dev 2>&1 | grep -oE "Error: \".*"')"
expect allow "rsync exclude argument" secrets-guard.sh "$(sb 'rsync --exclude .env src/ dst/')"
expect allow "exclude-dir equals" secrets-guard.sh "$(sb 'grep -r --exclude-dir=.env KEY src/')"
expect allow "exclude-dir argument" secrets-guard.sh "$(sb 'grep -r --exclude-dir .env KEY src/')"
expect block "rsync secret source after exclude" secrets-guard.sh "$(sb 'rsync --exclude .git .env dst/')"
expect block "glob after quoted exclude" secrets-guard.sh "$(sb "rsync -a --exclude='.git' .* dst/")"
expect block "exclude-from reads secrets" secrets-guard.sh "$(sb 'rsync --exclude-from=.env src/ dst/')"
expect allow "cat .env.example" secrets-guard.sh "$(sb 'cat .env.example')"
expect allow "ls .env.exam*" secrets-guard.sh "$(sb 'ls .env.exam*')"
expect allow "cat * skips dotfiles" secrets-guard.sh "$(sb 'cat *')"
expect allow "process.env in code" secrets-guard.sh "$(sb 'grep -r process.env.API_KEY src')"
expect allow "echo .env* to .gitignore" secrets-guard.sh "$(sb 'echo ".env*" >> .gitignore' "$work/nosec")"
expect allow "glob matching no secrets file" secrets-guard.sh "$(sb 'cat .env*' "$work/nosec")"
expect allow "glob in cwd that does not exist" secrets-guard.sh "$(sb 'cat .env*' "$work/missing")"
expect block "cat .env, no such file (name match)" secrets-guard.sh "$(sb 'cat .env' "$work/nosec")"
expect block "cd then cat .env" secrets-guard.sh "$(sb 'cd apps/web && cat .env' "$work/nosec")"
expect block "cat ~/proj/.env" secrets-guard.sh "$(sb 'cat ~/proj/.env' "$work/nosec")"
expect block "find -name .env" secrets-guard.sh "$(sb 'find . -name .env -exec cat {} +' "$work/nosec")"
expect block "git show rev:.env" secrets-guard.sh "$(sb 'git show HEAD~3:.env' "$work/nosec")"
expect block "redirect into .env" secrets-guard.sh "$(sb 'echo X=1 > .env' "$work/nosec")"
expect allow "heredoc body mentions .env" secrets-guard.sh "$(sb $'cat > notes.md <<\'EOF\'\nNever read .env or .env.local\nEOF' "$work/nosec")"
expect allow "tab-stripped heredoc body" secrets-guard.sh "$(sb $'cat <<-\'EOF\' > a\n\tsee .env\n\tEOF' "$work/nosec")"
expect block "command after heredoc reads .env" secrets-guard.sh "$(sb $'cat > a <<EOF\nx\nEOF\ncat .env' "$work/nosec")"
expect block "heredoc opener line reads .env" secrets-guard.sh "$(sb $'cat .env <<EOF\nx\nEOF' "$work/nosec")"
expect block "python heredoc reads .env" secrets-guard.sh "$(sb $'python3 - <<\'EOF\'\nprint(open(".env").read())\nEOF' "$work/nosec")"
expect block "bash heredoc reads .env" secrets-guard.sh "$(sb $'bash <<\'EOF\'\ncat .env\nEOF' "$work/nosec")"
expect block "unquoted heredoc expands cat .env" secrets-guard.sh "$(sb $'cat > x <<EOF\n$(cat .env)\nEOF' "$work/nosec")"
expect block "herestring is not a heredoc" secrets-guard.sh "$(sb $'cat <<< word\ncat .env' "$work/nosec")"
expect block "<<EOF inside quotes after echo" secrets-guard.sh "$(sb $'echo "<<\'EOF\'"\ncat .env' "$work/nosec")"
expect block "truncated delimiter" secrets-guard.sh "$(sb $'cat <<\'END-OF\'\nx\nEND-OF\ncat .env' "$work/nosec")"
expect allow "tee heredoc body" secrets-guard.sh "$(sb $'tee a.md <<\'EOF\'\nsee .env\nEOF' "$work/nosec")"
expect allow "gh body from cat heredoc" secrets-guard.sh "$(sb $'gh pr create --body "$(cat <<\'EOF\'\nnever read .env\nEOF\n)"' "$work/nosec")"

# Edit and Write format the touched file with the repo's Prettier.
proj="$work/format-proj"
mkdir -p "$proj/src" "$proj/node_modules/.bin"
echo '{}' >"$proj/package.json"
touch "$proj/src/one.ts"
cat >"$proj/node_modules/.bin/prettier" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${@: -1}" >>"$PWD/formatted"
EOF
chmod +x "$proj/node_modules/.bin/prettier"
expect allow "edit formats the file" format.sh "$(file_input Edit "$proj/src/one.ts")"
if [[ $(cat "$proj/formatted" 2>/dev/null) == "$proj/src/one.ts" ]]; then
  ((pass++))
else
  ((fail++)); echo "FAIL: edit must format the touched file"
fi
# jenkins-guard: Jenkins MCP write tools are blocked; reads are not matched.
expect block "jenkins-guard blocks an unreadable tool name" jenkins-guard.sh '{}'
jq -e '[.hooks.PreToolUse[] | .hooks[] | select(.command | test("jenkins-guard")) | .onFailure == "block"] | length == 2 and all' "$hooks/hooks.json" >/dev/null &&
  pass=$((pass + 1)) || { ((fail++)); echo "FAIL: jenkins-guard entries block on failure"; }
jenkins_matcher=$(jq -r '.hooks.PreToolUse[] | select(.matcher | test("jenkins")) | .matcher' "$hooks/hooks.json")
for tool in replayBuild triggerBuild rebuildBuild createPipeline updateBuild getBuildLog getBuild cancelBuild; do
  want=allow
  [[ $tool == @(replayBuild|triggerBuild|rebuildBuild|createPipeline|updateBuild) ]] && want=block
  got=allow
  if [[ mcp__plugin_wf_jenkins__$tool =~ ^($jenkins_matcher)$ ]]; then
    run jenkins-guard.sh "$(jq -nc --arg t "mcp__plugin_wf_jenkins__$tool" '{tool_name: $t, tool_input: {jobFullName: "MyApp/PR-1"}}')"
    [[ $code == 2 ]] && got=block
  fi
  [[ $got == "$want" ]] && pass=$((pass + 1)) || { ((fail++)); echo "FAIL: Jenkins $tool should $want"; }
done
jq -e '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[].command | select(test("jenkins-guard"))' "$hooks/hooks.json" >/dev/null &&
  pass=$((pass + 1)) || { ((fail++)); echo "FAIL: hooks.json runs jenkins-guard on Bash"; }
for c in 'curl -X POST "$J/job/MyApp/job/main/buildWithParameters" --data DEPLOY_PRODUCTION=true' \
  "curl --data-urlencode 'DEPLOY_PRODUCTION=TRUE' x" 'echo {"DEPLOY_PRODUCTION": true}' 'DEPLOY_PRODUCTION=1 ./deploy.sh' 'export DEPLOY_PRODUCTION=yes' \
  'curl -d json={"parameter":[{"name":"DEPLOY_PRODUCTION","value":true}]} x'; do
  expect block "deploy flag: $c" jenkins-guard.sh "$(bash_input "$c")"
done
for c in 'wf-jenkins rebuild MyApp/PR-42' 'grep -n DEPLOY_PRODUCTION Jenkinsfile' "sed -i 's/MYAPP_DEPLOY_PRODUCTION=true/X/' f" 'echo DEPLOY_PRODUCTION=false' 'DEPLOY_PRODUCTION=trueish' \
  $'cat >Jenkinsfile <<\'EOF\'\nwithEnv([\'DEPLOY_PRODUCTION=true\'])\nEOF'; do
  expect allow "not a deploy: ${c%%$'\n'*}" jenkins-guard.sh "$(bash_input "$c")"
done

# tars-compact: silent unless pinned; inside, skill reload, then pin, in that order.
compact() { env "$@" HOME="$work" "$hooks/tars-compact.sh" 2>&1; }
silent() { # silent <description> <env args...>
  out=$(compact "${@:2}")
  [[ $? == 0 && -z $out ]] && pass=$((pass + 1)) || { ((fail++)); echo "FAIL: tars-compact must be silent: $1"; }
}
printf 'tars-1\n' >"$pin"
silent "variable unset" -u CLAUDE_CODE_REMOTE_SESSION_ID
silent "variable empty" CLAUDE_CODE_REMOTE_SESSION_ID=
silent "session not pinned" CLAUDE_CODE_REMOTE_SESSION_ID=lead-2
: >"$pin"
silent "empty pin" CLAUDE_CODE_REMOTE_SESSION_ID=tars-1
rm -f "$pin"
silent "missing pin" CLAUDE_CODE_REMOTE_SESSION_ID=tars-1
printf 'tars-1\n' >"$pin"
out=$(compact CLAUDE_CODE_REMOTE_SESSION_ID=tars-1)
if [[ $? == 0 && $(grep -n 'wf:tars\|rewrite the pin' <<<"$out" | cut -d: -f1 | paste -sd,) == 1,2 ]]; then
  ((pass++))
else
  ((fail++)); echo "FAIL: tars-compact output needs skill reload, then pin, in order"; sed 's/^/    /' <<<"$out"
fi
jq -e '.hooks.SessionStart[] | select(.matcher == "compact") | .hooks[0].command | test("tars-compact.sh")' "$hooks/hooks.json" >/dev/null &&
  ((pass++)) || { ((fail++)); echo "FAIL: hooks.json must register tars-compact on compact"; }

# Lead hooks: stop needs WF-STATUS printed and sent to TARS; prompts become RUN: stops.
lead_dir="$work/.local/state/wf/lead"
printf '%s\n' '{"type":"user","message":{"content":"Load skills: wf:lead\nRepo: /r"}}' >"$work/lead.jsonl"
printf '%s\n' '{"type":"user","message":{"content":"Fix the bug"}}' >"$work/other.jsonl"
printf 'cse_tars\n' >"$pin"
lead() { # lead <hook> <session id> <json>
  out=$(printf '%s' "$3" | env HOME="$work" CLAUDE_CODE_REMOTE_SESSION_ID="$2" "$hooks/$1" 2>&1)
}
check() { [[ $1 == 0 ]] && pass=$((pass + 1)) || { ((fail++)); echo "FAIL: lead hooks: $2"; sed 's/^/    /' <<<"$out"; }; }
stop_in() { jq -nc --arg t "$work/$1" --arg m "$2" --argjson a "${3:-false}" \
  '{transcript_path: $t, last_assistant_message: $m, stop_hook_active: $a}'; }
send_in() { jq -nc --arg t "$work/lead.jsonl" --arg s "$1" --arg m "${2:-WF-STATUS: done-verified}" \
  '{transcript_path: $t, tool_input: {session_id: $s, message: $m}}'; }
status=$'Done.\n**WF-STATUS:** done-verified\nPR: none'
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl "$status")"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *send_message* && $out != *"print the"* ]]; echo $?)" "stop without send blocks and names the send"
lead lead-stop.sh cse_lead1 "$(jq -c '. + {background_tasks: [{id: "b1"}]}' <<<"$(stop_in lead.jsonl "no block")")"
check "$([[ -z $out ]]; echo $?)" "idle with background tasks passes"
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl "$status" true)"
check "$([[ -z $out ]]; echo $?)" "stop_hook_active passes"
lead lead-sent.sh cse_lead1 "$(send_in session_tars)"
check "$([[ -f $lead_dir/cse_lead1.sent ]]; echo $?)" "send to TARS (session_ form) leaves a marker"
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl "no block here")"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *"print the"* && $out != *send_message* ]]; echo $?)" "stop without WF-STATUS blocks"
check "$([[ ! -e $lead_dir/cse_lead1.sent ]]; echo $?)" "every stop clears the marker"
lead lead-sent.sh cse_lead1 "$(send_in @parent)"
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl "$status")"
check "$([[ -z $out ]]; echo $?)" "sent (@parent) and printed passes"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "progress: running tests")"
check "$([[ ! -e $lead_dir/cse_lead1.sent ]]; echo $?)" "send without a WF-STATUS line leaves no marker"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "WF-STATUS: running")"
check "$([[ ! -e $lead_dir/cse_lead1.sent ]]; echo $?)" "send with an invalid status leaves no marker"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "**WF-STATUS** waiting-operator")"
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl $'Done.\nwf-status waiting-operator')"
check "$([[ -z $out ]]; echo $?)" "status without a colon, any case, passes"
{ cat "$work/lead.jsonl"
  printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"text","text":"WF-STATUS: stuck\nPR: none"},{"type":"tool_use","name":"send_message"}]}}' \
    '{"type":"user","message":{"content":[{"type":"tool_result","content":"sent"}]}}'; } >"$work/printed.jsonl"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "WF-STATUS: stuck")"
lead lead-stop.sh cse_lead1 "$(stop_in printed.jsonl "Sent.")"
check "$([[ -z $out ]]; echo $?)" "block printed before the send in the same turn passes"
{ cat "$work/printed.jsonl"
  printf '%s\n' '{"type":"user","isMeta":true,"message":{"content":"<cross-session-message from-session=\"session_tars\">\nnext task\n</cross-session-message>"}}' \
    '{"type":"assistant","message":{"content":[{"type":"text","text":"Working."},{"type":"tool_use","name":"send_message"}]}}' \
    '{"type":"user","message":{"content":[{"type":"tool_result","content":"sent"}]}}' \
    '{"type":"user","isMeta":true,"message":{"content":"Stop hook feedback:\nwf: print it"}}'; } >"$work/stale.jsonl"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "WF-STATUS: stuck")"
lead lead-stop.sh cse_lead1 "$(stop_in stale.jsonl "Sent.")"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *"print the"* ]]; echo $?)" "block from the turn before a TARS message does not count"
# Ack stop: a turn that only read a TARS message (no tool calls) may end with a short "ack".
lead lead-sent.sh cse_lead1 "$(send_in session_tars "WF-STATUS: done-verified")"
lead lead-stop.sh cse_lead1 "$(stop_in printed.jsonl "WF-STATUS: done-verified")"
{ cat "$work/lead.jsonl"
  printf '%s\n' '{"type":"user","isMeta":true,"message":{"content":"<cross-session-message from-session=\"session_tars\">\nthanks\n</cross-session-message>"}}' \
    '{"type":"assistant","message":{"content":[{"type":"text","text":"ack"}]}}'; } >"$work/ack.jsonl"
{ cat "$work/lead.jsonl"
  printf '%s\n' '{"type":"user","isMeta":true,"message":{"content":"<cross-session-message from-session=\"session_tars\">\nthanks\n</cross-session-message>"}}' \
    '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash"}]}}' \
    '{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}' \
    '{"type":"assistant","message":{"content":[{"type":"text","text":"ack"}]}}'; } >"$work/ack-tools.jsonl"
lead lead-stop.sh cse_lead1 "$(stop_in ack.jsonl "ack")"
check "$([[ -z $out ]]; echo $?)" "ack after a TARS message with no tool calls passes without a re-send"
lead lead-stop.sh cse_lead1 "$(stop_in ack.jsonl "Ack: nothing changed.")"
check "$([[ -z $out ]]; echo $?)" "short ack text passes"
lead lead-stop.sh cse_lead1 "$(stop_in ack-tools.jsonl "ack")"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *send_message* ]]; echo $?)" "ack after tool calls still needs the send"
lead lead-stop.sh cse_lead1 "$(stop_in ack.jsonl "Done, all merged.")"
check "$([[ $(jq -r .decision <<<"$out") == block ]]; echo $?)" "stop without ack text still blocks"
lead lead-stop.sh cse_lead1 "$(stop_in ack.jsonl $'ack\nWF-STATUS: stuck')"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *send_message* ]]; echo $?)" "ack carrying a new status still needs the send"
rm -f "$lead_dir/cse_lead1.last"
lead lead-stop.sh cse_lead1 "$(stop_in ack.jsonl "ack")"
check "$([[ $(jq -r .decision <<<"$out") == block ]]; echo $?)" "ack without an earlier sent block blocks"
check "$([[ $(cat "$lead_dir/cse_lead1.last" 2>/dev/null) == "" ]]; echo $?)" "a stop does not recreate the sent block"
lead lead-sent.sh cse_lead1 "$(send_in session_tars "WF-STATUS: stuck")"
check "$([[ $(cat "$lead_dir/cse_lead1.last") == "WF-STATUS: stuck" ]]; echo $?)" "send keeps the sent block"
lead lead-stop.sh cse_lead1 "$(stop_in printed.jsonl "WF-STATUS: stuck")"
lead lead-stop.sh cse_lead1 "$(stop_in lead.jsonl "WF-STATUS: running")"
check "$([[ $(jq -r .decision <<<"$out") == block && $out == *"print the"* ]]; echo $?)" "printed invalid status blocks"
lead lead-sent.sh cse_lead1 "$(send_in session_other)"
check "$([[ ! -e $lead_dir/cse_lead1.sent ]]; echo $?)" "send to another session leaves no marker"
lead lead-stop.sh cse_other "$(stop_in other.jsonl "hi")"
check "$([[ -z $out && ! -e $lead_dir/cse_other ]]; echo $?)" "non-Lead session is silent and not cached"
lead lead-stop.sh cse_tars "$(stop_in lead.jsonl "hi")"
check "$([[ -z $out ]]; echo $?)" "TARS is silent"
perm='{"tool_name":"Bash","tool_input":{"command":"sudo pacman -S jq"},"transcript_path":"'"$work"'/lead.jsonl"}'
lead lead-permission.sh cse_lead1 "$perm"
check "$([[ $(jq -r .hookSpecificOutput.decision.behavior <<<"$out") == deny && $out == *'RUN: cd <repo from your brief> && sudo pacman -S jq'* ]]; echo $?)" "Lead prompt becomes a deny with RUN:"
lead lead-permission.sh cse_lead1 "$(jq -c '.tool_name = "Write" | .tool_input = {file_path: "/x", content: "big"}' <<<"$perm")"
check "$([[ $(jq -r .hookSpecificOutput.decision.behavior <<<"$out") == deny && $out == *"Write action"* && $out != *RUN:* ]]; echo $?)" "non-Bash prompt asks, no RUN:"
lead lead-permission.sh cse_lead1 "$(jq -c '. + {agent_id: "a1"}' <<<"$perm")"
check "$([[ -z $out ]]; echo $?)" "subagent prompt is left alone"
lead lead-permission.sh cse_other "$(jq -c --arg t "$work/other.jsonl" '.transcript_path = $t' <<<"$perm")"
check "$([[ -z $out ]]; echo $?)" "non-Lead prompt is left alone"
for e in Stop PermissionRequest; do
  jq -e --arg e "$e" '.hooks[$e][0].hooks[0].command | test("lead-")' "$hooks/hooks.json" >/dev/null
  check $? "hooks.json registers $e"
done
jq -e '.hooks.PostToolUse[] | select(.matcher == "mcp__claude-code-remote__send_message")' "$hooks/hooks.json" >/dev/null
check $? "hooks.json registers lead-sent"

# Identity: a TARS-written marker makes a Lead on its own; the brief line is the
# fallback; the pinned TARS and subagents never count, marker or not.
sess() { # sess <hook> <session id> <json>
  out=$(printf '%s' "$3" | env HOME="$work" CLAUDE_CODE_REMOTE_SESSION_ID="$2" "$hooks/$1" 2>&1)
  code=$?
}
tool_in() { # tool_in <tool> [transcript] [agent id]
  jq -nc --arg n "$1" --arg t "$work/${2:-other}.jsonl" --arg a "${3:-}" \
    '{tool_name: $n, tool_input: {file_path: "/w/a.png", command: "claude --cloud -p hi"}, transcript_path: $t, cwd: "/"}
      + (if $a == "" then {} else {agent_id: $a} end)'
}
: >"$lead_dir/cse_mark1"
sess lead-images.sh cse_mark1 "$(tool_in Read)"; [[ $code == 2 ]]; check $? "marker alone makes a Lead"
: >"$lead_dir/cse_mark2"
sess lead-images.sh session_mark2 "$(tool_in Read)"; [[ $code == 2 ]]; check $? "marker in cse_ form matches a session_ id"
sess lead-images.sh cse_brief1 "$(tool_in Read lead)"; [[ $code == 2 && -f $lead_dir/cse_brief1 ]]; check $? "brief line still makes a Lead and writes the marker"
sess lead-images.sh cse_nomark "$(tool_in Read)"; [[ $code == 0 ]]; check $? "no marker and no brief line is not a Lead"
: >"$lead_dir/cse_tars"
sess lead-images.sh cse_tars "$(tool_in Read lead)"; [[ $code == 0 ]]; check $? "pinned TARS is never a Lead"
sess lead-images.sh cse_mark1 "$(tool_in Read other a1)"; [[ $code == 0 ]]; check $? "subagent with a marker is not a Lead"

# session-tools-guard: TARS and Leads lose PushNotification and AskUserQuestion.
for t in PushNotification AskUserQuestion; do
  sess session-tools-guard.sh cse_mark1 "$(tool_in $t)"; [[ $code == 2 && $out == *waiting-operator* ]]; check $? "$t denied in a Lead"
  sess session-tools-guard.sh cse_tars "$(tool_in $t)"; [[ $code == 2 && $out == *wf-notify* ]]; check $? "$t denied in TARS"
  sess session-tools-guard.sh cse_nomark "$(tool_in $t)"; [[ $code == 0 && -z $out ]]; check $? "$t allowed in an operator session"
  printf '%s' "$(tool_in $t)" | env -u CLAUDE_CODE_REMOTE_SESSION_ID HOME="$work" "$hooks/session-tools-guard.sh" >/dev/null 2>&1
  check $? "$t allowed in a local session"
done
jq -e '.hooks.PreToolUse[] | select(.matcher == "PushNotification|AskUserQuestion") | .hooks[0].command | test("session-tools-guard.sh")' \
  "$hooks/hooks.json" >/dev/null
check $? "hooks.json registers session-tools-guard"

# git-guard: claude --cloud sends into another session; TARS, Leads and their subagents may not.
cloud() { jq -c --arg c "$1" '.tool_name = "Bash" | .tool_input = {command: $c}' <<<"$(tool_in Bash "${2:-other}" "${3:-}")"; }
for c in 'claude --cloud -p hi' 'claude -p hi --cloud=session_x' '/usr/bin/claude --cloud x'; do
  sess git-guard.sh cse_mark1 "$(cloud "$c")"; [[ $code == 2 && $out == *--cloud* ]]; check $? "Lead blocked: $c"
done
sess git-guard.sh cse_tars "$(cloud 'claude --cloud -p hi')"; [[ $code == 2 ]]; check $? "TARS blocked: claude --cloud"
sess git-guard.sh cse_brief2 "$(cloud 'claude --cloud -p hi' lead)"; [[ $code == 2 ]]; check $? "brief-line Lead blocked: claude --cloud"
sess git-guard.sh cse_mark1 "$(cloud 'claude --cloud -p hi' other a1)"; [[ $code == 2 ]]; check $? "Lead subagent blocked: claude --cloud"
sess git-guard.sh cse_nomark "$(cloud 'claude --cloud -p hi')"; [[ $code == 0 ]]; check $? "operator session may use claude --cloud"
sess git-guard.sh cse_mark1 "$(cloud 'claude -p "summarise --cloud docs"')"; [[ $code == 0 ]]; check $? "Lead claude without --cloud is allowed"

# agent-model: warns on Agent calls without a model, silent otherwise.
agent_input() { jq -nc --arg t "$1" --arg m "$2" '{tool_name: "Agent", tool_input: ({subagent_type: $t, prompt: "x"} + (if $m == "" then {} else {model: $m} end))}'; }
run agent-model.sh "$(agent_input general-purpose '')"
[[ $code == 0 && $out == *additionalContext*"sets no model"* ]]; check $? "agent-model warns without a model"
for args in 'general-purpose sonnet' 'wf:explorer ' 'fork '; do
  run agent-model.sh "$(agent_input "${args% *}" "${args#* }")"
  [[ $code == 0 && -z $out ]]; check $? "agent-model silent: $args"
done
jq -e '.hooks.PreToolUse[] | select(.matcher == "Agent")' "$hooks/hooks.json" >/dev/null
check $? "hooks.json registers agent-model"

# lead-images: a Lead never reads images; subagents and other sessions may.
img() { # img <session id> <file path> [transcript] [agent id]
  out=$(jq -nc --arg t "$work/${3:-lead}.jsonl" --arg p "$2" --arg a "${4:-}" \
    '{tool_name: "Read", tool_input: {file_path: $p}, transcript_path: $t} + (if $a == "" then {} else {agent_id: $a} end)' |
    env HOME="$work" CLAUDE_CODE_REMOTE_SESSION_ID="$1" "$hooks/lead-images.sh" 2>&1)
  code=$?
}
img cse_lead1 /w/shots/home-390.png; [[ $code == 2 && $out == *wf:product-qa* ]]; check $? "lead-images blocks a Lead reading a PNG"
img cse_lead1 /w/shots/HOME.JPEG; [[ $code == 2 ]]; check $? "lead-images ignores case"
img cse_lead1 /w/src/page.tsx; [[ $code == 0 ]]; check $? "lead-images allows source files"
img cse_lead1 /w/shots/home.png lead qa1; [[ $code == 0 ]]; check $? "lead-images allows subagents"
img cse_img_other /w/shots/home.png other; [[ $code == 0 ]]; check $? "lead-images allows non-Lead sessions"
jq -e '.hooks.PreToolUse[] | select(.matcher == "Read") | .hooks[0].command | test("lead-images.sh")' "$hooks/hooks.json" >/dev/null
check $? "hooks.json registers lead-images on Read"

# secrets-guard covers Claude's credentials file.
expect block "credentials file read" secrets-guard.sh "$(file_input Read /home/u/.claude/.credentials.json)"
mkdir -p "$work/cfg" && : >"$work/cfg/.credentials.json"
expect block "grep rooted at a config dir" secrets-guard.sh "$(jq -nc --arg p "$work/cfg" '{tool_name: "Grep", tool_input: {pattern: "x", path: $p}}')"
expect block "grep credentials glob" secrets-guard.sh "$(jq -nc '{tool_name: "Grep", tool_input: {pattern: "x", glob: ".credentials*"}}')"
expect allow "grep elsewhere" secrets-guard.sh "$(jq -nc --arg p "$work/jh" '{tool_name: "Grep", tool_input: {pattern: "x", path: $p}}')"


# PR sign-off guard: gh pr comment|review|edit and the GitHub MCP write tools refuse AI sign-offs.
for cmd in 'gh pr comment 1 --body "ok

https://claude.ai/code/session_01abc"' 'gh pr review 1 --approve --body "Generated with [Claude Code](https://claude.com/claude-code)"' 'gh pr edit 1 --body "x

🤖 Generated with Claude Code"' 'gh pr edit 1 -b "Generated by Claude Code"' 'gh pr create --title x --body "x

Claude-Session: https://claude.ai/code/session_01abc"'; do
  expect block "gh sign-off: ${cmd%%$'\n'*}" git-guard.sh "$(bash_input "$cmd")"
done
expect block "gh sign-off message says how to fix" git-guard.sh "$(bash_input 'gh pr comment 1 --body "https://claude.ai/code/session_01abc"')"
[[ $out == *"drop the AI attribution line"* ]]; check $? "gh sign-off refusal says to drop the line"
expect allow "gh pr comment mentions claude.ai" git-guard.sh "$(bash_input 'gh pr comment 1 --body "Open claude.ai and check the settings page"')"
expect allow "gh pr review mentions Claude Code" git-guard.sh "$(bash_input 'gh pr review 1 --comment --body "The runner adds Generated with Claude Code lines; the guard drops them"')"
mcp_in() { jq -nc --arg t "$1" --argjson i "$2" '{tool_name: $t, tool_input: $i}'; }
for tool in create_pull_request update_pull_request add_issue_comment update_issue_comment issue_write pull_request_review_write add_comment_to_pending_review add_reply_to_pull_request_comment; do
  expect block "mcp sign-off link: $tool" pr-text-guard.sh "$(mcp_in "mcp__github__$tool" '{"owner":"o","repo":"r","title":"Fix x","body":"Done.\n\nhttps://claude.ai/code/session_01abc"}')"
  expect allow "mcp clean body: $tool" pr-text-guard.sh "$(mcp_in "mcp__github__$tool" '{"owner":"o","repo":"r","title":"Fix x","body":"Done. See claude.ai for the docs."}')"
done
expect block "mcp generated-with line" pr-text-guard.sh "$(mcp_in mcp__github__create_pull_request '{"title":"Fix x","body":"Done.\n\n🤖 Generated with [Claude Code](https://claude.com/claude-code)"}')"
expect block "mcp generated-with line, plain" pr-text-guard.sh "$(mcp_in mcp__github__add_issue_comment '{"body":"Generated by Claude Code"}')"
expect block "mcp session trailer" pr-text-guard.sh "$(mcp_in mcp__github__update_pull_request '{"body":"x\n\nClaude-Session: abc"}')"
expect block "mcp sign-off in the title" pr-text-guard.sh "$(mcp_in mcp__github__create_pull_request '{"title":"x https://claude.ai/code/session_01abc","body":"ok"}')"
[[ $out == *"drop the AI attribution line"* ]]; check $? "mcp sign-off refusal says to drop the line"
expect allow "mcp body mentions claude.ai without a session link" pr-text-guard.sh "$(mcp_in mcp__github__create_pull_request '{"title":"Fix x","body":"Docs live at https://claude.ai/settings; mentions Claude Code in prose."}')"
expect allow "mcp call without text" pr-text-guard.sh "$(mcp_in mcp__github__update_pull_request '{"owner":"o","repo":"r","pullNumber":1,"state":"closed"}')"
expect block "pr-text-guard blocks unreadable input" pr-text-guard.sh 'not json'
matcher=$(jq -r '.hooks.PreToolUse[] | select(.hooks[0].command | test("pr-text-guard.sh")) | .matcher' "$hooks/hooks.json")
for t in mcp__github__create_pull_request mcp__plugin_github_github__add_issue_comment mcp__github__pull_request_review_write; do
  [[ $t =~ ^($matcher)$ ]]; check $? "pr-text-guard matcher covers $t"
done
for t in mcp__github__pull_request_read mcp__github__merge_pull_request mcp__plugin_wf_jenkins__getBuild; do
  [[ ! $t =~ ^($matcher)$ ]]; check $? "pr-text-guard matcher leaves $t alone"
done
jq -e '.hooks.PreToolUse[] | select(.hooks[0].command | test("pr-text-guard.sh")) | .hooks[0].onFailure == "block"' "$hooks/hooks.json" >/dev/null
check $? "hooks.json blocks on pr-text-guard failure"

echo "hooks: $pass passed, $fail failed"
((fail == 0))
