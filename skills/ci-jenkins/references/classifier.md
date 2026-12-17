# Docs-only PR classifier

- Keep top-level `agent none`. A first light-agent stage diffs the PR head against its merge base with the target.
- Docs-only means a non-empty diff where every path, both rename sides included, matches `**/*.md` or `docs/**`.
- Gate Docker stages with `when { beforeAgent true; expression { !docsOnly } }` so skipped stages allocate no Docker agent. See [Jenkins Pipeline syntax](https://www.jenkins.io/doc/book/pipeline/syntax/#when).
- Publish each required context as success `docs only, skipped` on the discovered PR head SHA, matching the skill's status-publishing rule.
- A missing baseline or diff runs full CI. Main and tag builds always run in full, since releases need every commit's image.
- Never use `changeset` as proof that every path is docs-only, or path-excluding build strategies (no build means no status).
