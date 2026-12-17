# Default UI stack

Every design and UI build uses this stack. Use registry components before you write custom ones. Write custom code only for product composites, and record why no stack part fits (`wf:standards` Code). For ordinary slices, a repo that already uses another component library keeps it: record that in `docs/design.md` and follow it. A `wf:design` new design or redesign moves to this stack instead; `wf:plan` and `wf:build` migrate components slice by slice.

## Components: shadcn registries

- If `WF_TEAM_REGISTRY` names a team registry, start there: it holds building blocks already restyled to these rules. Check its `CATALOG.md` first and install what it has. [registries.md](registries.md) has the install commands.
- For anything it lacks (except app UI in a `wf:design` new design, redesign or provided design, per [registries.md](registries.md) Composition), components come from seven free shadcn registries, ranked equally: coss ui, ReUI, dashboardblocks, Animate UI, Magic UI, Kokonut UI and Aceternity UI. Pick per component by job and design. [registries.md](registries.md) has the per-job comparison, consistency guards, licences and the full `registries` snippet.
- coss ui (https://coss.com/ui) is Base UI (`@base-ui/react`) plus Tailwind v4, shipped as a shadcn registry. Register it in `components.json`: `"registries": { "@coss": "https://coss.com/ui/r/{name}.json" }`.
- Add parts with `pnpm dlx shadcn@latest add @<registry>/<name>`. Back up `src/lib/utils.ts` before adding from upstream registries, because the CLI overwrites it. Team registry items need no backup when its `utils` item is the standard one: it installs the standard `cn()`.
- Keep registry source as shipped, except the edits that [registries.md](registries.md) requires (token restyle, `motion/react` imports, reduced motion). Tune it through theme variables and props, and compose new parts in separate files.

## Theme: shadcn variables only

- Theme with shadcn's standard variables (https://ui.shadcn.com/docs/theming), never custom token names. A project sets its brand by assigning values to them in `:root` and `.dark`: `background`, `foreground`, `card`, `popover`, `primary`, `secondary`, `muted`, `accent`, `destructive` (each with its `-foreground` pair), `border`, `input`, `ring`, `chart-1` to `chart-5`, `sidebar-*` and `radius`. Fonts go in the theme as `--font-sans`, `--font-mono` (and `--font-serif` if used); shadows use Tailwind's `shadow-*` scale, overridden in `@theme` when the brand needs it.
- `@theme inline` maps them to Tailwind (`--color-primary: var(--primary)`; `--radius-sm` to `--radius-xl` derive from `--radius`). Components use only those classes: `bg-primary`, `text-muted-foreground`, `border-border`, `ring-ring`, `rounded-lg`. No palette classes (`bg-zinc-900`), raw values (`#fff`, `oklch(...)`, `rounded-[14px]`, `shadow-[...]`) or `dark:` colour overrides; dark mode comes from the `.dark` values.
- Add a variable only when shadcn has none for the need, such as a second brand accent or motion durations. Name it in shadcn style (`--brand-accent` with `--brand-accent-foreground`; `--duration-fast`), define it in `:root` and `.dark`, register it in `@theme inline` under its Tailwind namespace (`--color-brand-accent: var(--brand-accent)`, `--ease-out-soft`), and record why in `docs/design.md`. Tailwind has no duration namespace, so CSS uses `duration-(--duration-fast)`. Variables a registry ships in this style (coss `--success`, `--warning`, `--info`; Bklit chart variables) count as registered once they are in the theme.

## Charts

- Default: Recharts 3 inside a shadcn-style `ChartContainer` (`ChartContainer`, `ChartTooltip`, `ChartLegend`, a `ChartConfig` that maps each series to a label and a token color published as `--color-<key>`). coss has no chart part, so write this wrapper once, on Base UI instead of Radix, following https://ui.shadcn.com/docs/components/chart.
- Bklit (https://bklit.com) is the second chart library: register `"@bklit": "https://bklit.com/r/{name}.json"` and add with `pnpm dlx shadcn@latest add @bklit/<name>`. It needs `d3-array`, `d3-scale`, `d3-shape` (and `d3-sankey` for sankey).
- Use Bklit only for a chart Recharts lacks or does poorly: candlestick, gauge, heatmap, ring, sankey, sunburst, live-line, bar-depth, sparkline, and chart parts such as projection-line, trend-line, reference-area and markers. Bklit also has area, bar, line, composed, funnel, pie, radar, radial and scatter charts; use Recharts for those.
- Skip Bklit `stat-card-*` blocks, because they overwrite coss `card` and `badge`. Skip `choropleth-chart` unless the slice needs a map.
- Both libraries read the chart variables: `--chart-1` to `--chart-5`, plus Bklit's `--chart-positive`, `--chart-negative` and its grid, crosshair, label, tooltip, marker and legend variables. Never hard-code a series color.

## Motion

- Use `motion` (Motion for React) with `<MotionConfig reducedMotion="user">` at the root. It is the only animation runtime.
- Define motion variables for duration (instant, fast, base, slow) and easing in the theme, per the rule above, and use them in CSS transitions and Motion props. A good default is 120, 200 and 320ms with a smooth deceleration (`cubic-bezier(0.16, 1, 0.3, 1)`; springs damped at 24–32, no bounce), animating only `transform` and `opacity`.
- `MotionConfig reducedMotion="user"` only covers Motion's declarative props (`animate`, `whileInView`, variants). Imperative hooks (`useScroll`, `useTransform`, `useMotionValue`, `useSpring`, `animate()`) bypass it, in custom code and in registry effect items alike: gate it with `useReducedMotion()` and return static values when it is true, for example by not mounting the scroll-linked component or by feeding the transforms a fixed range.
- `prefers-reduced-motion: reduce` turns off draw-in, shimmer, parallax and looping motion, and keeps state changes instant. Bklit charts read the setting themselves; Recharts needs `isAnimationActive={!reduced}`, with `reduced` from `useReducedMotionConfig()` in `motion/react`, so it follows `MotionConfig`.
- Effects come from the approved effects list ([registries.md](registries.md) Approved effects), by name; no other effects from Magic UI, Aceternity UI, Kokonut UI, Animate UI or dashboardblocks.

## Fonts

The registry's Geist is the app default. Marketing and brand work picks from this shortlist (all on Fontsource, OFL) unless the concept names a reason for another Fontsource font:

- Display: Fraunces, Instrument Serif, DM Serif Display, Bricolage Grotesque, Space Grotesk, Syne, Unbounded, Archivo (variable width).
- Text: Geist, IBM Plex Sans, Manrope, Source Serif 4, Newsreader.
- Mono: Geist Mono, JetBrains Mono, IBM Plex Mono.
