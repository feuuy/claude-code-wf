# GitHub writing

Everything the workflow puts on GitHub (PR titles and bodies, commit messages, issues, labels, release notes) reads like a careful team wrote it for the people who use and maintain the project. A reader who never saw the plan, the slice list or the session must follow it. `hooks/git-guard.sh` blocks the worst tells before `gh pr|issue|release create|edit` runs (see Check).

## Titles

- Pull requests and commits: `type(area): imperative summary`. Types: `feat`, `fix`, `docs`, `chore`, `refactor`, `perf`, `test`, `build`, `ci`. Area is a word the users or maintainers know (`chat`, `settings`, `auth`, `registry`), never a slice ID. Drop the scope when none fits.
- Say what the change does for people, in plain English, imperative mood, no trailing period: `fix(chat): keep the last message in view while the keyboard is open`, not `S12: smoke-pass fixes`.
- Up to 72 characters; the guard blocks over 80. Details go in the body.
- Issues and release titles carry no type prefix. An issue title names the problem or the task: `Approval sheet does not open from a notification`. A release title is `v<version>`.
- Never in a title: slice or plan IDs (`S4`, `F2`, `H4`, `(S10)`), `WF-STATUS`, "carried", "deviation", "follow-ups from", "checks", reviewer or round words.

## Pull request body

Short: what a reviewer needs, in about 5 to 25 lines.

```
## What changed
<one paragraph or 2–4 bullets, in terms of behaviour>

## Why
<the problem, the user need, or the issue it closes (`Closes #12`)>

## How it was tested
<2–4 bullets: the commands or flows that show it works; what was not tested and why>

## Risks
<only for payments, auth, schema, dependencies, CI or deploy files; omit otherwise>

Size: Normal
```

- If the repo has a pull request template (`.github/pull_request_template.md` or `.github/PULL_REQUEST_TEMPLATE/`), fill that in instead and keep its headings. Put what the template does not ask for in a sentence, not a new section.
- Omit empty sections ("Risks: None", "No layout change").
- Testing says what was exercised, not a log: `Checks pass; tried reconnect on an emulator with the network cut`, not a pasted command, counts per suite, hashes, or review rounds. Name an unchecked area plainly.
- Link what a reader can open: issues, PRs, docs in the repo. Not `/tmp` or `~/.cache` paths, screenshot directories, plan files that are deleted after the feature, or session links.
- No AI sign-off in a PR body, comment or review: no `claude.ai/code/session_` link, no `Claude-Session:` trailer, no "Generated with Claude Code" line, whatever the runner asks for. `git-guard` (`gh`, `git commit`) and `pr-text-guard` (GitHub MCP tools) refuse them; drop the line and retry.
- Internal IDs (slice, plan, deviation numbers) may appear only in the last line, as `Size:` or `Refs:`. The size line is the one internal field a PR keeps.
- Not in a body: `WF-STATUS`, reviewer or QA round counts and verdicts, finding IDs (`UI-3`, `N-1`), "Deviations" or "carried gaps" sections, check dumps, long fenced command output. Keep that in the local handoff.
- Release prep PRs (`chore: release x.y.z`) say what ships in one line and link the notes.

## Commit messages

Same voice as a PR title: `type(area): imperative summary`, 72 characters or fewer. Add a body only when the why is not obvious: wrap near 72 columns and say why, not what. No slice IDs in the subject, no AI attribution, no `Co-authored-by` for tools. A squash merge uses the PR title.

## Issues

Write each as a normal bug or task report. One problem per issue.

- Bug: what happens, what should happen, steps to reproduce, where it was seen (app version, device, environment).
- Task or improvement: the goal, why it matters, what done looks like.
- A gap that stays open after a merge (unchecked flow, QA nit, review finding not fixed) becomes one issue per gap, in the same form. State the gap itself, not the slice it was found in: `Costly-model confirmation untested against a live webhook` with what was and was not checked. Never `S13 carried: …`, a status dump, or a mixed list.
- Link the PR that exposed it in a sentence (`Found while testing #32`).

## Labels

Small standard set, applied when the repo has it. Never create or rename labels as part of a task.

- One type label, from the title's type: `bug` (fix), `enhancement` (feat, perf), `documentation` (docs), `chore` (chore, refactor, test, build, ci).
- One area label `area:<name>` when the repo has labels with that prefix, matched to the title's scope.
- `scripts/wf-labels.sh <owner/repo> "<title>"` prints the `--label` flags for the labels that exist in the repo (read-only; prints nothing when none match). Use it: `gh pr create ... $(wf-labels <owner/repo> "<title>")`; same for `gh issue create` (pass the issue's type as `bug` or `enhancement` first: `wf-labels <owner/repo> --type bug "<title>"`).
- No `carried`, status or process labels.

## Releases

Release title `v<version>`. Notes open with one plain sentence saying what is new, then `### Added`, `### Changed`, `### Fixed` (omit empty ones), each bullet naming the feature and what a person can now do. User-facing only: no PR numbers as the only content, slice IDs, internal refactors, secrets or local paths. The registry's release notes are the model. Where a changelog exists, the notes match it.

## Check

`hooks/git-guard.sh` runs `hooks/gh-text.sh` on the title and body of `gh pr|issue|release create|edit` (`--title`, `--body`, `--body-file`, `--notes`, `--notes-file`) and on the subject and body of `git commit -m`. It blocks, naming the rule, when it finds:

- in a title: a slice ID at the start (`S12: …`, `F2 follow-ups …`) or in parentheses at the end (`(S10)`), "slice S4", process phrases (carried gaps, deviations carried, follow-ups from review, `WF-STATUS:`), or more than 80 characters. Names like S3, H1 or F5 inside a title are fine;
- in a body: a pasted `WF-STATUS:` block, "carried gaps" or "deviations" wording, reviewer or QA round logs (`Opus review`, `review round 2`, `Product QA`, `UI-3`), "slice S4", and local scratch paths (`/tmp/`, `~/.cache/…`; a path in backticks is fine);
- in a PR body only: a fenced block over 15 lines, five or more consecutive pass/fail lines, or more than 100 lines or 5,000 characters.

A last line starting `Size:` or `Refs:` is exempt. Text built with `$(...)` or a heredoc on the command line is not read, so write the body to a file and pass `--body-file`. Comments and reviews (`gh pr comment`, `gh pr review`) are not checked; write them in the same voice. Fix the text and rerun; there is no waiver.
