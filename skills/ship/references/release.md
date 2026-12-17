# Release

Agents never create or push tags; the only tag is the one the approved release command creates. Only TARS runs a release command: the guard allows `gh release create|upload|edit` only in the session named in the TARS pin file (`~/.local/state/wf/tars-session`), so Leads and their subagents cannot. The last slice of Large work, or a session TARS starts for a release, prepares; TARS approves (the operator, when it deploys a live site or service) one exact command, TARS runs it, the Lead verifies.

## Prepare

1. Ship the release PR (version bump, changelog) under `wf:ship` and record the merge SHA: `gh pr view <number> --json mergeCommit --jq .mergeCommit.oid`.
2. Write the notes to `~/.cache/wf/releases/<repo>-<version>.md`. Write user-facing changes only, with no secrets or local paths, as in `wf:standards` [GitHub writing](../../standards/references/github-writing.md#releases): title `v<version>`, one plain sentence, then Added, Changed and Fixed bullets.
3. Build the command, one line:

   ```
   gh release create v<version> --target <merge SHA> --title v<version> --notes-file ~/.cache/wf/releases/<repo>-<version>.md
   ```

   Add asset paths only when the repo publishes built files.
4. Hand the command to TARS: end the run `waiting-operator` with `next` `RUN: cd <repo checkout, absolute path> && <command>; VERIFY: <what you will verify>` and the required `deploys` `<the live site or service this release deploys | none>` (`wf:lead`). Do not run it yourself.

## What TARS does

TARS reads `DEPLOYS:`. Anything other than `none` is reserved for the operator (`global/AGENTS.md`) and goes to them for approval first; otherwise TARS decides. TARS then runs the `RUN:` command verbatim as the operator's user on the workflow host, in the TARS session. Then it resumes the Lead with `DONE: <last output line>`, or `FAILED: <error>`, or `DECLINED:`. TARS never edits the command. If the command must change, send a new `RUN:`.

## Verify

Resume on `DONE:`:

- Tag: `git ls-remote origin refs/tags/v<version> 'refs/tags/v<version>^{}'` shows the merge SHA (the `^{}` line for an annotated tag).
- Release: `gh release view v<version> --json tagName,name,body,assets,isDraft` shows the notes, the assets you expected, and `isDraft` false.
- Deploy: if a release tag starts a pipeline (`wf:deploy-vps`), check that the run started and passed on that tag. Report its health checks.

On `DECLINED:`, stop the release and report. Report each check in the ending's `checks`. On `FAILED:`, diagnose. If a fixed command is needed, send it as a new `RUN:`. Notes edits after publishing go the same way, with `gh release edit v<version> --notes-file <path>`.
