#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2016  # sed indents output; hook inputs hold literal $
# Checks that git-guard blocks internal-sounding GitHub text and allows plain text.
# Usage: tests/gh-text.test.sh
set -uo pipefail

root="$(cd "$(dirname -- "$0")/.." && pwd)"
hooks="$root/hooks"
work=$(mktemp -d)
work=$(cd "$work" && pwd -P)
trap 'rm -rf "$work"' EXIT
git init -q -b main "$work/repo"
git -C "$work/repo" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
git -C "$work/repo" switch -q -c feat/x
# A TARS session, so release commands reach the text check.
mkdir -p "$work/home/.local/state/wf"
printf 'tars-1\n' >"$work/home/.local/state/wf/tars-session"
pass=0 fail=0

guard() { # guard <command> -> sets code and out
  local json
  json=$(jq -nc --arg c "$1" --arg d "$work/repo" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d, session_id: "s1"}')
  out=$(printf '%s' "$json" | env HOME="$work/home" CLAUDE_CODE_REMOTE_SESSION_ID=tars-1 "$hooks/git-guard.sh" 2>&1)
  code=$?
}
expect() { # expect <allow|block> <description> <command> [message substring]
  guard "$3"
  if { [[ $1 == block && $code == 2 ]] || [[ $1 == allow && $code == 0 ]]; } && [[ -z ${4:-} || $out == *"$4"* ]]; then
    ((pass++))
  else
    ((fail++)); echo "FAIL: $2 (expected $1, exit $code)"; [[ -n $out ]] && sed 's/^/    /' <<<"$out"
  fi
}

good_body='## What changed
Chat keeps the last message in view while the keyboard is open.

## Why
The composer covered the newest reply on small phones.

## How it was tested
- Checks pass.
- Opened a long thread on a 390px viewport and typed; the last message stayed visible.

Size: Normal'
printf '%s\n' "$good_body" >"$work/good.md"

# Titles.
expect allow "plain PR title" 'gh pr create --title "fix(chat): keep the last message in view" --body-file '"$work/good.md"
expect allow "issue title without prefix" 'gh issue create --title "Approval sheet does not open from a notification" --body "Steps: tap the notification. Expected: sheet opens."'
expect allow "release title" 'gh release create v1.2.0 --title "v1.2.0" --notes "Adds search."'
for title in 'S12: release QA fixes and release signing' 'feat(settings): add theme toggle (S10)' 'fix(chat): reconnect after sleep (S4c, S5)' 'F2 follow-ups from review' 'S10 notifications: checks and deviations carried past merge' 'feat: slice S4 of the plan' 'fix: deviations from the plan'; do
  expect block "title: $title" "gh pr create --title \"$title\" --body ok" "title-"
done
expect block "title over 80 characters" 'gh pr create --title "fix(chat): '"$(printf 'x%.0s' {1..80})"'" --body ok' "title-length"
expect block "short -t flag" 'gh pr create -t "S3: tidy up" -b ok' "title-slice-id"
expect block "title= form" 'gh pr edit 4 --title="S3: tidy up"' "title-slice-id"
expect block "issue title" 'gh issue create --title "S13 carried: costly-model confirmation" --body ok' "title-"
expect block "commit subject" 'git commit -m "S4: add settings screen"' "title-slice-id"
expect block "commit subject, combined flags" 'git commit -am "feat(app): S4 plumbing (S4)"' "title-slice-id"
expect allow "commit subject" 'git commit -m "feat(settings): add a theme toggle"'
expect allow "commit with a body paragraph" 'git commit -m "fix(chat): keep the last message in view" -m "The composer covered the newest reply on small phones."'
expect allow "a word like S3 inside a sentence is fine" 'gh pr create --title "fix(auth): refresh S3 upload tokens before they expire" --body ok'

# Ordinary technical names and words are not slice IDs or process text.
for title in 'fix: S3 upload retries on timeout' 'fix(upload): S3 presigned URLs expire too early' 'feat(S3): stream large uploads' 'fix: H1 heading wraps on mobile' 'fix(editor): F5 refresh loses draft' 'feat(stats): show standard deviation per week' 'fix(lead): print WF-STATUS before the send'; do
  expect allow "title: $title" "gh pr create --title \"$title\" --body ok"
