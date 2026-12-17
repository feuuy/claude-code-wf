---
name: verify
description: Prove a slice works with the least testing that gives real confidence. Runs the repo's checks, tests sensitive behavior, and screenshots UI. Use after wf:build or wf:fix.
---

1. Run checks, tests and fixes yourself; send long logs to `wf:explorer` for a summary.
   - Run existing `pnpm typecheck`, `pnpm lint`, `pnpm format:check` (or `pnpm exec prettier --check .`).
   - Propose and report missing scripts.
   - Next.js 16+ with the dev server running: use next-devtools (`nextjs_index`, then `nextjs_call`) for errors, routes and logs before screenshots or long logs; it does not work on `next start` previews.
   - Run `pnpm build` unless `wf:ship` will wait for Jenkins.
   - Run existing touched-area tests, including the E2E specs that cover changed routes and components (grep spec files for the changed routes, test ids and component names); update the specs your change makes stale in the same slice. When CI runs E2E, leave the full suite to it (`wf:ship` waits); otherwise run the full suite once per slice, before the PR.
   - Performance measurements (frame times, layout counts, Lighthouse) and full E2E runs only when the host's 1-minute load (`cut -d' ' -f1 /proc/loadavg`) is under 1.5; otherwise wait, or record the load and mark the numbers unreliable.
   - For changed web pages, forms, images, dates or server headers, check the applicable `wf:standards` Web platform items on the built app (`curl -s -D - -o /dev/null <url>` for headers, rendered HTML for the rest).
2. Run the check that `wf:scope` mapped to each acceptance criterion. Use `wf:standards`' Tests rules to decide whether to add tests; break code once to prove each new test fails. Verify other changes, including docs/config/CLI criteria, with relevant existing checks or focused manual evidence.
3. When UI or user flows that need the running app are affected, run the `wf:standards` anti-slop detector and the capture script, and read their results first; fix failed scripted checks. A new design's last slice also runs the `wf:standards` Impeccable passes first. A Normal slice stops there, except a Normal feature's last or final QA slice (Visual QA rule, `global/AGENTS.md`); otherwise run `wf:product-qa` on the head (at most 2 rounds, `references/ui-evidence.md`).
   - It checks the applicable acceptance criteria, and for UI captures and critiques evidence per [ui-evidence.md](references/ui-evidence.md) at the scope the size sets (its Scope).
   - Capture, checks, model copies and carrying follow the reference; pass `<prev-dir>` only as its Fix rounds allow.
   - Read its verdict file, not the images (`references/ui-evidence.md` Screenshots).
   - Fix visible defects and follow the reference's fix-round rules.
   - Once `wf:review` reports blockers for a head, skip its pending captures; capture the fixed head instead.
4. Product QA server rules:
   - Run one Product QA task per worktree at a time; dev servers in one worktree can lock each other out.
   - Product QA tasks needing a server use `ss -ltn` for free ports, start their own server, record its PID and stop it by PID; never test another server (`reuseExistingServer` can reuse it).
   - Pass env inline; propose env-configurable ports if Playwright hardcodes them.
   - The second time a repo's app needs manual start or seed steps, add one script for them and name it in briefs.
5. For an operator review of a built UI (`wf:design` step 7) or a preview request, follow [preview.md](references/preview.md) for port selection, Tailscale and cleanup.
6. Commit fixes before final checks. Give `wf:review`/`wf:ship` a receipt of about four lines plus the criteria list:
   - HEAD SHA and check results; expected Jenkins contexts (`ci/quality`, plus `ci/e2e` when E2E applies) or N/A.
   - UI/UX: results, screenshot paths, matrix/fidelity coverage and Product QA's open finding IDs; or N/A with the reason.
   - Criteria: one line per acceptance criterion with the check that covers it (test, command, E2E run or Product QA repro) and its result. Mark a criterion unchecked only with a reason; reading the code is not a check.
   - Operator-accepted exceptions, if any.

## Revalidation

After a rebase or new commit, reuse evidence only while its inputs are unchanged: touched source, dependencies/lockfile, shared styles/tokens, config, schema, acceptance criteria, design reference and matrix. Rerun only what changed, except UI evidence: reuse it whole only when the rebase changed no rendered source, styles or dependencies anywhere in the app; otherwise rerun it for the size's scope (UI evidence Scope). A rebase needs no new review when inputs are unchanged and `git range-diff origin/main ORIG_HEAD HEAD`, run right after it, marks every commit `=`. Name the prior SHA and reused evidence in the new receipt.
