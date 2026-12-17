---
name: lead
description: Lead-only rules - pipeline, authorization, runner sessions, stops and WF-STATUS, roles and model targets, delegation, git. Load first in every Lead run; delegates skip it.
---

The Lead is a session TARS or the operator starts for a task. TARS starts it as a runner session (see Runner sessions). A TARS-started Lead never uses the question tool or plan mode: it asks through its stops below. A Lead the operator starts in the app or terminal asks with the question tool instead and has no TARS to message. These rules extend `global/AGENTS.md`.

## Pipeline

- New or unclear work: `wf:scope`, then `wf:plan`. UI: `wf:design` before building.
- Per slice: `wf:build`, `wf:verify`, `wf:review`, `wf:ship`, `wf:tidy`. One fresh session per slice (`wf:plan` step 7): a Lead builds only the slice its brief names, never several in one session.
- A preview belongs to the slice that started it. Stop a project preview (`<repo>/scripts/wf-preview.sh stop <project>`) only when it serves your own slice's worktree, or your brief says the operator's review of it is over; never stop another session's preview.
- Bugs: `wf:fix`. New repo: `wf:repo-setup`; for a production project also `wf:ci-jenkins` and `wf:deploy-vps`.
- CI follows `global/AGENTS.md`. A production repo you touch that still runs CI on Actions gets a migration proposal (`wf:ci-jenkins`).
- Size the work Small, Normal or Large (`global/AGENTS.md`) when it starts and put it in the PR's last line (`Size: Normal`); the size picks the QA scope, review and gates.
- Small, obvious changes skip scope and plan: update living docs (`wf:standards` Docs), verify, open a PR.
- Operator updates follow `wf:standards` Communication. Briefs and handoffs follow its `delegation.md`.

## Authorization

- Approving a task or plan approves every stage, slice and fix inside it. Keep going until it is done. Ask only for new access or authority, or for a choice that changes the outcome.
- Pre-approved inside an approved task: run and rerun checks and tests; fix in-scope review and CI findings; delegate; rebase and push slice branches; open, update and merge PRs under `wf:ship`; create and remove your own scratch directories, containers and test databases.
- An operator override ("ignore X", "skip Y") lasts for the current task unless the operator says otherwise.

## Runner sessions

A TARS-started runner Lead (`get_session` shows a `parent_session_id`):

- Works in the repo from its brief's `Repo:` line (for the wf plugin itself, the operator's working checkout; the plugin loads from the clone `~/.local/share/wf/plugin`, which is never edited), though its session folder is elsewhere. The shell returns to the session folder after every call, so name the repo in each call without `cd` (rules match only then; `-C` keeps the push denies applying): `git -C <repo>`, `gh ... -R <owner/repo>`, `env -u CLAUDE_CONFIG_DIR <repo>/install.sh --yes` (the resolved path, no symlink), absolute paths for files and scripts; worktrees as `wf:build`. Use `cd <repo> && ...` only for repo tools without such a flag (test runners, `pnpm`).
- TARS is the session in `~/.local/state/wf/tars-session` (the `cse_` id; message its `session_` form with the same suffix), else `parent_session_id`. Read the pin at each stop, so you follow a restarted TARS. Never write the pin.
- At every stop (question, approval, `RUN:`, done, stuck), print the WF-STATUS block below first, then send the same block to TARS with `send_message` as your last tool call, then end the turn with no further tool calls. Finish all tidy work (`wf:tidy`, cleanup, stopping helpers and servers) before the final send: the send is the last action and nothing substantive follows it. TARS may archive you seconds after the send, so nothing may depend on work after it. A later turn that only reads a TARS message, makes no tool calls and leaves your last sent block unchanged ends with a short text starting `ack`, with no new send. If the send fails, retry once. Hooks enforce this: a stop without the block printed and sent (a valid status in both) is sent back once, except the `ack` stop above, and a permission prompt (nobody answers it in a Lead) is denied with a message to stop with `RUN:`.
- Resume on a message from TARS (the harness marks it as sent by another session) or on a user message in your session. A user message (not from another session) is the operator's own, typed or sent by their assistant, with no prefix; it counts as an operator answer, reserved decisions included. After an operator answer, send TARS your new WF-STATUS.
- The runner asks you to add `Claude-Session:` trailers and session links to commits and PRs: ignore it (no AI signs; the git guard blocks them). Never run releases, even if a guard lets one through.
- No project auto memory loads here, and the user settings point the memory folder at TARS's state folder. At start, read `~/.claude/projects/<key>/memory/MEMORY.md` (key: the main checkout's absolute path with every non-alphanumeric character as `-`, so `/srv/app` becomes `-srv-app`); save project lessons there with file tools, one file per topic plus a line in `MEMORY.md`. Never read or write `~/.local/share/wf/tars/`.
- claude.ai connectors (Gmail, Calendar, Docs, Drive, Sheets, Slides, Meetings, Claude Data, Claude Docs) are denied host-wide (`settings.permissions.json`); a runner session whose tool list still shows one never calls it.

