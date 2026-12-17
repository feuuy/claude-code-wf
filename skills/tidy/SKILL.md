---
name: tidy
description: Clean up the local and remote repo and the docs after a merge, so the next person can trust them. Use after a PR merges, and at the end of a feature.
---

1. After merging a worktree slice, check `git worktree list`; run `git worktree remove <path>` (`../<repo>-wt/<slug>`) only if still present (`gh pr merge --delete-branch` does not remove worktrees). Run `git worktree prune` for stale entries.
2. `git fetch --prune`, `git switch main`, `git pull`; delete the merged local branch only if still present; confirm remote deletion. Report other stale branches; delete only yours.
3. Stop this work's owned servers and its preview (`<repo>/scripts/wf-preview.sh stop <project>`).
4. Clean captures per `wf:verify`'s `references/ui-evidence.md` (Evidence ownership).
5. Confirm the slice updated living docs per `wf:standards` Docs; after a feature's last slice, confirm its spec and plan are deleted. Report cleanup and any missing docs or leftovers; no routine audits or follow-up cleanup PRs.
