# Registries

Seven free shadcn registries make up the component layer of the default stack ([stack.md](stack.md)): coss ui, ReUI, dashboardblocks, Animate UI, Magic UI, Kokonut UI and Aceternity UI. None ranks above the others, but Animate UI is limited per Consistency guards. panelui-web (about forty web components on shadcn tokens) is a supplementary source for parts the seven lack, such as lane boards and AI prompt inputs; use only its web registry, never `panelui-native`. For each component, pick the item that best fits the job and the design, and record the choice in `docs/design.md`.

## Team registry (optional)

A team can keep its own private GitHub source registry of shared building blocks, already restyled to the rules below: a neutral `style` base, primitives, forms, navigation, an app shell and so on, with a `CATALOG.md` that lists each item and when to use it. Name it once in the environment as `WF_TEAM_REGISTRY=<owner>/<repo>`. When it is unset, skip this section: the upstream registries below are the whole component layer.

- Needs shadcn CLI 4.19.0 or later and read access to the repo: `gh auth login`, or `GH_TOKEN` set to a fine-grained token with Contents: read-only on that repo. Private and missing repos both return Not Found.
- Install by GitHub address, pinned to the latest release tag. Read the tag from GitHub, never from these docs. Refs are not inherited, so pin every command to the same tag:

```sh
tag=$(gh release view -R "$WF_TEAM_REGISTRY" --json tagName -q .tagName)   # latest release
gh api "repos/$WF_TEAM_REGISTRY/contents/CATALOG.md?ref=$tag" -H 'Accept: application/vnd.github.raw'   # item list
pnpm dlx shadcn@latest init "$WF_TEAM_REGISTRY/style#$tag"        # neutral base
pnpm dlx shadcn@latest add "$WF_TEAM_REGISTRY/<item>#$tag"
```

- Theme precedence: the project's design always wins; `style` is only a neutral starting point. Init `style` once, then write the project theme from `docs/design.md` as shadcn variable values in `:root` and `.dark` of `globals.css`. Never add `style` again over a project theme: the CLI overwrites CSS variables for style items. Other items never change theme values.
- No sameness: blocks give structure and behaviour only. Layout, imagery, type scale, spacing and copy come from the project's design and `wf:copywriting`. Rework each block to fit, and never ship its demo copy or placeholder imagery. Two products built from the registry must not look alike. Set the type scale by overriding `--text-*` in `@theme`, and fonts through `--font-sans`, `--font-serif` and `--font-mono`, instead of editing blocks.
- A `components.json` `registries` entry is fetched as an HTTP URL template and cannot read a private repo's source, so install private items by GitHub address as above.
- Composition: with a team registry configured, a `wf:design` new design, redesign or provided design of app or dashboard UI uses its items, restyled through the theme (a provided design: to match exactly), and sends gaps through `wf:design`'s registry gate instead of building one-off blocks. Marketing and brand work treats the registry as advisory and lists reusable pieces as Registry candidates without stopping. Outside `wf:design`, or with no team registry, parts come from the registries below.
- Visual QA: registry screenshot audits follow the size's scope ([ui-evidence.md](../../verify/references/ui-evidence.md) Scope). In the registry repo itself, a fix or addition covers the changed items and their dependents, in all their states at 390 and 1440, light and dark; a full run only when the operator asks.
- Nothing is added to the registry automatically, not even an issue. Gaps follow `wf:design`'s registry gate ([discovery.md](../../design/references/discovery.md) §1).

## Per-job comparison

| Job | Candidates | Compare on |
|---|---|---|
| Primitives: button, input, select, dialog, menu, tabs, popover, toast | coss, ReUI | Base UI variant, keyboard and focus behavior, states, fit to the design |
| Forms and data: data grid, table, file upload, stepper, tree, kanban, timeline | ReUI, coss, dashboardblocks | features the slice needs, accessibility, dependency weight |
| Dashboards: KPI rows, stat cards, activity feeds, page layouts | dashboardblocks, ReUI, coss | layout fit, density, how much restyling it needs |
| App micro-interactions: animated tabs, toggles, icons, counters | Animate UI, Magic UI, Kokonut UI | subtlety, reduced-motion support, Base UI variant |
| Marketing sections: hero, features, pricing, testimonials, bento | Magic UI, Kokonut UI, Aceternity UI, ReUI | fit to the design and copy, weight, reduced-motion support |
| Effects: scroll, reveal, counters, procedural backgrounds | the Approved effects list only | the concept's motion plan, performance, reduced-motion support |

## Approved effects

