---
name: fix
description: Lighter flow for bugs and hotfixes - reproduce, find the root cause, smallest fix, then verify, review when the size has one, and ship. Use for bug reports instead of the full pipeline.
---

1. Branch `fix/<slug>` from current main in a worktree, never the main checkout (`wf:build` One slice step 1). Send broad searches to `wf:explorer`.
2. Next.js 16+ with the dev server running: use next-devtools (`nextjs_index`, then `nextjs_call`) for errors, routes and logs before screenshots or long logs; it does not work on `next start` previews. Reproduce the bug. Add a failing regression test only for sensitive behavior under `wf:standards`; otherwise use an existing check or manual reproduction. For visual bugs, follow `wf:verify`'s `references/ui-evidence.md` (Fix rounds).
3. State root cause in one sentence; otherwise report ruled-out causes and ask before guessing. A bug seen only on a real device, or not reproduced, never stops for the operator to test a guess: build a reproduction first (`wf:verify` `references/ui-evidence.md` Real states, touch and blur), and if that fails, stop `stuck` asking for a device trace or for an Opus Lead.
4. Write the smallest cause-fixing change yourself; mix in no cleanup or refactoring. Read diff before committing; write the commit and PR in plain words (`wf:standards` [GitHub writing](../standards/references/github-writing.md)).
5. Pass reproduction, expected behavior and any regression test as acceptance criteria to `wf:verify` and `wf:review`. Verify the fix against them, then `wf:review` when the size has one (`global/AGENTS.md`), then `wf:ship`.
