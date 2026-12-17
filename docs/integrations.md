# Optional integrations

None of these are needed to use the skills. They matter only if you run the full TARS-and-Leads setup on your own machine.

## Notification webhook (`wf-notify`)

TARS reports to the operator with `wf-notify <needs-operator|done-verified|stuck> <text>`. It POSTs to a webhook you run, for example a small service that forwards the report to your phone or chat, or an assistant that can answer by sending a message back into the session.

Settings:

| Variable | Default | Meaning |
|---|---|---|
| `WF_NOTIFY_URL` | unset | Webhook URL. Without it, `wf-notify` refuses to send. |
| `WF_NOTIFY_KEY_FILE` | `~/.config/wf/notify-hmac` | Shared HMAC key (mode 600). |
| `WF_NOTIFY_GAP` | `5` | Minimum seconds between sends. |

Request:

```http
POST $WF_NOTIFY_URL
Content-Type: application/json
X-Request-ID: <uuid>
X-Webhook-Timestamp: <unix seconds>
X-Webhook-Signature-V2: <hex HMAC-SHA256 of "<timestamp>.<body>">

{"id": "<uuid>", "status": "needs-operator", "text": "#12 ... SESSION: <id> ..."}
```

Your receiver should check the signature and timestamp, and treat `id` as an idempotency key. A `needs-operator` report always carries a `SESSION: <id>` line naming the waiting session. Failed sends are retried, then spooled to `~/.local/state/wf/notify-outbox.jsonl`. Reports rejected for good (4xx other than 408 or 429) go to `notify-rejected.jsonl`.

```mermaid
flowchart LR
  L[Lead] -- WF-STATUS send_message --> T[TARS]
  T -- wf-notify --> W[(your webhook)] --> O[operator or assistant] -- message into the session --> T
```

A user message in TARS or a Lead counts as the operator's own. Leads never notify directly: they stop with `waiting-operator` and TARS relays it.

## Self-hosted runner sessions

TARS and Leads were designed to run as Claude Code remote sessions on a self-hosted runner. `systemd/runner/capacity.conf.example` is a template drop-in for a `claude-runner.service` user unit (capacity, health check, log path). `./install.sh --full --runner-dropins` installs it and the `wf-runner-claude` wrapper, which starts every runner session in auto mode. Set `WF_CLEAN_SESSIONS_ROOT` to your runner's session folder if you want `wf-clean` to prune archived session folders.

## Previews

`scripts/wf-preview.sh` runs one review preview per project as a systemd user unit bound to 127.0.0.1. `WF_PREVIEW_SERVE` picks how it is reached:

- `local`: the plain `http://127.0.0.1:<port>` URL.
- `tailscale`: also published over your tailnet with `tailscale serve` (HTTPS), so you can open it from a phone.
- `auto` (default): `tailscale` when the `tailscale` command exists, else `local`.

## Jenkins

Optional CI. Set the plugin's `jenkins_url` and `jenkins_auth` options (see [reference.md](reference.md#jenkins)). Left empty, the Jenkins MCP server stays disconnected and checks run locally.

## Team component registry

Set `WF_TEAM_REGISTRY=<owner>/<repo>` to search your own shadcn registry before the public ones ([registries.md](../skills/design-system/references/registries.md)). Unset, only public registries are used.
