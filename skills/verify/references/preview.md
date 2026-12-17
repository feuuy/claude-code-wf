# Requested preview

Start a review build for the operator at every operator review of a built UI or UI change (the rule is `wf:design` step 7), and when the operator asks to see a running app. `<repo>` is the wf plugin checkout.

1. Default to a production build plus start: dev servers compile on demand, so pages are slow, and they block the tailnet origin unless configured, so nothing hydrates. Build first (`pnpm build`), then start, for example Next `pnpm exec next start -H 127.0.0.1 -p <port>`, or Vite `pnpm exec vite preview --host 127.0.0.1 --port <port> --strictPort` (Vite also checks the Host header in preview: read `PREVIEW_ALLOWED_ORIGINS` into `preview.allowedHosts`, or the tailnet URL answers 403). Use a dev server only when the reviewer needs hot reload; then wire the allow-list below. Pick a free local port.
2. Login: where it depends on an env value (admin password), supply a fresh throwaway one with `env NAME=value <start command>` (the unit runs no shell). Where it needs a user account, seed one review account in the preview's own test database or fixtures (never a shared, default or production database), through the repo's seed script. Write the login (URL, user, password) to `~/.cache/wf/preview/<project>.txt`, mode 600.
3. Run `<repo>/scripts/wf-preview.sh start <project> <port> <dir> -- <start command>`. It replaces the project's old preview, runs the command as user unit `wf-preview-<project>` with `HOST=127.0.0.1`, `PORT=<port>` and `PREVIEW_ALLOWED_ORIGINS` (any value you set, plus the tailnet host, comma-separated), serves it over tailnet HTTPS and prints the URL. The command must bind `127.0.0.1:<port>`.
4. Check hydration over the tailnet URL, not just HTTP 200 or a rendered page. With Playwright, click an interactive control (theme switch, menu, dialog, search) and assert the change it makes (a class on `<html>`, an open dialog, a new value). Then run `<repo>/scripts/wf-preview.sh check <project>`; it fails loudly when the unit's journal has Next's `Blocked cross-origin` warning. Vite's host block shows only in the browser (403 `Blocked request`), so the click check is what catches it. Only then hand off, after the checklist below.
5. The preview lives only while the operator reviews. Stop it with `wf-preview.sh stop <project>` when the review ends; `wf-preview.sh list` shows what runs. It stops itself after 12 hours. The unit is transient: `stop` removes it, so `systemctl --user restart` cannot bring it back; run `start` again.

## Handoff checklist

Before giving the URL:

- Reset fakes, mocks and seeds to the state the review needs (a fresh seed, no leftover QA data or test toggles).
- Load every route in scope through the operator's real auth path (sign in as the review account, not a test bypass or injected cookie) and confirm each renders with data.
- The stop or message carries the URL and where the login is (`~/.cache/wf/preview/<project>.txt`, or "no login needed"); never a link without it. Never put the password or other secret values in chat, a PR or an artifact.

## Dev previews

A dev server refuses unknown origins: the HTML loads, but its scripts are blocked and the page never hydrates. Read `PREVIEW_ALLOWED_ORIGINS`, which `wf-preview.sh` sets, into the allow-list:

```js
// next.config
const allowedDevOrigins = (process.env.PREVIEW_ALLOWED_ORIGINS ?? '')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);

export default { allowedDevOrigins /* , ...the rest of the config */ };
```

Vite: pass the same list as `server.allowedHosts`. Bind the dev server to `127.0.0.1:<port>`, for example `pnpm exec next dev -H 127.0.0.1 -p <port>` or `pnpm exec vite --host 127.0.0.1 --port <port> --strictPort`.
