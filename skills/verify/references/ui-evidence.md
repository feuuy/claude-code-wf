# UI evidence

## Scope

- Scope by size: the Visual QA rule in `global/AGENTS.md` (the one statement). Full visual QA covers every page and route in scope, every item on it (component, block) and every reachable state. Every scope uses 390px and 1440px, light and dark, plus Capture and Real states below; an app without a dark theme marks dark N/A once with the reason. A new design's or redesign's last slice runs the full scope, and its screenshots plus a live server on the tailnet are the operator's final design review (`wf:design` step 7), where the motion plan is seen for real.
- Team registry repo: a fix or addition covers the changed items and their dependents; a full registry QA or crawl only when the operator asks.
- At most 2 QA rounds per slice. Round 2 reviews only the shots whose render changed and the rows round 1 failed (carrying, Fix rounds); the brief lists them, and everything else carries; open should-fix findings after it go in the PR with a reason; an open blocker goes to TARS. A pass stopped by failed scripted checks is not a round. Reruns after review fixes or a rebase are part of round 2 and review only changed renders with `<prev-dir>`; a new blocker found after round 2 goes to TARS, not to a third round.
- Product QA reports a path list (route, viewport, theme, state) and a short checked/unchecked note with reasons.
- Every shot in scope is captured on the gating head and is either reviewed that round or carried with an identical hash (Model copies and carrying, Fix rounds).
- Fidelity tier, added only for a provided design: during `wf:design`, write a route/state/interaction/seed matrix in `docs/design/<slug>/README.md`, tagging rows with slice IDs. Include 390/1440, light/dark and artboard widths. Cover every row; mark coverage checked/unchecked with reasons. Include Fidelity evidence below.
- Product QA briefs name the size and list every page, item and state in scope, plus the accepted rows of `docs/DEVIATIONS.md` (Deviations). Builds of UI follow the design paths and applicable rows; for provided designs require "match the provided design exactly; ask instead of improving".

## Concept pairs

Every slice that changes a screen with an approved concept still, at any size, checks it against the still:

- The design run exports each still as a PNG under the capture naming, in `docs/design/<slug>/concept/` (`<page>__<state>__<390|1440>__<light|dark>.png`), so a build shot of the same name pairs with it.
- After the capture, run `wf-shots pairs <dir> docs/design/<slug>/concept` on the changed screens at 390 and 1440. It writes side-by-side PNGs (still left, build right) and `pairs.txt`; no scoring.
- A Normal slice captures only those screens for this (no matrix), and one `wf:product-qa` concept-diff pass opens only the pairs and lists each difference with the still, the region and whether `docs/DEVIATIONS.md` covers it. The Lead reads that list, never the pairs.
- Each difference is fixed in the slice or recorded in `docs/DEVIATIONS.md` (`wf:build`). It does not count as a QA round.

## Deviations

`docs/DEVIATIONS.md` lists every departure from an approved still or the design README, one row each: ID (`DEV-<n>`), still or README line, what the build does instead, reason, slice, status. A slice adds its rows with status `proposed` in its PR. Only the operator moves a row to `accepted` or `rejected` (reserved: design); a rejected row becomes a fix. Product QA briefs may exclude only `accepted` rows; a brief never tells QA to skip a `proposed` deviation or anything else the session decided on its own.

## Preflight

Use repo Playwright; missing Chromium: `pnpm exec playwright install chromium` (user-local, no sudo). Follow `wf:verify`'s Product QA server rules; record HEAD SHA. Require expected HTTP status and final URL. Capture sequentially with one server/browser; close pages after shots.

## Seed

For named seeds, the slice session writes deterministic, committed scripts or route fixtures without real user data/secrets; document the command in `docs/design.md`. Use real-shaped records and delayed/failing routes for loading/error; run seeds against the worktree's isolated database/fixtures before capture. Without seeds, mark data-dependent states unchecked; report missing seeds, never substitute loading/error screens. Merge conditions: `wf:ship` step 5.

### Capture script

