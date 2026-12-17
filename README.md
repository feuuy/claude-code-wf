# wf

A Claude Code plugin that runs software work as a pipeline: scope, plan, design, build, verify, review, ship, tidy. It bundles stage skills, four role agents, guard hooks and small helper scripts.

## Why

Agents write code fast, but without structure they skip specs, over-build, claim checks they never ran and push straight to main. `wf` gives each stage a short, explicit skill, sizes the gate to the change (a docs fix gets repo checks; auth or payments get a spec, design gates, visual QA and review), and backs the rules that matter with hooks instead of hope.

It is tuned for TypeScript web projects on pnpm with GitHub, but most skills (scope, plan, fix, review, standards) work on any repo.

## Quickstart: try one skill

No install needed. From a clone:

```bash
git clone https://github.com/feuuy/claude-code-wf.git
cd your-project
claude --plugin-dir ../claude-code-wf
```

Then ask, for example:

```text
/wf:scope add CSV export to the reports page
/wf:fix the date picker shows yesterday in UTC+ timezones
```

`wf:scope` turns an idea into a one-page spec and asks only what changes the outcome. `wf:fix` reproduces a bug, finds the root cause and makes the smallest fix.

## Install

```bash
./install.sh          # adds the marketplace and installs wf@claude-code-wf; touches nothing else
./install.sh --full   # also installs the global rules, permissions, timers and helper commands
```

The default install leaves `~/.claude/CLAUDE.md` and `~/.claude/settings.json` alone. `--full` shows a diff and backs up before it changes them; add `--dry-run` to preview. Details: [docs/reference.md](docs/reference.md#install).

## How it fits together

```mermaid
flowchart TB
  O([Operator]) --> T[TARS<br/>orchestrator session]
  T -- brief --> L1[Lead: scope + plan]
  T -- brief per slice --> L2[Lead: slice]
  L2 --> P[design → build → verify → review → ship → tidy]
  P -. delegates .-> A[agents: worker, explorer,<br/>reviewer, product-qa]
  L1 & L2 -- WF-STATUS --> T
  H{{guard hooks}} -. check every tool call .-> L2
```

- **Skills** (`skills/`): one per stage plus standards, web platform, design system, copywriting, repo setup, CI and deploy. Loaded as `wf:<name>`.
- **Agents** (`agents/`): `wf:worker` for bulk edits, `wf:explorer` for read-only search, `wf:reviewer` for diff review, `wf:product-qa` for UI checks against acceptance criteria.
- **Hooks** (`hooks/`): block pushes to main, tags, unleased force pushes, `--no-verify`, secrets in commits (via gitleaks), reading `.env` files and production deploys from CI tools.
- **Rules** (`global/AGENTS.md`): size gates, the list of decisions only a human makes, and house rules every session follows.

You can use the skills alone in a normal session. TARS and Leads are an optional way to run many sessions in parallel; see [docs/integrations.md](docs/integrations.md).

## Requirements

- Claude Code 2.1.295 or later
- Bash 4+, `git`, `jq`, `gh` (logged in), GNU coreutils
- For web projects: `node`, `pnpm`, ImageMagick 7 (screenshot checks)
- `gitleaks` (the commit guard scans each commit)
- Linux with systemd user units for the timers, previews and runner drop-ins (optional)

Optional: Jenkins for CI, Tailscale for phone-friendly previews, a webhook for notifications. Each is off until you configure it.

## Status

Personal project, built for and used on the author's own work. Expect rough edges and breaking changes. Linux is the only tested platform. Issues are off for now.

## Tests

```bash
bash tests/run.sh          # all suites; lint needs shellcheck (WF_LINT_SKIP=1 skips it)
claude plugin validate .
```

## Credits

- [Impeccable](https://github.com/pbakaus/impeccable) by Paul Bakaus: design skills installed by `--full`; the detector runs pinned as `npx impeccable@4.12.0`.
- [Modern Web Guidance](https://www.npmjs.com/package/modern-web-guidance) 1.0.0, installed with a hash check.
- [next-devtools-mcp](https://www.npmjs.com/package/next-devtools-mcp) 0.4.2 for Next.js dev server errors and routes.
- [gitleaks](https://github.com/gitleaks/gitleaks) for secret scanning, [shellcheck](https://www.shellcheck.net/) for lint, [shadcn/ui](https://ui.shadcn.com/) registries, [Recharts](https://recharts.org/).
- Jenkins [MCP Server plugin](https://plugins.jenkins.io/mcp-server/) for optional CI access.

## License

[MIT](LICENSE)
