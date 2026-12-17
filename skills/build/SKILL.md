---
name: build
description: Implement one planned slice on its own branch and worktree, written by the session itself, following the repo's patterns and current library docs. Use after wf:plan (and wf:design for UI).
---

The spec and plan drafts live on the `docs/<slug>` branch (`wf:scope`, `wf:plan`). Before any slice session, the scope and plan session merges it, with any design tokens/artifacts, to main through a docs PR after plan approval, then deletes `docs/<slug>` locally and remotely. Worktrees from `origin/main` cannot see local-only artifacts.

## One slice

One fresh session per slice (`wf:plan` step 7): build only the slice the brief names.

1. Work in a worktree for every slice, never the main checkout, so scripts other sessions run from it (previews) never change under them: `git fetch origin`, then `git worktree add ../<repo>-wt/<slug> -b feat/<slug> origin/main` (or `fix/`, `chore/`). Keep this sibling worktree rather than `claude --worktree`: the main checkout stays on main for merges and for other slice sessions. Unless only a few known files change, ask `wf:explorer` for affected files, patterns and examples.
2. Write the slice yourself under `wf:standards`, in the worktree only. Hand bulk mechanical edits to `wf:worker` (`wf:lead` Delegation) and read its diff.
   - For UI, build on the default stack (`wf:design-system` `references/stack.md`, component choice and guards per `references/registries.md`) and the approved concept stills and `docs/design/<slug>/README.md` (what the stills do not show is described there); record every departure from a still or the README as a `proposed` row in `docs/DEVIATIONS.md` in the same PR (`wf:verify` UI evidence, Deviations), never decide it silently, and follow the UI standards (`wf:standards` `references/ui.md`) plus the Scope and Seed rules in `wf:verify`'s `references/ui-evidence.md`. When restyling registry or upstream items, keep their transitions (`wf:standards` UI, Motion).
   - Each slice session uses its own test database or schema, Redis DB or key prefix, test data and free app/e2e ports; parallel sessions never share stateful test resources. Never fall back to a default local database or Redis DB 0, and never drop or recreate a database the task did not create.
   - Next.js 16+ with the dev server running: use next-devtools (`nextjs_index`, then `nextjs_call`) for errors, routes and logs before screenshots or long logs; it does not work on `next start` previews.
3. Check `git status` and the diff, commit conventionally in plain words (`wf:standards` [GitHub writing](../standards/references/github-writing.md): no slice IDs in the subject), then `wf:verify`. Apply `wf:standards`' docs rules.

## After merges

After the last slice of a feature, run the main build and an end-to-end smoke test of its main flow. A broken main is fixed before the next slice starts. Parallel slices are separate sessions in separate worktrees; each rebases on main before its merge (`wf:ship`).