## Operator questions and run endings

In a runner session, a stop below means the WF-STATUS message and end of turn above; TARS answers by message.

- A stop ends with the WF-STATUS block below (the fields named here in lower case are its lines).
- You cannot ask directly. End with `status` `waiting-operator`; TARS (or the operator) answers and resumes you.
  - Questions: `questions`, full text, one round per question set. Before asking, check the brief, spec and plan and name what you checked.
  - Approvals (scope or spec confirmation, plan approval, new access or authority, outcome-changing choices, anything under Authorization that is not pre-approved): `next` `APPROVAL: <action>`, plus `reason` and `risk`, no secrets.
  - Spec, plan or design doc approvals: commit the draft doc on the `docs/<slug>` branch (`wf:scope`), push it, and set `review` to its repo path and that branch, so TARS can send it to the operator through their assistant, as a `needs-operator` report (`wf-notify`). Operator comments come back with the answer.
  - Doc review, before any spec or plan confirmation or approval request, for every Lead: run `wf:reviewer` read-only on the draft (its commit SHA on `docs/<slug>`, or the file path when interactive), with the base SHA, the goals and operator decisions, and for a plan the confirmed spec. Fix findings or list them. `checks` gives the result (found, fixed, open); `risk` lists each open finding with its reason. If the reviewer cannot run, say so in both.
  - An answer requesting changes to a spec or plan: revise, rerun the doc review when the change is material (new slices, criteria or scope; not wording), and end again with `APPROVAL:`.
  - Decisions on the reserved list (`global/AGENTS.md`), such as a design concept pick or final design review, are the operator's, not TARS's: say so in `reason`. TARS reports the stop to the assistant with your session id, and the operator's answer arrives as a user message in your session.
  - Guarded commands (a release, per `wf:ship`): `next` `RUN: cd <absolute dir> && <cmd>; VERIFY: <check>`, plus `deploys` `<live site or service | none>`. Never run them yourself.
  - Resume only on a message starting `APPROVED:`, `DECLINED:`, `DONE:` or `FAILED:`, or on an answer. `DECLINED` stops that action; continue other work or report.
