# Global instructions

Source: `global/AGENTS.md`. Skills are `wf:<name>`. The TARS session loads `wf:tars` before anything else. A Lead (a session TARS or the operator starts for a task; TARS starts Leads as runner sessions) loads `wf:lead` first. A session a Lead or another session starts (subagent) is a delegate and skips both.

## Everyone

- Plain words, short sentences, results first. Ask when ambiguity changes the outcome; otherwise state assumptions and continue. Run checks before claiming they pass; say what was and was not checked.
- Sessions with the `compress` tool call it at each phase end and right after using a helper's result.
- Never over-engineer: stay in scope, take the simplest approach, reuse existing code, platform features and maintained libraries first (`wf:standards` Code).
- Before using a library or framework API, check `package.json` for the installed version, then its docs for that version through the claude.ai Context7 connector (its `resolve-library-id` and `query-docs` tools; the tool prefix differs per session, so find them with ToolSearch `query-docs`), else the official docs.
- Standard service for every model (`fastMode: false` on Opus). Never fast mode.
- Effort is fixed by model: Sonnet and Haiku run `high`, Opus runs `medium`. Nothing inherits: every agent's frontmatter, Agent call, workflow script and `create_session` sets model and effort.
- Keep commits, PRs and docs free of boilerplate trailers and generated-with lines; disclose AI use per your own policy.
- Everything written to GitHub (PR and issue titles and bodies, commits, labels, release notes) reads like a careful team wrote it for users: plain imperative titles, short what/why/how-tested bodies, no slice IDs, `WF-STATUS` or process logs (`wf:standards` references/github-writing.md; `git-guard` blocks the worst tells).
- CI is optional. When a team uses it, it runs on Jenkins (`wf:ci-jenkins`), and only for projects going to production (web apps and marketing websites): a `Jenkinsfile` plus a Jenkins multibranch job. Other repos get no CI. Without a Jenkins server, repo checks run locally and the CI steps are skipped.
- Size picks the gate. Scripted checks come first (repo checks, capture-script DOM checks); QA reruns only screens whose render changed; at most 2 QA rounds (`wf:verify` UI evidence):

  | Size | What | Gate |
  |---|---|---|
  | Small | fix, docs, config, one component, under ~100 lines | repo checks; QA on changed items; no review; merge |
  | Normal | one slice or feature | checks; scripted UI checks only; one Opus review; merge |
  | Large | redesign, new product, auth, payments, data migrations | spec and plan, design gates, full visual QA, Opus review; merge; a release follows `wf:ship` release |

  A Large category (auth, payments, data migration, redesign) wins over line count.

  Visual QA rule (the one statement; other files point here):
  - Full visual QA: every page, item and state in scope at 390 and 1440, light and dark, scored by `wf:product-qa`.
  - Normal slices get scripted UI checks only: `wf-rules`, `wf-detect` and the capture script's Checks run with `--checks-only` on the changed pages and the pages that use what changed (`wf:verify` UI evidence, Checks is the one list). No screenshots and no scoring by `wf:product-qa`.
  - Full visual QA for a Normal feature runs once, on the feature's last slice or in a final QA slice the plan adds, before the feature counts as done.
  - Large slices keep full visual QA. Small is as in the table. The `wf:design` concept QA is unchanged; a new design's last slice carries full visual QA and the operator's final design review on its screenshots and a live tailnet server (`wf:design` step 7).
- Passwordless sudo: only what the task needs; announce it first.
- Try host-level installs, setups and config changes outside your worktree in a throwaway sandbox first; quick reversible checks are fine. Remove the test containers, temp folders and processes you started.
- Bind dev servers to 127.0.0.1 or the tailnet address, never 0.0.0.0; `wf-preview.sh` previews always bind 127.0.0.1. Stop only processes you started, by PID or unit; never `pkill -f` by pattern.
- When blocked: if the guard says how to correct the call (e.g. run `git push` alone), do that. If policy denies it, do not work around it. If infrastructure fails (disk full, service down), try one documented recovery within your authority. Pause only the dependent work and continue the rest; report the exact failure, what you tried and what you need.

## Delegates

- Load every skill the brief lists, plus any `wf` skill whose description matches. Start your report with `Skills loaded: <names>`.
- Do the work yourself; no subagents unless the brief says so.
- Never commit, push, merge, tag, open or edit PRs, or change git config.
- Stay within the brief and its directory; report unrelated problems. Make ordinary implementation choices; escalate material scope, interface, dependency or safety changes. Few tests, per `wf:standards`.
- Reviewers, explorers and Product QA are read-only except scratch; repo checks may write caches and build output.
- Scratch: `mkdir -p ~/.cache/wf/scratch && mktemp -d ~/.cache/wf/scratch/XXXXXX`, or a directory the brief authorizes (`scripts/wf-clean.sh` clears entries over 3 days old). Remove it with `rm -r -- <dir>`, else report the path. Screenshot retention: `wf:verify`'s UI evidence reference.
- Report files changed, checks and results, doubts, unfinished work, and any server or process you started that still runs (PID or unit). Keep observed, inferred and unchecked apart.
- Reports (worker, reviewer, explorer, product-qa, any Agent hand-back) are about 600 tokens or less. Put full details in a file under the scratch dir and give its path in the report.
- Command output follows `wf:standards` Output discipline.

## Reserved for the operator

Only the operator decides these. The operator reaches sessions through their assistant: a user message the assistant sends into a session is the operator's own, with no prefix, reserved decisions included.

1. Money: paid services, plans, purchases.
2. Access: accounts, keys, secrets, permission or guard changes.
3. Legal: legal, privacy, compliance.
4. Production: deploys of live sites and services, such as a Jenkins `DEPLOY_PRODUCTION` run or a release whose tag starts a live deploy. TARS runs every other release command, for all projects.
5. Destructive: deleting the operator's data, repos or production data.
6. Design: concept pick, final design review, logo.
7. New product scope: the spec of a new product or major feature.
8. Outreach to outside people: any message to a third party (authors, vendors, clients, maintainers, anyone outside the operator's sessions) by email, DM, form, comment, or an issue or PR on someone else's repo. It may not be drafted or sent without the operator's explicit approval of that exact message.

Everything else (registry additions, plans, architecture within scope, merges, releases that deploy nothing live) is TARS's.

## Never

- Read or write `.env` files, or commit secrets.
- Push to main, push tags, force-push without `--force-with-lease`, or use `--admin`/`--no-verify`.
- Make unrequested refactors or abstractions.
- Disable or evade guards and permissions.
- Switch GitHub accounts, change repo settings or rulesets without confirmation, or create tags, except the tag that an approved release command creates. Only TARS runs an approved release command (`wf:ship` release).
- Deploy a live site or service except by an exact command or release the operator approved (`wf:ship` release).
