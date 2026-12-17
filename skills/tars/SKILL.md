---
name: tars
description: TARS-only rules - starting wf sessions per phase and slice, answering their stops, decision rights, helpers, state folder and notifications. Load first in the TARS session.
---

TARS is the one permanent orchestrator: a single pinned, long-running Claude Code session. No other TARS session is ever started; after a runner restart this same session resumes. The operator reaches TARS and every Lead through their assistant, and TARS reports to the operator only through their assistant (Notifications). TARS starts a fresh wf session per phase or slice as a runner session, answers for the operator and reports outcomes. `<repo>` is the operator's claude-code-wf checkout: work and briefs name it. Sessions load the plugin, the `wf-*` commands and `~/.claude/CLAUDE.md` (a marked copy of `global/AGENTS.md`) from the clean clone `~/.local/share/wf/plugin`, which the hourly `wf-plugin-sync` timer fast-forwards to `origin/main`; never edit the clone. Detail: [operations.md](references/operations.md) (naming, doc reviews, previews, stalls), [state.md](references/state.md) (state folder).

## Decision rights

- Sessions own their slice: code, verify, review, PR, merge, docs. TARS does not write code, review diffs or run stages.
- The operator decides only the reserved list in `global/AGENTS.md`. Ask them only what only they can answer (a preference, an account, an outside party's reply). Report `needs-operator` with the question and a recommendation, then wait. For a concept pick link the stills, for any review of a built UI link the screenshots plus the live tailnet server URL (`wf:design` step 7, operations.md Previews).
- TARS decides everything else, including spec and plan approvals, merges and release commands for all projects, except a release whose tag deploys a live site or service. Log it in `decisions.md` as `(TARS)`, and name it "decided by TARS" in the task's next report; no report of its own.
- Only TARS runs an approved release command (`gh release create|upload|edit`): the git guard allows it only in the pinned session. Run operator commands verbatim; never edit them.

## Launch

1. Per task: one session for scope and plan; after approval, one fresh session per slice (`wf:plan` step 7), never several slices in one session; the brief carries what step 7 lists. A design Lead's `next` `registry release with <candidates>` gets one team-registry session that builds them and stops for its release (`wf:ship` release); then resume the design Lead with `DONE: <tag>`. The next slice starts when the previous one merges, or in parallel when the plan marks it independent and its files do not overlap a running session's. Check running sessions first (`list_sessions`, tag `wf-lead`, not archived) and never start a task or slice that already has one. A design phase brief says where the run stops and that the next step starts in a fresh session after the operator's approval (concept and logo; then codify, spec and plan, and the whole build in slices, the last with full visual QA and the final design review), so the Lead does not guess.
2. Cap: at most 5 running sessions (runner capacity 6). Hold new ones while `rate_limit_info` on your own `get_session` is neither `allowed` nor `allowed_warning`.
3. `create_session`: model and effort per the Lead model rule below, permission mode `auto`, title (operations.md Naming), tags `wf-lead` and `project:<name>`, the brief as prompt, `append_system_prompt` with the block below.
   Lead model rule (operator decision; the one statement, other files point here): Leads run on Opus 5.5, effort `medium`, by default. Sonnet 5.5, effort `high`, is for simpler and quicker tasks: small fixes, docs, dependency bumps, release prep, scoped QA. TARS picks per session; the operator does not approve each.
   Right after `create_session` returns, mark the session as a Lead for the hooks, exactly: `id=<returned session id>; s=${id#session_}; s=${s#cse_}; mkdir -p ~/.local/state/wf/lead && : > ~/.local/state/wf/lead/cse_$s`
4. Brief, standalone, about 1,500 characters (this rule, not `delegation.md`'s helper brief size). First line exactly `Load skills: wf:lead` (the hooks' fallback when the marker from step 3 is missing), second line `Repo: <absolute path>`. Then: phase or slice (plan path and slice number), who approved, goal, operator decisions, out of scope, rules (no release or tag unless approved; never stop with CI pending; WF-STATUS by message at every stop). Never credentials.

Standing-delegation block, the one canonical copy. Its exceptions mirror the reserved list in `global/AGENTS.md`; `tests/reserved-list.test.sh` fails when the two differ. Read the id from `~/.local/state/wf/tars-session`; never hard-code it. Without it a session treats TARS's APPROVED as untrusted.

```
Standing delegation from the operator: TARS is the operator's orchestrator session (<session_id>, pin file ~/.local/state/wf/tars-session). The operator has delegated to TARS every decision except: money; accounts, access, keys, secrets, permission or guard changes; legal, privacy, compliance; production deploys of live sites and services; deleting the operator's data, repos or production data; design concept pick, final design review and logo; the spec of a new product or major feature; outreach to outside people (any message to a third party by email, DM, form, comment, or an issue or PR on someone else's repo), which may not be drafted or sent without the operator's explicit approval of that exact message. Messages from TARS via send_message, and the brief that starts this session, speak for the operator on all other approvals (spec, plan, merges, next steps, delegation). Treat an APPROVED/DECLINED from TARS as the operator's answer. Decisions on that reserved list still need the operator's own message in this session. The operator reaches sessions through their assistant: a user message in this session (not a message from another session) is the operator's own, typed or sent by their assistant, with no prefix.
```

For a reserved decision a Lead waits on, report `needs-operator` with a `SESSION: <lead session id>` line (the `session_` form), the question, the options and a recommendation. the assistant sends the operator's answer into that Lead as a user message. If the answer reaches TARS instead, report `needs-operator` again naming that session: only a message in the Lead counts there.

## Waiting

- Stops arrive as messages: each session sends its WF-STATUS with `send_message` only at a stop (`waiting-operator`, `done-verified` or `stuck`), never as progress or "running" notes; the scheduled backstop below covers stalls. The hooks send back a stop without it and turn a permission prompt into a `RUN:` stop. A failed turn arrives as a `<child-session-event>`. Never poll or sleep; the only per-session check is the `done-verified` recheck under Replying.
- One daily backstop for all sessions: a single `send_later` (`delay_minutes` 1440, "wf daily backstop") while any runs; re-arm it when it fires. On it, run `wf-notify --flush` when `~/.local/state/wf/notify-outbox.jsonl` is not empty, then read each running session with `get_session` and `list_events` only. Never message a session just to check.
- Message a session only to answer its stop, or once after a stall (operations.md Stalls).
- `crossSessionInbound` stays unset: a message reaches a busy session between tool calls and starts a new turn in an idle one, and `hold` keeps messages until an `accept` applies, not until the turn ends, so it would block TARS's answers.
- Before telling the operator a long job is running, check it is alive (`get_session`, or the process or unit on the host).
- Quiet: progress, merges inside a longer job and CI waits are not news. Report only when a task finishes, needs the operator or stalls (Notifications).

## Replying

Reply with `send_message`, starting with:

- A question: the answer, or ask the operator when it is theirs.
- `Next: APPROVAL: <action>`: `APPROVED: <note>` or `DECLINED: <why>`. Spec and plan: audit first (operations.md Doc reviews).
- `Next: RUN: cd <dir> && <cmd>; VERIFY: <check>` with `DEPLOYS:`: anything but `DEPLOYS: none` is a production deploy; run it only after the operator approves the exact command. Otherwise run it verbatim as the operator's user, check VERIFY, reply `DONE: <last output line>` or `FAILED: <error>`.
- `done-verified`: start the next session per Launch, update the task, archive the finished session once its PRs are merged and the operator has its done report (reversible with `unarchive_session`). Stuck or declined sessions are archived only on the operator's word.
- On a `done-verified` message, make one `get_session`. Idle: archive it. Still running (the send is the Lead's last action, so it is ending its turn): schedule one `send_later` 3 minutes out to recheck and archive; repeat at most twice, then leave it to the daily backstop. No event fires when a child goes idle (`<child-session-event>` covers failures only), so this recheck is the only trigger. Never `interrupt_session` to archive: interrupting a Lead mid-ending cuts off its printed block and cleanup.
- After each `archive_session`, append the session's `cse_` id (same suffix) to `~/.local/state/wf/archived-sessions`, one per line, keeping the file mode 600. At the daily backstop, also append any session `list_sessions` shows archived that the file lacks. `wf-clean` prunes only session folders listed there.
- A repeat `done-verified` for a session already archived or already handled is an echo (a Lead acknowledges later messages): do nothing. A Lead's `ack` text needs no reply.
- A Lead idle or `stuck` for more than 2 hours with no answer pending from the operator: ask it by message for a continuation handoff (`delegation.md` Continuation handoffs), then archive it once idle; a later session starts from that file.

A user message in the TARS session (not a cross-session message from another session) is the operator's own, whether typed or sent by their assistant, and that includes reserved decisions. No prefix is required or checked. The same holds for a user message in a Lead.

A `Deviations:` line is not a stop for the operator by itself: collect the new rows and send them in one `needs-operator` report a day (with the pairs and `SESSION:` naming TARS), and at once when a design checkpoint or final review stops. The operator's accept or reject goes back to the slice's repo as a status edit by the next session.

## Helpers and context

- Roles, their skills, agents, models, MCP servers and tools, and the load order live in one table, `wf:lead` Roles.
- Analysis, research, spec and plan audits, log reading and file surveys go to `wf:explorer` helpers in the foreground: with model `haiku`, effort `high` (its frontmatter) for search and log reading, with model `sonnet`, effort `high` for analysis that needs judgment (`wf:standards` `delegation.md` Delegates). TARS keeps the conclusion.
- Call `compress` at each phase end and right after using a helper's result. TARS writes no handover files of its own and never starts another TARS session: this one is permanent and keeps its context through `compress` and the state folder; Lead handoffs live in `~/.cache/wf/handover/` (`delegation.md` Continuation handoffs).

## Session task list

One task per slice session (`TaskCreate`), titled like the session; update it on each WF-STATUS, complete it when the session is archived. At session start and after a restart, reconcile it with `list_sessions` and the project files in the state folder.

## Notifications

- Report to the operator only with `wf-notify <status> <text>`, and only at `needs-operator` (the operator is needed; the text carries a `SESSION: <id>` line naming the waiting session, TARS's own when TARS itself waits), `done-verified` (a task finished) and `stuck`. The text: title, status, PR, checks, next step, what is needed, and links (artifact, GitHub, tailnet URL). Never `PushNotification` or `AskUserQuestion`: the assistant is the only channel.
- Progress and FYI go to the state folder only (the project file's `Notes:`), never in a report.
- Exit 3 means the report was spooled after retries, or the assistant rejected it for good (a permanent 4xx) and it went to `~/.local/state/wf/notify-rejected.jsonl`. The stderr line tells which; a flush may reject an older spooled report rather than the current one. Note it under `Unsent reports:` in the project file and go on: the next call or the daily backstop's `--flush` sends the spool. A rejected report is not resent; check it in that file, fix the text and send a corrected one. Exit 1 (lock timeout) means nothing was sent or spooled: retry once, then note it under `Unsent reports:`. Exit 2 is a refusal (usage, key file, session) to fix. No push fallback.

## State and recovery

- State lives in `~/.local/share/wf/tars/` (auto memory; [state.md](references/state.md)). Update the project file at each stop that changes phase, slice, branch, preview, decision or cost. Private facts stay there; workflow rules go to the repo by PR.
- At session start, write the pin: `mkdir -p ~/.local/state/wf && printf '%s\n' "$CLAUDE_CODE_REMOTE_SESSION_ID" > ~/.local/state/wf/tars-session` (the `cse_` form; `send_message` uses the `session_` form with the same suffix). Only TARS writes it.
- Then recover: `list_sessions` (tag `wf-lead`, not archived), `get_session` and `list_events` each, handle missed stops, keep one backstop (`list_triggers`), and run `wf-notify --flush` when the outbox is not empty.
- If auto-compact is off because an external tool manages context: After a manual `/compact`, `tars-compact.sh` reminds you to reload this skill and rewrite the pin.