The only scroll, reveal, text, counter and background effects taken from Magic UI, Aceternity UI, Kokonut UI, Animate UI and dashboardblocks; their other effects stay out. App micro-interactions (the per-job table above) are not effects and stay allowed. The concept's motion plan names items from this list, each with its demo link, so the operator judges motion with the stills (`wf:design` discovery.md §3). Every item gets the reduced-motion wrap (Consistency guards) and the `wf:standards` motion rules (content visible at rest). Items that loop or run on a timer (morphing-text, card-stack, topo-background, flow-field, shape-hero) are the page's signature moment or run once: they stop after one cycle or advance only on user action, pause off-screen, and show a still frame under reduced motion.

| Item | Install | Demo | Use for |
|---|---|---|---|
| scroll-progress | `@magicui/scroll-progress` | https://magicui.design/docs/components/scroll-progress | reading progress bar |
| number-ticker | `@magicui/number-ticker` | https://magicui.design/docs/components/number-ticker | counting up a real figure |
| morphing-text | `@magicui/morphing-text` | https://magicui.design/docs/components/morphing-text | headline word swap |
| lens | `@magicui/lens` | https://magicui.design/docs/components/lens | zoom on product detail |
| blur-fade | `@magicui/blur-fade` | https://magicui.design/docs/components/blur-fade | entrance reveal (keep content visible at rest) |
| bento-grid | `@magicui/bento-grid` | https://magicui.design/docs/components/bento-grid | feature grid with hover states |
| container-scroll-animation | `@aceternity/container-scroll-animation` | https://ui.aceternity.com/components/container-scroll-animation | hero product shot tilting in on scroll |
| tracing-beam | `@aceternity/tracing-beam` | https://ui.aceternity.com/components/tracing-beam | long-form progress line |
| sticky-scroll-reveal | `@aceternity/sticky-scroll-reveal` | https://ui.aceternity.com/components/sticky-scroll-reveal | pinned steps with changing media |
| parallax-scroll | `@aceternity/parallax-scroll` | https://ui.aceternity.com/components/parallax-scroll | image gallery |
| compare | `@aceternity/compare` | https://ui.aceternity.com/components/compare | before/after slider |
| focus-cards | `@aceternity/focus-cards` | https://ui.aceternity.com/components/focus-cards | card set with hover focus |
| direction-aware-hover | `@aceternity/direction-aware-hover` | https://ui.aceternity.com/components/direction-aware-hover | image hover caption |
| card-stack | `@aceternity/card-stack` | https://ui.aceternity.com/components/card-stack | rotating quotes or updates |
| card-flip | `@kokonutui/card-flip` | https://kokonutui.com/docs/cards/card-flip | two-sided card |
| smooth-drawer | `@kokonutui/smooth-drawer` | https://kokonutui.com/docs/navigation/smooth-drawer | drawer panel |
| cradle-text | `@kokonutui/cradle-text` | https://kokonutui.com/docs/texts/cradle-text | headline word reveal |
| topo-background | `@kokonutui/topo-background` | https://kokonutui.com/docs/backgrounds/topo-background | procedural topographic background |
| flow-field | `@kokonutui/flow-field` | https://kokonutui.com/docs/backgrounds/flow-field | procedural flow-field background |
| shape-hero | `@kokonutui/shape-hero` | https://kokonutui.com/docs/backgrounds/shape-hero | procedural shape hero |
| page transition | `@animate-ui/components-page-transition` | https://animate-ui.com/docs/primitives/animate-ui/page-transition | route change transition |
| animated-number | `@dashboardblocks/animated-number` | https://www.dashboardblocks.com/docs/blocks/kpi | KPI value changes |
| Bklit charts | `@bklit/<chart>` | https://bklit.com/charts/area-chart | animated charts ([stack.md](stack.md) Charts) |

Namespaces as registered in `components.json` below. Items and demo links checked 2026-12-02.

## Consistency guards

- One primitive layer per project. Where a library ships variants, take the Base UI one (ReUI and dashboardblocks through `{style}`). Use Radix or React Aria only when no Base UI variant exists, and record why.
- Animate UI: its `components-base-*` items build on `primitives-base-*`, which import the old `@base-ui-components/react`, a second Base UI runtime. Take only Animate UI items that need no Base UI or Radix (plain `motion` items such as icons, text effects, backgrounds and `primitives-buttons-*`), or Base UI items whose imports are the current `@base-ui/react`. Check with `shadcn view` before adding; otherwise skip it.
- One theme: shadcn's standard variables ([stack.md](stack.md) Theme). Restyle checklist for every imported item:
  - Colours: replace palette classes and raw values (`bg-neutral-900`, `text-blue-500`, `#fff`, `oklch(...)`) with variable classes (`bg-background`, `bg-primary`, `text-muted-foreground`, `border-border`, `ring-ring`).
  - Dark mode: delete `dark:` colour overrides; the `.dark` values handle it.
  - Radii and shadows: `rounded-[...]` becomes the `--radius`-derived `rounded-*` scale; arbitrary `shadow-[...]` becomes the theme's `shadow-*` scale.
  - Fonts: `font-sans` or `font-mono`, no font families in the component.
  - Motion: fixed timings become the theme's duration variables.
  - A need shadcn has no variable for: add one in shadcn style, register it and record why ([stack.md](stack.md) Theme).
