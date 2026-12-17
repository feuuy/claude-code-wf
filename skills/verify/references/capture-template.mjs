// Capture script template (wf:verify UI evidence, Capture script). Copy it into the project as
// scripts/capture.mjs, fill in PAGES and the state setup, commit it, and document the command in
// docs/design.md. Needs @playwright/test (Chromium installed); @axe-core/playwright is optional.
//
//   node scripts/capture.mjs --base http://127.0.0.1:3000 --out <dir> [--only <page|item>] [--checks-only]
//
// --checks-only runs the Checks without saving shots (Normal slices). Writes <dir>/checks.json and,
// unless --checks-only, the shots named <page>__<state>__<390|1440>__<light|dark>.png.
// Exits non-zero only on a crash, never on failed checks.
import { chromium } from '@playwright/test'
import fs from 'node:fs'
import path from 'node:path'

// Fill in: every page and state in the matrix. `items` lists the components or blocks the page shows,
// for --only. `scroll: true` for marketing and other scroll-heavy pages (not app screens).
// `setup(page)` reaches the state and resolves once its DOM is asserted; `expected` lists check
// names that fail on purpose in that state (for example 'failed-requests' for an error seed).
const PAGES = [
  {
    page: 'home', path: '/', items: ['hero'], scroll: true,
    states: [{ state: 'default', setup: async (page) => { await page.getByRole('main').waitFor() } }],
  },
]
const VIEWPORTS = [{ width: 390, height: 844 }, { width: 1440, height: 900 }]
const THEMES = ['light', 'dark'] // drop 'dark' and note N/A in docs/design.md if the app has no dark theme
// Dark is emulated with colorScheme. An app with an in-app theme toggle sets its theme in setup(page)
// (for example the html class or data-theme, or the stored preference before reload).
const FIXED_TIME = new Date('2026-01-15T10:00:00Z')

const args = Object.fromEntries(process.argv.slice(2).reduce((acc, a, i, all) => {
  if (a.startsWith('--')) acc.push([a.slice(2), all[i + 1]?.startsWith('--') || all[i + 1] === undefined ? true : all[i + 1]])
  return acc
}, []))
const base = String(args.base || 'http://127.0.0.1:3000').replace(/\/$/, '')
const out = path.resolve(String(args.out || 'shots'))
const only = args.only === true ? undefined : args.only
const checksOnly = Boolean(args['checks-only'])
fs.mkdirSync(out, { recursive: true })

let axe
try { axe = (await import('@axe-core/playwright')).default } catch { axe = undefined }

const results = []
const record = (ctx, check, ok, detail = '') => results.push({
  ...ctx, check, result: ok ? 'pass' : ctx.expected?.includes(check) ? 'expected' : 'fail', detail,
})

async function settle(page) {
  await page.evaluate(() => document.fonts.ready)
  await page.evaluate(async () => {
    for (const img of document.images) { img.loading = 'eager'; if (!img.complete) await img.decode().catch(() => {}) }
  })
  await page.waitForLoadState('networkidle').catch(() => {})
}

// Elements holding text or an image, inside the viewport, with computed opacity under 0.05
// (or visibility hidden), up the ancestor chain: content stuck hidden after a reveal.
const stuckHidden = () => {
  const vh = innerHeight
  const hidden = []
  for (const el of document.querySelectorAll('h1,h2,h3,h4,p,li,a,button,img,picture,video,figure')) {
    const r = el.getBoundingClientRect()
    if (r.width === 0 || r.height === 0 || r.bottom < 0 || r.top > vh) continue
    // Closed drawers, menus and dialogs kept in the DOM are hidden on purpose.
    if (el.closest('[aria-hidden="true"],[inert],[data-state="closed"],[hidden]')) continue
    if (!el.matches('img,picture,video') && !el.textContent.trim()) continue
    let op = 1, vis = true
    for (let n = el; n; n = n.parentElement) {
      const cs = getComputedStyle(n)
      op *= parseFloat(cs.opacity)
      if (cs.visibility === 'hidden') vis = false
    }
    if (op < 0.05 || !vis) hidden.push(`${el.tagName.toLowerCase()}: ${el.textContent.trim().slice(0, 40)}`)
  }
  return hidden
}

async function scrollWalk(page, ctx, reduced) {
  for (const depth of [0, 0.4, 0.8]) {
    await page.evaluate((d) => scrollTo(0, (document.documentElement.scrollHeight - innerHeight) * d), depth)
    await page.waitForTimeout(reduced ? 100 : 700)
    const hidden = await page.evaluate(stuckHidden)
    const name = `${reduced ? 'reduced-motion' : 'hidden-at-rest'}@${depth * 100}%`
    record(ctx, name, hidden.length === 0, hidden.slice(0, 5).join('; '))
    if (!reduced && depth > 0 && !checksOnly) {
      await page.screenshot({ path: path.join(out, `${ctx.page}__scroll${depth * 100}__${ctx.viewport}__${ctx.theme}.png`), animations: 'disabled', caret: 'hide', scale: 'css' })
    }
  }
  await page.evaluate(() => scrollTo(0, 0))
}

