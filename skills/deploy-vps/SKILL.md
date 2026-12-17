---
name: deploy-vps
description: Generate and maintain the Docker image, compose file and VPS deploy settings, with release-tag deploys, expand/contract migrations and rollback. Use when a repo needs deployment or its deploy changes.
---

For maintenance, follow only steps needed for the assigned change; reuse the established architecture, settings and monitoring. Keep applicable migration, rollback, secret and release-tag gates below. Initial setup follows the full sequence.

1. Ask about unknown host, domain, TLS, reverse proxy, downtime tolerance, staging versus production only, and VPS env-file locations. Have the explorer inspect current setup and base-image versions.
2. Implement the deployment: `Dockerfile`: multi-stage, pinned base, non-root, real-endpoint `HEALTHCHECK`; `.dockerignore`: `.env*`, `node_modules`, caches, `.git`; `compose.yaml`: GHCR commit-SHA image via variable, VPS `env_file`, restart policy, healthcheck. Add secret-free Jenkinsfile deploy settings (image/host/compose path) and a short README "Release and rollback" section.
3. Keep secrets in VPS/Jenkins credentials, never git/images. Use expand/contract migrations so the previous image works against the new schema; defer drops/renames/tighter constraints to later releases. When the schema changes, rehearse migration and rollback on a database copy/staging before production use. Record critical smoke flows, rollback triggers (failed health or smoke, error spike with threshold), existing monitoring to check, and a bounded operator watch duration in the README.
4. Implement release-pipeline behavior: main merges build/push SHA-tagged GHCR images. Before each deploy, record the running last-good image digest/tag and deployment config (secret references only). Resolve each pushed release tag to its commit SHA; use that SHA's image for logged migrations in a one-off container and deployment. Before switching traffic, abort on migration failure and keep the old release. Run `docker compose up -d --wait --wait-timeout <seconds>` with a finite timeout per [Compose docs](https://docs.docker.com/reference/cli/docker/compose/up/); a missing image, failed pull or timeout stops the deploy. Only after success, smoke-check critical flows. Default to short restart gap; use two proxy-fronted containers swapped after health only if zero downtime is required.
5. Use existing health/error monitoring and have the operator watch it and check smoke flows for the recorded duration. On rollback triggers, restore the recorded last-good image and config against the compatible schema; reconfirm health and critical flows.

Steps 4–5 describe release-pipeline behavior and the operator watch. Production releases happen only after this slice ships and TARS for the operator (the operator for a live site or service) pushes a release tag or approves the exact release command (`wf:ship` release).

Then `wf:verify`, `wf:review` when the size has one (`global/AGENTS.md`), `wf:ship`.
