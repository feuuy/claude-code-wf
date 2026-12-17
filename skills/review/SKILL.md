---
name: review
description: Lead-run review of your slice's committed branch with fix rounds, after wf:verify and before wf:ship. Not for read-only branch or PR audits; those go to the reviewer agent.
---

Small work (`global/AGENTS.md`) gets no review: go to `wf:ship`. Normal and Large get one fresh `wf:reviewer` (model and effort per `wf:lead` Roles) per slice; re-review only per step 3.

1. Commit everything; require `wf:verify`'s receipt for HEAD.
   - Lead honors an explicitly pinned base; otherwise fetches and resolves the current target base (normally `origin/main`). Record exact base and candidate SHAs; review committed `git diff <base SHA>...<candidate SHA>` (later rounds: step 3) and record `git status --short`.
   - Delegate read-only review with those exact SHAs, the worktree path, the acceptance criteria quoted from the spec, the threat model, the receipt and the `wf:lead` Delegation brief. Omit the rest of the spec and your reasoning; extra context lowers what reviewers catch. The reviewer must not silently substitute local `main` or fetch/mutate Git to resolve identity; ask the lead if identity is missing.
   - For auth, payments or input handling, always include authz, input validation, secrets and injection in the reviewer brief; in Claude Code also run `/security-review`.
   - Reuse the receipt's Product QA UI verdict only under `wf:verify`'s Revalidation rule; unchanged screenshots alone are insufficient.
2. Confirm `git status --short` unchanged. Use `wf:standards` severity. Fix every blocker. Fix a should-fix only when you agree it is worth fixing now; give each rejected or out-of-scope should-fix a one-line reason in the PR body's testing section, in plain words (no round or finding IDs). Nits are optional. Explain disagreements on blockers in the next stop (`waiting-operator`; TARS answers unless the item is reserved).
3. After fixes, rerun affected checks and reissue the receipt. Re-review only when a blocker was fixed:
   - Small blocker fixes (about 30 lines, one area, outside auth, payments, schema, data integrity and security): read `git diff <previous round head>..HEAD` against the findings yourself.
   - Larger or sensitive blocker fixes, and conflict resolutions: a new re-review. Each round is a new `wf:reviewer` run with the brief, prior findings, responses and unresolved objections. Re-reviewers check that range and raise new categories only as blockers.
   - Keep fixing while blockers shrink and stay in scope; this needs no new approval. Stop `waiting-operator` (TARS answers unless the item is reserved) only when a fix needs a scope or design change or new authority, or when the same blocker returns after two fixes. Post-rebase and CI fixes follow the same rule.
4. Hand over to `wf:ship` when no blockers remain.
