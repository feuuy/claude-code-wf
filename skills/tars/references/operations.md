# TARS operations

## Naming

Title `<Project> · <task> · <state>`. Project: a short fixed name (Shop, Blog, MyApp, Registry, Workflow; a new project gets one). Task: a few words naming the outcome, plus `S<n>` for a slice session. State only when the session is not working: `needs you`, `stuck`, `done`. Throwaway sessions start with `Test ·`. Update the state with `set_session_title` on each WF-STATUS.

## Doc reviews

- On a `Review: <branch> <path>` line, read the doc from the session's repo (the brief's `Repo:` line): `git -C <repo> fetch origin <branch>`, then `git -C <repo> show origin/<branch>:<path>`. Publish it with the Artifact tool as a private artifact and put the link in the report (`wf:tars` Notifications). One artifact per project and doc path: keep its URL in the project file and republish later rounds to it.
- Spec and plan check before approving: read the session's doc review (`Checks:`, `Risk:`) and the doc against the operator's goals. Run a second audit (a `wf:explorer` helper with model `sonnet`, effort `high`, in the foreground, over the doc, the files it would change and the goals) only when the doc review is missing or could not run, open findings remain, or the doc is a reserved item. Approve, or send the findings as an answer. Still publish the doc and name it "decided by TARS", with the link, in the task's next report. For a reserved item (new product or major feature spec), put the findings and a recommendation in a `needs-operator` report and wait.
- Before answering, read the artifact's comments (`ArtifactComments`) and pass them on with the reply.
- Design docs are the operator's to read: publish them the same way, and pass their comments to the session with the next reply.
- No Artifact tool (it needs a claude.ai login): send the GitHub link to the file on the branch and say so.

## Previews

- Concept and logo pick: publish the stills under `docs/design/<slug>/concept/` with the design README's `## Concept` as an Artifact, or send GitHub links to the images on the branch.
- Operator review of a built UI (final design review, or any UI change): the session's stop carries the screenshots (for the final design review every page at 390 and 1440, each theme) and a live preview URL (`wf:design` step 7). Link the screenshots, the tailnet URL and where the login is (`wf:verify` preview.md Handoff checklist; never the password itself) together in one `needs-operator` report; the assistant sends the operator's answer into the session. No server before a concept is approved.
- Forward the session's preview (`<repo>/scripts/wf-preview.sh check <project>`). Start one only when no session did: `scripts/wf-preview.sh start <project> <port> <dir> -- <command>` in `<repo>`, after a production build by default (Next: `pnpm build`, then `pnpm exec next start -H 127.0.0.1 -p <port>`); dev only for hot reload. Click a control and assert the change, then `check <project>`, before sending the URL. TTL: `WF_PREVIEW_TTL` (default 12h). `stop` removes the unit; restart with `start`.
- Reports carry text only: link concept stills and design review screenshots (an artifact, or GitHub links to the images on the branch), never bare folder paths. Previews stay tailnet URLs.
- Before sending a preview, open it at phone width for a quick look. That is not QA; the gate is the session's UI evidence at the size's scope (`global/AGENTS.md`).

## Stalls

A stall, found by the backstop or a `<child-session-event>`: idle or `status_bucket` `failed` with no WF-STATUS since your last reply, or working with no new event for 60 minutes. Skip a session waiting on CI. A usage-limit failure waits for `resetsAt` (one `send_later` for then). Otherwise send one message: "Your turn ended without a stop. Continue, and send your WF-STATUS at the next stop." (`interrupt_session` first if it is working). A second stall within 3 hours goes to the operator as a `stuck` report with the last `WF-STATUS:` line and the session id. A dead session (runner restart, failed start): start a new one with the same brief plus its last WF-STATUS, archive the old one, keep the task.

## Jenkins

TARS and Leads read Jenkins through the MCP and write through `wf-jenkins` (`wf:ship` Jenkins reference). A Lead stuck on a PR with no checks: tell it to run `wf-jenkins scan <job>`. Main and tag rebuilds and every `DEPLOY_PRODUCTION` run go to the operator as a `needs-operator` report; `jenkins-guard` blocks them in sessions, TARS included.

## Full disk

Free regenerable temp files your tooling created, then tell the session to continue. Never delete other sessions' files.