Before a repo's first UI check, the slice session copies the shared template `references/capture-template.mjs` (this skill) to `scripts/capture.mjs`, fills in its `PAGES` matrix and state setup, commits it and documents its command in `docs/design.md`; never write one from scratch. `CHROMIUM_PATH` points it at another Chromium build when the bundled one is missing. It:

- Walks the matrix (every page, item and state, 390 and 1440, light and dark; a filter by page or item narrows it to the scope, and Small captures the pages that show the changed items), applies the Capture settings below and saves each shot under the Capture naming into the directory it is given.
- Runs the Checks below on every page and state and writes `checks.json` next to the shots; `--checks-only` skips the shots.
- Declares expected failures per state (for example the failing routes of an error-state seed). It exits non-zero only on a crash, not on failed checks.

## Capture

- Matrix screenshots are captured by the repo's capture script (Seed), never by model tool calls one by one. Every gating round captures the whole scope. A script without a filter captures everything; carrying keeps the review to changed renders. Add the filter the next time the script is touched.
- Name files `<page>__<state>__<390|1440>__<light|dark>.png`.
- Fix `deviceScaleFactor: 1`, `locale`/`timezoneId` and dates (`page.clock`).
- Await `page.evaluate(() => document.fonts.ready)`; load lazy images.
- Assert the intended hydrated/data/empty/error/loading/dialog state in DOM before capture/measurement; mark unreachable states unchecked.
- Use `page.screenshot({ animations: 'disabled', caret: 'hide', scale: 'css' })`. Keep viewport/section shots readable; avoid tall full-page images. Corroborate odd tall-capture results with viewport shots and DOM bounds before reporting bugs.

## Checks

The capture script runs these on every page and state each gating round and writes `checks.json`, a JSON array of `{ "page", "state", "viewport", "theme", "check", "result", "detail" }` where `result` is `pass`, `fail` or `expected`:

- Blank render, console and page errors, failed same-origin requests, broken same-origin links, horizontal overflow, broken images.
- Hit areas under 44px at 390, measured with `elementFromPoint` probes so pseudo-element hit areas count.
- axe `color-contrast`; clipped text (`scrollWidth > clientWidth` on text elements with `overflow: hidden` and no ellipsis).
- The Real states checks below: focus, Escape and focus return, transitions, cursor, reduced motion.
- Missing motion: interactive elements (buttons, links, inputs, tabs, switches, menu items, toggles) whose `transition-property` is `none` or covers none of the properties their hover, focus-visible, pressed or checked state changes (`wf:standards` UI, Motion).

The session, before the capture script, runs `wf-rules` (`scripts/wf-rules.sh`, the static rule check) on the project and `wf-detect` (`scripts/wf-detect.sh`, the `wf:standards` anti-slop detector) on the changed UI source and every page in scope at 390 and 1440. Their findings are not in `checks.json`: the session fixes or waives them before the capture script, and Product QA does not rerun them. A new design's last slice first runs the `wf:standards` Impeccable passes (critique, audit, personality pass).

A failure declared expected for that state is recorded as `expected` and does not count. When any other check is `fail`, Product QA reports each as a finding and opens no matrix images that round; the session fixes them first and reruns.

## Model copies and carrying

After the checks pass, run `wf-shots prep <dir> [<prev-dir>]` (`scripts/wf-shots.sh`; needs ImageMagick 7 `magick`). It writes, all tab-separated plain text and without headers:

- `manifest.tsv`: shot (name without `.png`), sha256, width, height. One row per original shot.
- `model/`: the copies Product QA opens. 1440 shots are resized to 1152 wide, 390 shots are kept. A copy taller than 1568px is split into tiles at that width, at most 1568px high with 64px overlap, named `<shot>__t<n>.png`.
- `review.txt`: absolute paths of the copies and tiles to open, every tile of a listed shot.
- `blank.txt` (also on stdout): shots that are one flat colour. Never carried.
- `carried.tsv`: `scores.tsv` rows (below) of shots not sent again.

Without `<prev-dir>`, every shot is listed. With it, a shot is carried only when its hash equals the one in `<prev-dir>/manifest.tsv` and `<prev-dir>/scores.tsv` has a score for it (not `-`). Every other shot is listed, and so is every shot of the same page (the name before the first `__`), so a changed shot is judged beside its neighbours.