done
expect allow "docs path in a commit body" 'git commit -m "docs(search): drop the search spec" -m "Removes docs/specs/search.md."'
expect allow "round and N-1 in ordinary prose" 'gh pr create --title "feat(x): add y" --body "Round 2 pairings avoid repeat matches; stops at N-1."'
expect allow "scratch path inside backticks" 'gh pr create --title "feat(x): add y" --body "Reports go to `~/.cache/wf/scratch`."'
expect allow "issue may quote a long trace" 'gh issue create --title "Crash on startup" --body "'"$(printf 'at frame %s\n' $(seq 1 25))"'"'
expect allow "gh -m is a milestone" 'gh issue create --title "Crash on startup" --body ok -m "S4 milestone"'
expect allow "command substitution is not read" 'git commit -m "$(cat <<'"'"'EOF'"'"'
fix(x): add y

Refs: docs/plans/x.md
EOF
)"'

# Bodies.
expect allow "plain body file" 'gh pr create --title "fix(chat): keep the last message in view" --body-file '"$work/good.md"
expect allow "Size footer with an ID is exempt" 'gh pr create --title "feat(x): add y" --body "Adds y.

Size: Normal"'
expect block "WF-STATUS" 'gh pr create --title "feat(x): add y" --body "Adds y. WF-STATUS: done-verified"' "wf-status"
expect block "deviations heading" 'gh pr create --title "feat(x): add y" --body "## What
Adds y.

## Deviations
None."' "process-section"
expect block "carried gaps" 'gh issue create --title "Reconnect is untested" --body "Carried gaps from the last slice."' "process-section"
expect block "reviewer rounds" 'gh pr create --title "feat(x): add y" --body "Opus review round 2: no blockers."' "review-log"
expect block "finding IDs" 'gh pr create --title "feat(x): add y" --body "Fixes UI-3 and N-1."' "review-log"
expect block "slice reference" 'gh pr create --title "feat(x): add y" --body "This is slice S4 of the plan."' "slice-id"
expect block "local path" 'gh pr create --title "feat(x): add y" --body "Screenshots in ~/.cache/wf/verify/x."' "local-path"
expect block "tmp path" 'gh pr create --title "feat(x): add y" --body "Log in /tmp/out.txt"' "local-path"
printf '%s\n' '## How it was tested' '```' $(seq 1 20) '```' >"$work/dump.md"
expect block "long fenced block" 'gh pr create --title "feat(x): add y" --body-file '"$work/dump.md"' ' "check-dump"
printf '%s\n' 'Adds y.' '✓ lint' '✓ types' '✓ unit' '✓ build' '✓ e2e' >"$work/ticks.md"
expect block "pass lines" 'gh pr create --title "feat(x): add y" --body-file '"$work/ticks.md" "check-dump"
seq 1 120 | sed 's/^/Line /' >"$work/long.md"
expect block "over 100 lines" 'gh pr edit 3 --body-file '"$work/long.md" "body-length"
mkdir -p "$work/home/.cache/wf"
printf 'Adds y. WF-STATUS: done-verified\n' >"$work/home/.cache/wf/body.md"
expect block "tilde body file" 'gh pr create --title "feat(x): add y" --body-file ~/.cache/wf/body.md' "wf-status"
expect block "release notes with WF-STATUS" 'gh release create v1.0.0 --title v1.0.0 --notes "WF-STATUS: done"' "wf-status"
expect allow "short fence is fine" 'gh pr create --title "feat(x): add y" --body "Run:

```
pnpm test
```"'
expect allow "edit that changes only labels" 'gh pr edit 3 --add-label bug'
expect allow "merge is not checked" 'gh pr merge 3 --squash --delete-branch'
expect allow "pr view" 'gh pr view 3 --json title'

echo "gh-text: $pass passed, $fail failed"
((fail == 0))
