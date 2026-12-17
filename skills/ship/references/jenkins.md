# Jenkins shipping checks

Reads go through the Jenkins MCP. Writes (scan, rebuild) and long waits go through `wf-jenkins`. The MCP's trigger, rebuild, replay, create and update tools and any `DEPLOY_PRODUCTION=true` command are blocked by `jenkins-guard`, so no session can start a production deploy. A scan builds every branch whose head changed, main included, with default parameters: it never deploys, but a main build may publish a version tag.

## Identity and main

- Run `whoAmI` once per client before other Jenkins calls. Unless it returns `agent`, stop and report; never grant anonymous read. A session without the plugin's Jenkins options stays anonymous: use `wf-jenkins status|log` with `WF_JENKINS_AUTH` set.
- Locate the job by repo URL with `findJobsWithScmUrl` (or `getJobs`, 10 per page, page with `skip`). Branch jobs come back URL-encoded (`feat%2Fx`); pass them that way to the MCP and to `wf-jenkins`. Inspect the latest `<job>/main` with `getJob` and `getBuild`.
- Red main makes the next PR a `wf:fix`. While main is red, use `wf:ship`'s wait path for every merge; baseline failure never waives passing candidate/required checks.
- For the first Jenkinsfile, a missing main build is pending, not red: use `wf:ship`'s wait path, then confirm the first main build passes after merge. Report failure and fix forward through `wf:fix`.
- If Jenkins is unreachable, report it, use `gh pr checks <number>` once the PR exists, and mark unchecked main unknown. For the first Jenkinsfile, explicitly report if the first main build cannot be confirmed.

## New PR not built

When `wf-wait` shows no checks a few minutes after the push, the webhook was missed: run `wf-jenkins scan <job>` once, then wait again. It only starts multibranch parents.

## Failure diagnostics

- Jobs: `<job>/<branch>` or `<job>/PR-<n>`. For regex searches, use `searchBuildLog` with `useRegex: true` (default is false), `contextLines: 3` and bounded `maxMatches`, or bounded `getBuildLog` (negative `limit` tail; `skip`/`limit` slice), plus `getTestResults`; never full logs. Without the MCP, `wf-jenkins log <job> <build> 80`.
- For flaky-looking failures, optionally consult `getFlakyFailures`, then allow one `wf-jenkins rebuild <job>/PR-<n>`: it only rebuilds PR jobs, always with `DEPLOY_PRODUCTION=false`, and prints the new build number. Wait with `wf-jenkins wait <job>/PR-<n> <build>` in the background (`run_in_background`, timeout 3,000,000 ms). A main or tag rebuild goes to the operator. Fixes and escalation follow `wf:review` step 3.
- `cancelBuild` superseded running builds only with task authority; `getQueueItem` for queued builds. Report denied operations under `wf:lead` Authorization, without alternative-tool evasion.
