# wf reference

Detailed reference for what the plugin installs and how its parts behave. Start with the [README](../README.md).

## How it works

The operator talks to TARS, a pinned runner session (`wf:tars`). TARS starts one Lead runner session for scope and plan, then one per slice; each Lead follows `wf:lead` and the pipeline `wf:design` → `wf:scope` → `wf:plan` → `wf:build` → `wf:verify` → `wf:review` → `wf:ship` → `wf:tidy` (bugs: `wf:fix`). [global/AGENTS.md](../global/AGENTS.md) holds the rules every session loads, including the size gates and the reserved list. The skills are the source of truth; this README covers what is installed and how to install it.

## Contents

| Path | Purpose |
|---|---|
| [global/AGENTS.md](../global/AGENTS.md) | Rules for every session (Lead and delegates), copied to `~/.claude/CLAUDE.md` |
| [skills/](../skills/) | Skills, loaded as `wf:<name>` |
| [agents/](../agents/) | Role agents: `wf:worker`, `wf:explorer`, `wf:reviewer`, `wf:product-qa` |
| [hooks/](../hooks/) | Guards and formatting, wired in [hooks.json](../hooks/hooks.json) |
| [scripts/](../scripts/) | Screenshot QA prep (`wf-shots`), static UI rule check (`wf-rules`), Impeccable detector wrapper (`wf-detect`), CI waiter (`wf-wait`), Jenkins client (`wf-jenkins`), label picker (`wf-labels`), signed report to the assistant (`wf-notify`, TARS only), plugin clone sync (`wf-plugin-sync`), temp clean, previews, web guidance |
| [systemd/](../systemd/) | `wf-clean` (daily) and `wf-plugin-sync` (hourly) timer units and credential-free runner drop-in templates (`systemd/runner/*.conf.example`) |
| [.claude-plugin/plugin.json](../.claude-plugin/plugin.json) | Plugin manifest with the Jenkins and next-devtools (Next.js 16 dev server errors, routes, logs; pinned `next-devtools-mcp@0.4.2`) MCP servers |
| [settings.permissions.json](../settings.permissions.json) | Permissions, attribution and env merged into `~/.claude/settings.json` |

### Skills

| Group | Skills |
|---|---|
| Pipeline | `scope`, `plan`, `design`, `build`, `verify`, `review`, `ship`, `tidy`, `fix` |
| Standards and guidance | `standards`, `web-platform`, `design-system`, `copywriting` |
| Repo and CI setup | `repo-setup`, `ci-jenkins`, `deploy-vps` |
| Lead | `lead` (Lead-only rules, loaded first in every Lead run) |
| Operator | `tars` (how TARS runs and talks to Leads) |

### Hooks