- Charts: Recharts and Bklit only. Skip chart items from the other registries. Use a block with charts only after you swap them for Recharts in `ChartContainer` or Bklit.
- Motion: `motion` is the one animation runtime. If an item imports `framer-motion`, change the imports to `motion/react` and drop the dependency. Add no other animation library.
- Reduced motion is mandatory. Each item must follow `MotionConfig` and `prefers-reduced-motion`: no loops, parallax, shimmer or draw-in when reduced. If an item ignores it, wrap it to render the static state when `useReducedMotionConfig()` from `motion/react` is true, so it follows `MotionConfig` and the preview's motion switch. If wrapping cannot stop it, make the smallest patch in the copied file and note it in `docs/design.md`.

## Licences

Checked 2026-11-21. Take free items only; never add Pro items, licence keys or paid templates.

| Library | Licence | Free/paid line |
|---|---|---|
| coss ui | MIT ([LICENSE](https://github.com/cosscom/ui/blob/main/LICENSE)) | Fully free. |
| Magic UI | MIT ([LICENSE.md](https://github.com/magicuidesign/magicui/blob/main/LICENSE.md)) | Registry items are free; Magic UI Pro (pro.magicui.design) is paid and excluded. |
| Kokonut UI | MIT ([LICENSE](https://github.com/kokonut-labs/kokonutui/blob/main/LICENSE)) | Registry items are free; Kokonut UI Pro (kokonutui.pro) is paid and excluded. |
| Aceternity UI | Aceternity Licence ([licence](https://ui.aceternity.com/licence)): end products may be sold or given away; no redistribution of the source files, even modified; no themes or templates for sale | Free items only. Paid items share the registry and return 401; skip them. |
| ReUI | MIT ([LICENSE.md](https://github.com/keenthemes/reui/blob/main/LICENSE.md), [legal](https://reui.io/legal/license)) | Free components, primitives and hooks are MIT. Pro blocks and all templates, even ones marked Free, are licensed materials; excluded. |
| Animate UI | MIT + Commons Clause ([LICENSE.md](https://github.com/imskyleen/animate-ui/blob/main/LICENSE.md)) | Use in apps and sites, including commercial ones. Never sell or redistribute the components themselves. |
| panelui-web | MIT ([LICENSE](https://github.com/panel-ui/PanelUI/blob/main/LICENSE)) | Fully free. Web registry only. |
| dashboardblocks | MIT ([LICENSE.md](https://github.com/LGLabGreg/dashboardblocks/blob/main/LICENSE.md), [licence](https://www.dashboardblocks.com/licence)) | Blocks in the public repo and registry are MIT. Paid items are per named person; excluded. |

Aceternity and Animate UI both restrict redistributing their source. Before you commit their items to a public repo, ask the operator.

## components.json

`{style}` takes `components.json` `style`; use a Base UI style such as `base-nova`. Register the registries the project uses.

```json
"registries": {
  "@coss": "https://coss.com/ui/r/{name}.json",
  "@bklit": "https://bklit.com/r/{name}.json",
  "@reui": "https://reui.io/r/{style}/{name}.json",
  "@dashboardblocks": "https://www.dashboardblocks.com/r/{style}/{name}.json",
  "@animate-ui": "https://animate-ui.com/r/{name}.json",
  "@magicui": "https://magicui.design/r/{name}.json",
  "@kokonutui": "https://kokonutui.com/r/{name}.json",
  "@aceternity": "https://ui.aceternity.com/registry/{name}.json",
  "@panelui": "https://panelui.dev/r/web/{name}.json"
}
```

## Find and add items

- Compare candidates: `pnpm dlx shadcn@latest search @reui @coss -q "data grid" --json`, then read each with `pnpm dlx shadcn@latest view @<registry>/<name>`.
- Before adding, run `pnpm dlx shadcn@latest add @<registry>/<name> --dry-run`, then `--diff` for files that exist. Back up and restore `src/lib/utils.ts` as [stack.md](stack.md) says. Reject an item that overwrites a component you already use; copy only the part you need instead.
- We do not wire the shadcn MCP server or the official shadcn skill. The CLI above covers the same search, view and add steps with no standing context.
