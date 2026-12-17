---
name: standards
description: Code, test, review and docs standards for the wf workflow; UI rules and the anti-slop checklist in references/ui.md, web platform items in references/web.md, GitHub titles, bodies, labels and release notes in references/github-writing.md. Load when writing or reviewing code, UI, tests or docs.
user-invocable: false
---

# Standards

For TypeScript web projects on pnpm with Prettier. Where a repo differs, match it and report the difference.

For briefs, delegates and lead diff reading, see [delegation.md](references/delegation.md).

## Communication

- Add rationale, evidence and the next action only when needed.
- Say what is done, what is left and what you need. Send an update when something changes, not to repeat an unchanged status.
- Use a table or chart when it clarifies a comparison.
- No process jargon in operator updates (receipt, candidate, revalidation, round counts, internal IDs).
- Leads still stop with their WF-STATUS ending (`wf:lead`).

## Code

- Strict TypeScript; justify any `any` in a comment. Small modules, explicit imports; barrels only where established.
- Validate at boundaries (user input, external APIs, webhooks, imports); trust typed internals and skip checks the types guarantee. Handle boundary errors; fail loudly internally; no blanket try/catch.
- DRY on the third occurrence. An abstraction needs two concrete call sites today; no single-implementation interfaces.
- Boring, obvious code; meaningful names; single-purpose functions. Stay within the slice; report unrelated problems instead of fixing them.
- Comment why, never what. No commented-out or dead code, unused exports, or speculative config, flags or extension points.
- Judge reuse candidates by fit, maintenance, security and licensing. Before custom code, briefly record why no option fits.
- When the operator corrects the same mistake twice, prevent it with a guard, script or test where one can; else a skill rule.
- Justify every new dependency in the PR. Link every TODO to an issue. Titles, bodies, commits, issues, labels and release notes follow [GitHub writing](references/github-writing.md).
- CI follows `global/AGENTS.md` (`wf:ci-jenkins`). Release-publishing workflows are CD and stay unless the operator asks.

## UI and Web platform

UI rules, motion and the anti-slop checklist live in [ui.md](references/ui.md); load it for any UI work (references to `wf:standards` UI, Motion or Anti-slop checklist point there). Web platform items live in [web.md](references/web.md); load it when a web change touches pages, forms, images, dates or server headers.
GitHub text (PR and issue titles and bodies, commits, labels, release notes) lives in [github-writing.md](references/github-writing.md); load it before writing any of them.

## Output discipline

For every session and delegate. Failures always show their full error text.

- `git diff`: run `--stat` first, then scoped paths only; a review or pre-commit read that a rule says is the full diff stays full.
- Tests: run quiet and print only failures plus the tail (`| tail -n 60`), or write the full log to a scratch file and show its tail.
- Builds and installs: tail only.
- Read files with Read and offset/limit for the needed range; no `cat -n` or long `sed -n` of whole files.
- Never paste an output over about 10k characters into context: write it to a file and grep it.

## Tests (risk-based)

- Add automated tests only for sensitive behavior: money/payments, auth and access, security/privacy, data integrity (imports, exports, migrations, sync, idempotency), or failures that can cause material harm. This limit includes regressions and E2E tests. Maintain existing tests when intended behavior changes.
- Keep the smallest useful set: fast, behavior-named tests for the main path and credible failures. No coverage targets, exhaustive variants, mocks-only tests, large snapshots, or tests of private functions or implementation details.
- Skip new tests for low-impact logic, presentational components, thin wrappers, framework behavior, getters and type-proven behavior. Use existing checks and focused manual verification instead.

## Review severity

- **blocker**: realistic wrong behavior, data loss, leaked secrets, security holes, failing checks, unmet acceptance criteria.
- **should-fix**: a likely defect, or a break of a written repo rule, worth fixing now.
- **nit**: optional.
- Duplication, naming and style findings are nits unless they cause a defect or break a written rule.
- Judge against the brief's or code's threat model. Report edge gaps with their likelihood.

## Docs

Living docs describe the product as it is now. Edit them in place; never append per-slice notes, dated history or "superseded" sections. Create each only when first needed:

- `README.md`: purpose, run, scripts, env, architecture diagram, deploy; link longer runbooks in `docs/` instead of inlining them; no empty sections.
- `docs/product.md`: users, shipped features, non-goals, external constraints (platform policies, pricing limits).
- `CONTEXT.md`: domain glossary, where the repo keeps one.
- `docs/design.md`: design reference only: principles, tokens, components, layout shell, motion, state rules, materials (source and license), QA seed command.
- `docs/design/<slug>/`: the current design's `README.md` (concept, references, `Visuals`, `Registry candidates (for review)`; for a provided design also its source and renders, artboard widths and evidence matrix), `discovery.md` (registry map, feature map, brand, audience, principles, research), `references/` and `concept/` (approved moodboard and key screens, the screens as PNGs under the capture naming). `docs/DEVIATIONS.md`: departures from the stills and their status (`wf:verify` UI evidence, Deviations). QA renders are not committed. A redesign deletes the directory it replaces.
- `docs/copy.md`, where copy lives outside code: voice rules, glossary, current page copy.

Feature docs (`docs/specs/<slug>.md`, `docs/plans/<slug>.md`) exist only while their feature is in flight; its last slice folds durable content into living docs and deletes them. Git history is the archive: no `docs/archive/`, no status or phase docs (progress comes from open plans and PRs; track operator-blocked work in issues).

- Every PR, including small ones that skip scope/plan, updates each living doc it makes false, plus `.env.example` (new variables without values) and diagrams. Use Mermaid markdown for diagrams.
- A replacement spec, plan or design rewrites or deletes what it replaces in the same PR; never keep two current versions. Aliases for renamed tokens or terms need a removal slice in the plan.
- Reference only committed paths or stable URLs, never `/tmp` or other local-only paths.