- `git-guard.sh` (Bash): blocks risky git and `gh` commands, such as pushes to main, tags, force pushes without lease, `--admin`/`--no-verify` and account switches, and AI attribution (co-author trailers, generated-with lines, Claude session links) in commits and PRs, including their `-F`/`--file`/`--body-file`/`--notes-file` message files. `gh release create|upload|edit` is allowed only in the TARS session pinned in `~/.local/state/wf/tars-session`. It also scans each commit with `gitleaks`, and blocks `core.sshCommand` changes, `gh auth` except `status`, and `claude --cloud` (sending into another session) in TARS, Leads and their subagents.
- `pr-text-guard.sh` (GitHub MCP write tools: `create_pull_request`, `update_pull_request`, `add_issue_comment`, `update_issue_comment`, `issue_write`, `pull_request_review_write`, `add_comment_to_pending_review`, `add_reply_to_pull_request_comment`): refuses a title or body with the same AI attribution `git-guard` blocks for `gh` and commits, and says to drop the line.
- `secrets-guard.sh` (file tools and Bash): keeps `.env` files and Claude's `.credentials.json` out of context and unchanged; `.env.example` is allowed.
- `jenkins-guard.sh` (Jenkins MCP and Bash): blocks the MCP's replay, trigger, rebuild, create and update tools and any command setting `DEPLOY_PRODUCTION` to true. Scans and PR rebuilds go through `wf-jenkins` (`scripts/wf-jenkins.sh`), which only scans multibranch parents and rebuilds PR jobs with `DEPLOY_PRODUCTION=false`. A scan may build main with default parameters (no deploy).
- `lead-images.sh` (Read): blocks a Lead from opening images (PNG, JPEG, WebP, GIF, AVIF, BMP); subagents such as `wf:product-qa` and other sessions are not affected.
- `session-tools-guard.sh` (PushNotification, AskUserQuestion): denies both in TARS and Leads, which reach the operator through their assistant (`wf-notify`, or a Lead's `waiting-operator` stop); the operator's own sessions keep them.
- `agent-model.sh` (Agent): warns, never blocks, when a subagent launch sets no model and its type has none in wf frontmatter.
- `format.sh` (after edits): runs the repo's own Prettier when it has one.
- `tars-compact.sh` (session start after a manual `/compact`; auto-compact is off): in the pinned TARS session only, reminds it to reload `wf:tars` and rewrite the pin. Silent in other sessions.
- `comms-log.sh` (after `send_message` and `create_session`, and on each prompt): in the pinned TARS session only, appends every TARS<->Lead message to `~/.local/state/wf/comms.jsonl` (mode 600, one JSON line each: `ts`, `from`, `to`, `kind` `message`|`status`|`brief`, `text` cut at 4000 characters, `ok`), with token-like strings masked. It never blocks a call. Leads do not log, so nothing is written twice.
- `lead-stop.sh` (Stop), `lead-sent.sh` (after `send_message`) and `lead-permission.sh` (PermissionRequest): in a runner Lead only, a stop without the WF-STATUS block printed and sent to TARS is sent back once, and a permission prompt is denied with a message to stop with `Next: RUN:`. Silent elsewhere, so TARS and interactive sessions still prompt.

A Lead is a runner session with a marker TARS writes at launch (`~/.local/state/wf/lead/cse_<suffix>`) or, as fallback, a brief that starts `Load skills: wf:lead`; the pinned TARS and subagents never count (`wf:lead` Roles).

Guards catch mistakes, not deliberate evasion. Git checks cover simple literal commands, including worktree paths; wrappers, aliases and shell control flow are out of scope. Read-only roles rely on instructions and tool restrictions.

## Install

Requires Bash ≥4, Claude Code ≥2.1.295, `jq`, `git`, `gh`, `pnpm`, `node`, `gitleaks`, ImageMagick 7 (`magick`, for `wf-shots`) and GNU coreutils (`realpath -m`, `readlink -m`). Linux is the tested platform; the timers and runner drop-ins need systemd user units.

By default the installer only adds this repo as the `claude-code-wf` marketplace and installs `wf@claude-code-wf`. It leaves `~/.claude/CLAUDE.md`, `~/.claude/settings.json`, timers and commands alone. Pass `--full` for the full setup described below.

```bash
./install.sh                 # plugin only
./install.sh --full --dry-run
./install.sh --full
./install.sh --full --yes   # unattended: no prompt; required without a terminal
```

The installer targets `~/.claude`, or the directory `CLAUDE_CONFIG_DIR` names. It also writes under `$HOME` (state folder, `~/.local/bin`), so a throwaway install sets both `HOME` and `CLAUDE_CONFIG_DIR`.

With `--full`, the installer:

- Keeps a clean clone of `origin` at `~/.local/share/wf/plugin`: clones `main` when it is missing, else fast-forwards it with `scripts/wf-plugin-sync.sh`, which refuses a dirty clone or local commits `origin/main` lacks. The plugin, the `wf-*` links and the instructions all come from the clone, never from the checkout you run the installer from.
- Copies the clone's `global/AGENTS.md` to `~/.claude/CLAUDE.md` as a regular file whose first line is `<!-- installed by claude-code-wf; edits are overwritten -->`. It replaces only a file with that marker or a symlink to a `global/AGENTS.md` (the old install); any other file stops the install.
- Merges `settings.permissions.json` into `~/.claude/settings.json`: permission and `autoMode.allow` entries join the ones already there (Auto mode's `$defaults` stays first), and autoMode rules listed in its `retiredAutoModeAllow` are removed (when you reword a rule, add its old text there), and so are permission ask rules listed in its `retiredAsk`; a trailing `/` on the plugin's `jenkins_url` is stripped; its env sets `ENABLE_CLAUDEAI_MCP_SERVERS=false`, which keeps claude.ai connectors (Gmail, Drive) out of coding sessions; other env keys stay.
- Points the `claude-code-wf` marketplace at the clone (`marketplace add` repoints an entry that names a checkout and keeps the plugin's options, secrets and data; `marketplace remove` would delete them), then installs or refreshes every installed scope of the plugin; shows permission changes and backs up `~/.claude/settings.json` before merging. The plugin omits a fixed version so [updates track source commits](https://code.claude.com/docs/en/plugins/loading#how-claude-code-computes-the-version).
- Migrates an install from the old `claude-workflow` marketplace to `claude-code-wf`: moves the enable flag, plugin options and secrets to `wf@claude-code-wf`, removes the old registry, cache and user settings entries, and reinstalls in the same scopes; it names any project settings file that still lists the old id. Close other Claude sessions first so none rewrites the moved secrets.
- Creates the TARS state folder `~/.local/share/wf/tars/` (mode 700) and sets it as `autoMemoryDirectory`.
- Links the `wf-*` commands (`wf-shots`, `wf-rules`, `wf-detect`, `wf-wait`, `wf-jenkins`, `wf-labels`, `wf-notify`) from the clone into `~/.local/bin`.
- Installs the systemd user timers from the clone with `scripts/install-clean-timer.sh`: the daily `wf-clean` and the hourly `wf-plugin-sync`, which fast-forwards the clone, runs `claude plugin marketplace update claude-code-wf` and `claude plugin update wf@claude-code-wf`, and recopies the instructions. Sessions see the result after the next runner restart.
- Adds the `pbakaus/impeccable` marketplace and installs `impeccable@impeccable` at user scope (unpinned; skipped when present).
- Removes the state the removed stall checks and Lead board left in `~/.local/state/wf/` (`leads/` with old Lead transcripts, `touched/`, `resume-state.tsv`, `stall-*.tsv`), without asking; `--dry-run` lists it.
- Installs pinned Modern Web Guidance 1.0.0 into `~/.local/share/modern-web-guidance/` after a hash check; failure only warns.

`scripts/wf-clean.sh` removes entries over 3 days old under `~/.cache/wf/scratch` and `/tmp/wf-*` that you own, that hold no socket or lock, and that no process has open, mapped or as its working directory. Then it prunes dead previews and, when `WF_CLEAN_SESSIONS_ROOT` is set, runner session folders: a `$WF_CLEAN_SESSIONS_ROOT/cse_*` folder and its `.claude-config` go once they are listed in `~/.local/state/wf/archived-sessions`, unchanged for 14 days, held by no process, not the pinned TARS, and hold only clean, pushed git worktrees. Lead markers in `~/.local/state/wf/lead/` go once their session is archived. `--dry-run` lists what would go.

### Runner drop-ins

`systemd/runner/` holds a template for a `claude-runner.service` user drop-in: `capacity.conf.example` (capacity 6, health check on `127.0.0.1:8081/healthz`, log in `~/.local/state/claude-runner/runner.log`, and `--exec-path ~/.local/bin/wf-runner-claude`). Run `./install.sh --full --runner-dropins` to install them into `~/.config/systemd/user/claude-runner.service.d/`. The installer shows a diff, asks before each file (no skips the file) and keeps a `.bak.<timestamp>` copy (mode 600). `--yes` skips the drop-ins unless the flag is given. With the drop-ins the installer also writes `~/.local/bin/wf-runner-claude` from `systemd/runner/claude-auto.sh` and creates the log folder. The wrapper runs `~/.local/bin/claude` with `--permission-mode auto`, so every session the runner starts, including TARS and any session the operator opens there, runs in auto mode. Only the deny rules, the guard hooks and the reserved list stop it, plus the `autoMode.allow` sentences that tell the classifier which workflow steps are routine. The wrapper refuses to start if `~/.local/bin/claude` points back at it. The installer does not restart the runner; it prints the `systemctl --user daemon-reload` and `restart claude-runner` commands to run.

A project's root `CLAUDE.md` can explicitly import its `AGENTS.md` with `@AGENTS.md`.

Dry-run writes nothing. Leave `CLAUDE_CODE_EFFORT_LEVEL` unset: it overrides agent effort. Built-in `Explore` stays unchanged.

### Uninstall

- Run `claude plugin uninstall wf@claude-code-wf`, then `claude plugin marketplace remove claude-code-wf` to undo the local marketplace/plugin install (including its hooks and MCP servers).
- Run `claude plugin uninstall impeccable@impeccable`, then `claude plugin marketplace remove impeccable` to remove the Impeccable plugin.
- Run `systemctl --user disable --now wf-plugin-sync.timer wf-clean.timer`, then remove `~/.local/share/wf/plugin` and `~/.claude/CLAUDE.md` if its first line is the claude-code-wf marker.
- Remove `~/.local/share/modern-web-guidance/`.
- Restore merged Claude permissions/attribution/env from `~/.claude/settings.json.bak.<YYYYmmddHHMMSS>`. Choose the backup from before installation and retain any later user changes. If the file was newly created, no backup exists: remove only the installer's entries (or the file if it contains nothing else).

### Jenkins

Jenkins is optional. Leave `jenkins_url` empty and the Jenkins MCP server stays disconnected; repo checks then run locally. With Jenkins, CI applies to production projects (web apps and marketing websites).

Install the official `mcp-server` plugin. Create user `agent` with Read/Build/Cancel and an API token; withhold Run/Replay and Job/Configure. Endpoint: `<jenkins_url>/mcp-server/mcp`.

Configure the controller URL without trailing slash and base64 `agent:TOKEN` without `Basic`:

```bash
read -rsp 'Jenkins API token: ' jenkins_token; echo
printf '{"jenkins_url":"http://host:8080","jenkins_auth":"%s"}\n' "$(printf 'agent:%s' "$jenkins_token" | base64 -w0)" | claude plugin configure wf@claude-code-wf --values-stdin
unset jenkins_token
```

Sessions with their own config directory (for example runner sessions) need the plugin options set there too. `scripts/wf-jenkins.sh` reads the controller URL from `~/.claude/settings.json` and runs the command in `WF_JENKINS_AUTH` to get the `Authorization` header, so keep the token in a password manager or keyring and print it from there.

Explorers stay read-only by instruction; worker and Lead may rebuild or cancel; the other write tools are blocked by a hook. See [wf:ship](../skills/ship/SKILL.md) for CI rules and diagnostics.

### GitHub

Log in once as the operator with `gh auth login` and `gh auth setup-git`; hooks prevent account changes. See [Git rules](../skills/lead/SKILL.md#git-and-github).

## TARS and Leads

TARS and every Lead run as sessions on the self-hosted runner (capacity 6: TARS, up to 5 Leads). Leads report each stop to TARS with a WF-STATUS message; TARS answers, publishes review docs and archives finished sessions. How TARS launches, briefs, answers and archives is in [`wf:tars`](../skills/tars/SKILL.md) and its references; Lead rules, roles and model targets are in [`wf:lead`](../skills/lead/SKILL.md). Auto memory for TARS and interactive sessions lives in `~/.local/share/wf/tars/` (created by the installer; layout in [state.md](../skills/tars/references/state.md)).

### Operator and report channel

TARS reports to the operator through an optional signed webhook (`wf-notify`). Setup and the message format are in [integrations.md](integrations.md).

## Tests

```bash
bash tests/run.sh   # every tests/*.test.sh; lint needs shellcheck (WF_LINT_SKIP=1 skips it)
claude plugin validate .
claude --plugin-dir .
```

After changes, rerun `./install.sh --full`, then `/reload-plugins` or restart Claude.

When reviewing this repo's hooks, treat bypasses of guards documented as best-effort that take deliberate effort as **should-fix**.