Product QA scores a tiled shot once across its tiles, and opens a full-size original only to confirm a small-text or detail finding, saying so. It writes `scores.tsv` into the screenshot directory: one row per matrix shot, reviewed or carried: shot, score or `-`, open finding IDs comma-separated or `-`. References, fidelity side-by-sides and before shots for open IDs are opened as before.

## Real states

Drive real components; record DOM interaction pass/fail:

- Use `page.keyboard.press('Tab')` to focus; assert `document.activeElement` and visibility.
- Click menus/dialogs open; test close, Escape, focus return.
- Exercise meaningful hover, scroll/sticky and transitions; capture transition endpoints or trace before disabling animations.
- Test reduced motion (`reducedMotion: 'reduce'`) and horizontal overflow.
- Check the `wf:standards` UI interaction rules with `getComputedStyle`: on hover/focus targets, `transition-property` is never `all` or a layout property, movement uses only `transform`/`opacity`, and duration and easing match the theme variables (none under reduced motion); `cursor` is `pointer` on clickable elements and `not-allowed` or `default` on disabled ones. Assert `scrollWidth <= clientWidth` on `document.documentElement` at each width, no visible scrollbars on inner scroll areas at rest, one-line code fields one line high with a copy button, and at 390px hit areas at least 44px while the visual control keeps its shadcn size.
- Touch and gestures (phone-first apps, and any gesture or touch fix): a fix needs a test that fails on the old code; check that by running it on the old head first. Instant `touchscreen.tap` after the target settles proves nothing. Use CDP `Input.dispatchTouchEvent` for a fling (touchStart, several touchMove over about 100 ms, touchEnd), then taps at 0, 50, 100, 150 and 250 ms after touchend, and a held tap of at least 80 ms between touchStart and touchEnd; assert the intended target got the action each time, over at least 20 repeats.
- Blur, backdrop-filter, sticky and large fixed layers: check frame time during scroll (a `requestAnimationFrame` delta trace at 4x CPU throttle) and layer size (`LayerTree` in a CDP trace, or the element's painted size), not computed style alone.

Seeds/fixtures through real components count; label injected markup, which proves no real-component coverage.

## Fidelity (provided design only)

Match browser/viewport; use exported PNG/PDF values. Mark unavailable measurements unchecked; ask, never estimate. Check heading wraps, columns, section order/footer. Table key computed color, font family/size/weight/line-height, radius, spacing/sizes against reference values (dimensions ±1px): element, property, reference, app, delta. Send table and labeled side-by-sides (reference left, app right) with paths. Optional pixel diffs only warn.

## Fix rounds

Record critic finding IDs in the note. Save before/expected shots before `wf:verify`; update applicable matrix rows/seeds, reusing QA seeds or adding to them. After fixes, send before/after pairs for every open ID. Fix all round-1 findings, then run round 2 on the fixed head with `<prev-dir>`; it is the last round.

The Lead passes `<prev-dir>` (the previous round's screenshot directory) only when that round covered the same scope and the criteria, design README, `discovery.md` and references are unchanged; otherwise everything is reviewed. A token or shell change alters every hash, so everything is reviewed anyway. A carried open finding stays open; a finding closes only on a changed after-shot. Keep the previous round's directory until the next round has run.

## Evidence ownership

Lead owns/names a separate screenshot directory under `~/.cache/wf/scratch/` in Product QA briefs; Product QA writes only there and never deletes, except that `wf-shots prep` regenerates `model/`. Retain until the slice merges; `wf:tidy` then removes the directory (an unmerged slice keeps it). Keep committed design sources/reference renders and unfinished-slice artifacts.

## Screenshots

Only `wf:product-qa` (Sonnet, never Opus) opens screenshots. It writes its verdict to a file in the screenshot directory (`verdict.md`: findings with IDs, scores, criteria) and its report names that path. The building session and the Lead read the verdict file, never the images (also after the QA cap: check a fix by a DOM assertion or a QA recheck scoped to the changed shots); a dispute is settled by a QA rerun on the changed shots. Exception: TARS links stills in its report to the operator and does not open them.