async function checks(page, ctx, errors, failed) {
  record(ctx, 'console-and-page-errors', errors.length === 0, errors.slice(0, 5).join(' | '))
  record(ctx, 'failed-requests', failed.length === 0, failed.slice(0, 5).join(' | '))
  const dom = await page.evaluate(() => ({
    blank: (document.body.innerText || '').trim().length === 0 && document.images.length === 0,
    overflow: document.documentElement.scrollWidth > innerWidth + 1,
    brokenImages: [...document.images].filter((i) => i.complete && i.naturalWidth === 0).map((i) => i.currentSrc || i.src),
    links: [...new Set([...document.querySelectorAll('a[href]')].map((a) => a.href).filter((h) => h.startsWith(location.origin)))],
    clipped: [...document.querySelectorAll('body *')].filter((el) => {
      const cs = getComputedStyle(el)
      return el.childElementCount === 0 && el.textContent.trim() && cs.overflow === 'hidden' &&
        cs.textOverflow !== 'ellipsis' && el.scrollWidth > el.clientWidth + 1
    }).slice(0, 5).map((el) => el.textContent.trim().slice(0, 40)),
    noTransition: [...document.querySelectorAll('button,a[href],input,select,textarea,[role=tab],[role=switch],[role=menuitem],[aria-pressed]')]
      .filter((el) => {
        // Chromium reports `all 0s` for an element with no transition: check the durations.
        const cs = getComputedStyle(el)
        return el.getBoundingClientRect().width > 0 && !el.closest('[aria-hidden="true"],[inert]') &&
          (['none', ''].includes(cs.transitionProperty) || cs.transitionDuration.split(',').every((d) => parseFloat(d) === 0))
      })
      .slice(0, 5).map((el) => el.outerHTML.slice(0, 60)),
  }))
  record(ctx, 'blank-render', !dom.blank)
  record(ctx, 'horizontal-overflow', !dom.overflow)
  record(ctx, 'broken-images', dom.brokenImages.length === 0, dom.brokenImages.join(' '))
  const broken = []
  for (const href of dom.links.slice(0, 40)) {
    const res = await page.request.get(href).catch(() => null)
    if (!res || res.status() >= 400) broken.push(`${href} ${res?.status() ?? 'error'}`)
  }
  record(ctx, 'broken-links', broken.length === 0, broken.join(' | '))
  record(ctx, 'clipped-text', dom.clipped.length === 0, dom.clipped.join('; '))
  record(ctx, 'missing-transition', dom.noTransition.length === 0, dom.noTransition.join(' '))
  if (ctx.viewport === 390) {
    // Probe each control's centre and its 44px box with elementFromPoint, so pseudo-element hit areas count.
    const small = await page.evaluate(() => [...document.querySelectorAll('a[href],button,input,select,textarea,[role=button],[role=tab],[role=switch]')]
      .filter((el) => {
        const r = el.getBoundingClientRect()
        if (r.width === 0 || r.bottom < 0 || r.top > innerHeight || el.closest('[aria-hidden="true"],[inert]')) return false
        const cx = r.left + r.width / 2, cy = r.top + r.height / 2
        const hits = (x, y) => { const t = document.elementFromPoint(x, y); return t && (t === el || el.contains(t)) }
        return !(hits(cx, cy - 21) && hits(cx, cy + 21)) || !(hits(cx - 21, cy) && hits(cx + 21, cy))
      }).slice(0, 8).map((el) => el.outerHTML.slice(0, 60)))
    record(ctx, 'hit-area-44', small.length === 0, small.join(' '))
  }
  if (axe) {
    const res = await new axe({ page }).withRules(['color-contrast']).analyze()
    record(ctx, 'color-contrast', res.violations.length === 0, res.violations.flatMap((v) => v.nodes.map((n) => n.target.join(' '))).slice(0, 5).join(' | '))
  }
}

// CHROMIUM_PATH points at another Chromium build when the bundled one is not installed.
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined })
try {
  for (const p of PAGES) {
    if (only && p.page !== only && !p.items?.includes(only)) continue
    for (const s of p.states) for (const vp of VIEWPORTS) for (const theme of THEMES) {
      const ctx = { page: p.page, state: s.state, viewport: vp.width, theme, expected: s.expected }
      for (const reduced of p.scroll ? [false, true] : [false]) {
        const context = await browser.newContext({
          viewport: vp, deviceScaleFactor: 1, locale: 'en-GB', timezoneId: 'Europe/London',
          colorScheme: theme, reducedMotion: reduced ? 'reduce' : 'no-preference',
        })
        const page = await context.newPage()
        await page.clock.setFixedTime(FIXED_TIME)
        const errors = [], failed = []
        page.on('console', (m) => m.type() === 'error' && errors.push(m.text()))
        page.on('pageerror', (e) => errors.push(e.message))
        page.on('requestfailed', (r) => r.url().startsWith(base) && failed.push(r.url()))
        page.on('response', (r) => r.url().startsWith(base) && r.status() >= 400 && failed.push(`${r.status()} ${r.url()}`))
        await page.goto(base + p.path)
        await s.setup(page)
        await settle(page)
        if (!reduced) {
          if (!checksOnly) await page.screenshot({ path: path.join(out, `${p.page}__${s.state}__${vp.width}__${theme}.png`), animations: 'disabled', caret: 'hide', scale: 'css' })
          await checks(page, ctx, errors, failed)
        }
        if (p.scroll) await scrollWalk(page, ctx, reduced)
        await context.close()
      }
    }
  }
} finally {
  await browser.close()
  fs.writeFileSync(path.join(out, 'checks.json'), JSON.stringify(results.map(({ expected, ...r }) => r), null, 2))
}
const failedChecks = results.filter((r) => r.result === 'fail')
console.log(`checks: ${results.length - failedChecks.length} ok, ${failedChecks.length} failed -> ${path.join(out, 'checks.json')}`)
