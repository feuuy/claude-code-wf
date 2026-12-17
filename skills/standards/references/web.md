# Standards: Web platform

Part of `wf:standards`; the core file links here. Load it for web apps whose change touches pages, forms, images, dates or server headers.

## Web platform

For web apps, check what the change touches; each item is testable in the code, with `curl -s -D - -o /dev/null <url>` or in the rendered HTML. `wf:web-platform` has the details.

- Security headers, set in one place. HTML responses: `Content-Security-Policy` whose `script-src` has no `'unsafe-inline'` (use nonces or hashes) and no `'unsafe-eval'`, plus `object-src 'none'`, `base-uri 'none'` (or `'self'`) and `frame-ancestors`; `Referrer-Policy`. Every response: `Strict-Transport-Security` and `X-Content-Type-Options: nosniff`.
- `color-scheme` matches the active theme, so native controls, scrollbars and the first paint match it: `light dark` on `:root` or `<meta name="color-scheme">` only when the theme follows the OS; with an in-app toggle, set it per theme (`:root[data-theme=dark] { color-scheme: dark }`).
- Inputs for identity, contact, address, payment and login carry the right `autocomplete` token (`email`, `username`, `current-password`, `new-password`, `one-time-code`, `address-line1`, `cc-number`), `type` and `inputmode`; never `autocomplete="off"` on login fields.
- The LCP image is never lazy-loaded, has `fetchpriority="high"` (or the framework's priority prop) and set dimensions or aspect ratio; images below the fold use `loading="lazy"`.
- Dates and times: store and send instants as UTC ISO 8601; display with `Intl.DateTimeFormat` and an explicit time zone; never parse date-only values as UTC midnight (`new Date("2025-05-01")` shows the previous day west of UTC); server and client render the same string.
