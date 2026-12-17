---
name: ci-jenkins
description: Create or update a Jenkinsfile or Jenkins job and explain Jenkins setup. Use for any CI setup or change, and to move CI off GitHub Actions.
---

CI runs on our Jenkins only, and only for projects going to production: web apps and marketing websites. Those repos, new or existing, get a `Jenkinsfile` plus a Jenkins multibranch job. Other repos (tools, libraries, internal scripts) get no CI. Never add or extend `.github/workflows/` for CI (checks, tests, builds, lint). A production repo that still runs CI on Actions gets a migration proposal per [actions-migration.md](references/actions-migration.md). Release-publishing workflows (e.g. a desktop release) are CD: leave them unless the operator asks.

For maintenance, reuse the established job and pipeline; follow only steps needed for the assigned change. Keep applicable status-publishing, verification and approval gates.

1. Have the explorer check typecheck, lint, tests, build and format scripts, `packageManager`, `.nvmrc`/`engines`; propose missing scripts, never stub.
2. For initial setup, have the operator create a Multibranch Pipeline pointing at the repo before the first CI wait:
   - GitHub branch source with PR discovery; Docker-capable agent.
   - Tag discovery plus Basic Branch Build Strategies: regular-branch, change-request and tag strategies. Adding any strategy disables defaults; see [plugin docs](https://plugins.jenkins.io/basic-branch-build-strategies/).
   - `<jenkins>/github-webhook/` for PR/push events, plus "Periodically if not otherwise run" scan at 5 minutes so a missed webhook never leaves a new PR unbuilt.
   - Jenkins-only credentials, including configured GitHub status publishing.
3. Write Jenkinsfile changes and fixes matching current per-repo pipelines, without shared-library wrappers:
   - Top-level `agent none`; only stages selected by the classifier use the Docker-capable `agent { label 'docker' }`, pinned Node containers and disposable sidecars.
   - Checks/E2E: frozen-lockfile installs, stage timeouts, build-owned sidecars and cleanup.
   - pnpm installs use a persistent per-agent store (`--store-dir` on a named volume or agent cache directory, never removed by the build) and their own 20-minute timeout, so a stalled install fails fast instead of at the pipeline limit.
   - Publish `ci/quality` and, when E2E applies, `ci/e2e` on discovered PR head SHA (branch builds: checked-out SHA), including failures/aborts.
   - Record PR head and tested checkout SHAs, even for synthetic merge checkouts.
   - Cache only measured slow steps; invalidate caches by lockfile/tool versions.
   - Reuse Quality build for E2E where possible.
   - Repos with UI: the Quality stage also runs the `wf:standards` anti-slop detector on the UI source; any non-zero exit fails it.
   - Classify on a light agent before allocating Docker agents; skip docs-only PR checks and publish required statuses per [classifier.md](references/classifier.md). Main and tag builds always run in full.
   - Recommend `disableConcurrentBuilds(abortPrevious: true)` for PRs. It serializes only one Pipeline, so different tag jobs still overlap. Require the Lockable Resources plugin and one shared [lock](https://www.jenkins.io/doc/pipeline/steps/lockable-resources/) per VPS/app, e.g. `lock(resource: 'vps-app-deploy') { ... }`, with the same resource name across all tag jobs. Hold it from recording the last-good release through migrations, deploy, bounded watch and any rollback; queue releases without aborting the active deploy.
4. Ship CI as its own slice: commit, then `wf:verify`, `wf:review` when the size has one (`global/AGENTS.md`), `wf:ship`.
   - Until job/status publishing exist, keep the first PR open without waiting; report setup pending, never merge with missing checks.
   - Once configured, run `wf-jenkins scan <job>` so the first PR builds; apply `wf:ship`'s wait path and Jenkins main checks.
5. Inspect builds and bounded logs, scan, rebuild PR jobs and wait per `wf:ship`'s Jenkins reference: reads through the MCP, writes through `wf-jenkins`; no session sets `DEPLOY_PRODUCTION` or rebuilds a main or tag job.
