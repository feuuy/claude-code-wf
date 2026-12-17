# Delegation

## Briefs and reports

Write briefs and handoffs as plain Markdown prose in full words, about 2,500 characters or less. Link artifacts instead of pasting them; do not assume parent history. Omit empty sections and never wrap the whole brief in a code fence.

Every brief:

- Opens with `Load skills:` listing every skill from Skill routing.
- Gives goal, the acceptance criteria quoted word for word from the spec with a link to the plan section, directory and files, constraints, checks, and the completion boundary: what done means and where to stop.
- Workers (bulk edits): the exact files or pattern, the change and the check; no design choices left open.
- Reviewers: exact base and candidate SHAs. Doc reviews: the doc at its commit SHA (or file path), the base SHA, the goals and operator decisions, the confirmed spec for a plan, and `wf:scope` or `wf:plan` on the `Load skills:` line.
- Safety code: threat model, what it must stop and what it only catches by mistake.
- Explorers: question, directories/sources, thoroughness and report cap.
- Product QA and workers running stateful tests: the test database and Redis URLs to use. Product QA also gets worktree, HEAD SHA, criteria, the size and every route, item and state in scope (plus the matrix for a provided design), seed command and `wf:verify`'s server rules. UI scope, fix-round inputs and screenshot directory follow `wf:verify`'s `references/ui-evidence.md`.
- Re-review: follow `wf:review`'s round briefs.

Reports:

- Accept accurate blocked-status reports even if required skills could not load. Request missing substantive work/skills when feasible and necessary; never rerun an unchanged failure just to satisfy report format.
- Every delegate report (worker, reviewer, explorer, product-qa, any Agent hand-back) is about 600 tokens or less, with full details in a scratch file whose path the report gives (`global/AGENTS.md` Delegates).
- Workers: files changed and the check result. Explorers: `path:line`/URLs. Reviewers and Product QA: their agent's finding format.

## Continuation handoffs

Write a session's handoff to `~/.cache/wf/handover/<project>-<slice>.md` (lower case, `scope` or `plan` for those phases) and give its path in the stop; the next session's brief names it. Include the goal and decisions; current worktree, branch and HEAD; done and remaining work; checked and unchecked evidence; blockers and the exact next action. Keep only useful context, with links to the artifacts needed to continue.

## Skill routing

Routing for helpers and for sessions doing the work themselves: load `wf:standards`, plus:

| Task touches | Add |
|---|---|
| Non-UI implementation/fix | `wf:build` or `wf:fix` rules relevant to the slice |
| Verification/checks | `wf:verify` |
| User-facing text: UI copy, labels, errors, empty states, translations, metadata, emails, marketing pages, copy audits | `wf:copywriting` |
| Tokens, shared components, theming, UI consistency | `wf:design-system` |
| Web pages, forms, images, dates, security headers, browser APIs | `wf:web-platform` |
| UI build, product QA, capture or critique | `wf:verify` (its `references/ui-evidence.md`) |
| Jenkinsfile or Jenkins jobs | `wf:ci-jenkins` |
| Dockerfile, compose, deploy settings | `wf:deploy-vps` |
| Repo setup | `wf:repo-setup` |

Reviews, re-checks and Product QA get the skills of the work they check.

## Leads

TARS starts each Lead as a runner session per `wf:tars` Launch (model, effort and brief); helper roles keep their own targets in `wf:lead` Roles.

## Delegates

Sessions hand off only to the native agents `wf:worker`, `wf:explorer`, `wf:reviewer` and `wf:product-qa`, always in the foreground with model and effort set; their frontmatter carries the role models and efforts. Search goes to `wf:explorer` with model `haiku`, effort `high` (its frontmatter); analysis that needs judgment (spec audits, file sweeps) goes to `wf:explorer` with model `sonnet`, effort `high`. No agent teams. Pass screenshots as file paths.

## Lead diff reading

After a worker, read `git status`, `git diff --stat`, unstaged `git diff`, `git diff --cached` and new untracked files. Before committing, also read `git diff <base SHA>...HEAD` using the base resolved under `wf:review`'s identity rule. Exclude `pnpm-lock.yaml` and `*.snap` from diff reads: `-- . ':!pnpm-lock.yaml' ':!*.snap'`.