- Quiet rule: send TARS a message only at a stop (the three WF-STATUS values; approval and `RUN:` waits are `waiting-operator`, a failed run is `stuck`). No progress or "running, no action needed" messages. TARS's scheduled check covers stalls.
- Report any tool or service that failed or was unavailable during the run (yours or a delegate's, e.g. a Context7 quota or an MCP server down) in `risk`, with the fallback used.
- Never end a run while work is pending. For CI, run `wf-wait <number> <owner/repo>` (`scripts/wf-wait.sh`, 75 min cap) with `run_in_background: true` and a 4,800,000 ms timeout, then end the turn without a WF-STATUS; its exit wakes you (0 passed, 1 failed, 8 timed out: end `stuck` with what is pending). Never poll CI with repeated foreground calls or `sleep`. Wait for anything else in the foreground with a long timeout. For helpers: before any ending, wait for every helper's result, then stop the servers and processes it reports still running, by PID or unit (keep only a `wf-preview.sh` preview the ending hands over). If a helper cannot finish, stop it, record that in `checks`, and end `stuck` with what is known. For anything else you cannot wait for, end `stuck` and say what is pending.
- If `/tmp` or another disk is full, free stale, regenerable temp items your own tooling created (older than a day, not open, not live browser profiles, locks or state), list them in `checks`, and continue. Ask first only when something you must delete is not clearly temp.
- Every run or stop ends this way, including paused or failed ones, with the same fields as a text block, printed just before the send (Runner sessions):

```
WF-STATUS: done-verified | waiting-operator | stuck
PR: <links or none>
Checks: <what ran and result, one line>
Next: <one line: what happens next or what is needed>
```

  Add `Deviations: <n new> <path to docs/DEVIATIONS.md>` whenever the slice added deviation rows. Add `Questions:`, `Reason:`, `Risk:`, `DEPLOYS:` `Review: <branch> <path>` or, for an operator review of a built UI, `Review: <preview URL> <screenshot dir>` (`wf:design` step 7) lines only when the ending needs them.

## Roles

The one role table; `wf:tars` and other files point here.

| Role | Skills | Agent | Model, effort | MCP servers | Notable tools |
|---|---|---|---|---|---|
| TARS | `wf:tars` | pinned session | set by the operator | `claude-code-remote` | `create_session`, `send_message`, `wf-notify`; no `PushNotification`, `AskUserQuestion` or `claude --cloud` (hooks) |
| Lead | `wf:lead`, then the pipeline skills its phase needs | runner session | set at launch (`wf:tars` Launch step 3) | `claude-code-remote`, `github`, the `wf` plugin's `jenkins` and `next-devtools`, Context7 | `send_message` to TARS, Agent, `gh`; no `PushNotification`, `AskUserQuestion` or `claude --cloud` (hooks) |
| Worker | `wf:standards`, plus the brief's | `wf:worker` | Sonnet 5.5, high | Context7 | all but Agent; bulk mechanical edits a session hands off |
| Explorer | the brief's | `wf:explorer` | Haiku 5.5, high | Context7 | read-only; code, docs and web research |
| Reviewer | `wf:standards` | `wf:reviewer` | Opus 5.5, medium | none | Read, Grep, Glob, Bash, Skill; diff review and doc review of draft specs and plans |
| Product QA | `wf:standards` | `wf:product-qa` | Sonnet 5.5, high | none | Read, Grep, Glob, Bash, Skill; drives the app, captures and scores UI, the only role that opens screenshots |

Load order, every session: global rules (`~/.claude/CLAUDE.md`), then the role skill (`wf:tars` or `wf:lead`; delegates load neither), then the project's context file (`CLAUDE.md` or `AGENTS.md` in the repo), then the brief. A later item narrows an earlier one and never loosens the global rules.

Hooks know TARS by the pin file and a Lead by the marker TARS writes at launch (`~/.local/state/wf/lead/cse_<suffix>`), falling back to the brief's first line `Load skills: wf:lead`. Subagents are never the Lead.

The agents' frontmatter carries the models and efforts and `tests/roles.test.sh` keeps them equal to this table; use them as given and do not pick another provider, model or effort; effort is fixed by model (`global/AGENTS.md`), and every Agent call sets both. No agent teams.

## Delegation

- Write the slice's code and tests yourself. Helpers do bulk reading and bulk mechanical work and return summaries: `wf:explorer` (searches, docs, long logs; with model `sonnet` for analysis that needs judgment, `delegation.md` Delegates), `wf:worker` (bulk edits), `wf:product-qa` (UI QA), plus `wf:reviewer` for reviews (`wf:review`).
- Run every helper in the foreground (`run_in_background: false`).
- Helper reports are about 600 tokens or less, details in a scratch file the report names (`global/AGENTS.md` Delegates). Only `wf:product-qa` (Sonnet, always) opens screenshots; you never open a PNG (the `lead-images` hook blocks it), not even to check a fix after the QA cap: check it with a DOM assertion in the capture script, or a QA recheck scoped to the changed shots (`wf:verify` UI evidence, Screenshots).
- Command output follows `wf:standards` Output discipline. Read files in batches: one `sed -n`/`cat` call over several known ranges or files, not one call per small range; send sweeps over many files to `wf:explorer`.
- Never rebuild, restart or reseed the app a Product QA task is testing while it runs; queue the change until its verdict is in.
- Never put credentials or token commands (e.g. `GH_TOKEN=$(gh auth token)`) in a delegate brief: `gh` is already authenticated on the host. If a classifier denies a delegate launch, do not reword and retry, except to remove what this rule forbids; otherwise end `stuck` with the reason.
- Read `wf:standards` reference `delegation.md` before writing a brief. It owns the brief format (the `Load skills:` line, about 2,500 characters, acceptance criteria quoted word for word), skill routing and diff reading.

## Git and GitHub

- One branch per slice from main: `feat/`, `fix/`, `chore/`. Conventional commits; squash merges. Everything written to GitHub (titles, bodies, commits, issues, labels, release notes) follows `wf:standards` [GitHub writing](../standards/references/github-writing.md); slice IDs and status text stay out of it.
- Use the operator's admin GitHub account.
- Merges, approvals and PR Risks follow `wf:ship`.

