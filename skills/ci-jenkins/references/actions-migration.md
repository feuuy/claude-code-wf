# Moving CI off GitHub Actions

When a repo you touch runs CI (checks, tests, builds, lint) in `.github/workflows/`:

- Do not extend it, even for a one-line change; do not fix it except to unblock a merge the operator needs now.
- Propose the migration to the operator as its own `chore:` slice, outside the current slice: which workflows are CI, which are CD (release publishing, deploys) and stay, and the Jenkins contexts that replace each required check.
- Once approved: add the `Jenkinsfile` per `wf:ci-jenkins`, have the operator create the multibranch job, and confirm `ci/quality` (plus `ci/e2e` when it applies) passes on the PR head.
- In the same PR, delete the CI workflows. If a ruleset requires the old Actions checks, show the change to required checks and get confirmation before applying it (`wf:repo-setup`).
- Leave release-publishing workflows unless the operator asks to move them.
