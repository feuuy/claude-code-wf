# designsystems.com coverage audit

Audit of `skills/design-system` against every article on https://www.designsystems.com, accessed 2026-11-20.

The site has no sitemap (`/sitemap.xml` returns 404). The article list came from the Gatsby page data: `/page-data/index/page-data.json`, `/page-data/sections/<section>/page-data.json` for its four sections, and the static queries under `/page-data/sq/d/`. This gave 38 articles and 2 non-article pages. Every article was read in full.

Status: **covered** means the references hold its useful guidance; **partial** means a useful point was missing; **filler** means it has nothing an agent would act on. Files: F = foundations.md, C = components.md, S = starting.md, O = operations.md.

## Getting Started

| Article | Status | Action |
|---|---|---|
| [5 steps for including motion design](https://www.designsystems.com/5-steps-for-including-motion-design-in-your-system/) | covered | F Motion; reduced-motion line marked `[added]` |
| [Color guides](https://www.designsystems.com/color-guides/) | covered | none |
| [Guide to content strategy](https://www.designsystems.com/guide-to-content-strategy-in-design-systems/) | covered | none |
| [How a small team built Figma.com's design system](https://www.designsystems.com/how-a-small-team-built-figma-dot-coms-design-system/) | covered | none |
| [Iconography guide](https://www.designsystems.com/iconography-guide/) | partial | F: added "small sizes keep the metaphor with fewer details" |
| [Six myths holding you back](https://www.designsystems.com/six-myths-holding-you-back-from-embracing-design-systems/) | filler | S §1: cut the restating line |
| [Space, grids and layouts](https://www.designsystems.com/space-grids-and-layouts/) | partial | F Space: added "web places text by line-height, not baseline" |
| [Typography guides](https://www.designsystems.com/typography-guides/) | covered | SKILL.md: fixed foundation order to settle type early |

## Design & Development

| Article | Status | Action |
|---|---|---|
| [A system built on parity](https://www.designsystems.com/a-system-built-on-parity-how-to-treat-all-of-your-users-equally/) | covered | C §6: Lyft's 48×48 stated as its choice, not a rule |
| [Building ChimeKit with atomic design](https://www.designsystems.com/building-chimekit-with-atomic-design-and-a-collaborative-process/) | covered | none |
| [How Pinterest measures adoption](https://www.designsystems.com/how-pinterests-design-systems-team-measures-adoption/) | covered | O §5: merged collection lines |
| [How Spotify's design system goes beyond platforms](https://www.designsystems.com/how-spotifys-design-system-goes-beyond-platforms/) | covered | none |
| [React containers](https://www.designsystems.com/react-containers-some-assembly-required/) | covered | C §7: note that Base UI already supplies headless primitives |
| [Stack mirroring](https://www.designsystems.com/stack-mirroring-designing-for-code-and-coding-for-design/) | covered | none |
| [The Forge: Harry's multi-brand approach](https://www.designsystems.com/the-forge-harrys-approach-to-multi-brand-design-systems/) | partial | C §2: fixed layers (Forge has two; templates/pages are atomic design) |
| [The future is accessible](https://www.designsystems.com/the-future-of-design-systems-is-accessible/) | covered | none |
| [The future is automated](https://www.designsystems.com/the-future-of-design-systems-is-automated/) | covered | none |
| [The future is complicated](https://www.designsystems.com/the-future-of-design-systems-is-complicated/) | covered | none |
| [The future is semantic](https://www.designsystems.com/the-future-of-design-systems-is-semantic/) | covered | none |
| [White-labeling](https://www.designsystems.com/white-labeling-putting-the-design-system-in-users-hands/) | partial | C §5: fixed CSS-injection line (article warns of XSS; keep overrides on CSS variables) |

## Operations

| Article | Status | Action |
|---|---|---|
| [5 tips from an Airbnb designer](https://www.designsystems.com/5-tips-from-an-airbnb-designer-on-maintaining-a-design-system/) | covered | none |
| [About Wonder Blocks (Khan Academy)](https://www.designsystems.com/about-wonder-blocks-khan-academys-design-system-and-the-story-behind-it/) | partial | S §2: added scorecard-then-test-in-screens; O §1: guilds were dropped |
| [A collaborative approach to defining components](https://www.designsystems.com/a-collaborative-approach-to-defining-components-and-their-features/) | covered | C §1: added the adopter "hits a wall" feedback loop |
| [Building a design system one brick at a time](https://www.designsystems.com/building-a-design-system-one-brick-at-a-time/) | covered | S §3: fixed icon-delivery history |
| [Build trust with a cross-functional approach](https://www.designsystems.com/build-trust-by-taking-a-cross-functional-approach/) | covered | O §2: added shared-tax framing and hack-day prep |
| [Design systems are everybody's business](https://www.designsystems.com/design-systems-are-everybodys-business/) | covered | O §8: added "coherent, not consistent" |
| [How Thumbtack structures their design system](https://www.designsystems.com/how-thumbtack-structures-their-design-system/) | covered | S §4: cut an unsourced "page sections" line |
| [How to govern a design system](https://www.designsystems.com/how-to-govern-a-design-system/) | covered | none |
| [Keeping contributions in check](https://www.designsystems.com/keeping-design-system-contributions-in-check/) | partial | O §2: steps are mandatory; added the shared component matrix |
| [Productizing your design system](https://www.designsystems.com/productizing-your-design-system/) | covered | O §1: product teams are the primary contributors |
| [Starting a newsletter](https://www.designsystems.com/starting-a-newsletter-is-the-best-thing-you-can-do-for-your-design-system/) | covered | O §6: link each item to its docs; merged cadence lines |
| [The case for an open design system](https://www.designsystems.com/the-case-for-an-open-design-system/) | covered | O §3: merged versioning lines; Workday is from this article |
| [The spectrum of maturity](https://www.designsystems.com/the-spectrum-of-maturity-for-design-systems/) | covered | O §7: dropped a "matrices" claim not in the article |
| [Why we build design systems: an agency's perspective](https://www.designsystems.com/why-we-build-design-systems-an-agencys-perspective/) | covered | S §1: added project post-mortems |

## Schema by Figma

| Article | Status | Action |
|---|---|---|
| [Schema London 2022](https://www.designsystems.com/schema-london-2022/) | covered | S §7: DTCG line updated (stable spec since 2025) |
| [Schema New York 2022](https://www.designsystems.com/schema-new-york-2022/) | covered | C §2: added "prop after prop" as the split trigger |
| [Schema Tokyo 2022](https://www.designsystems.com/schema-tokyo-2022/) | filler | none; talk blurbs only |
| [Taking cues from code](https://www.designsystems.com/taking-cues-from-code/) | covered | none |

## Other pages

| Page | Status | Action |
|---|---|---|
| [Open to all](https://www.designsystems.com/open-design-systems/) | directory | S §8 now points here instead of an outside link list |
| [Typography](https://www.designsystems.com/typography/) | no content | removed from F Sources |

## Other changes

- Removed filler: O "Use" routing line, O §9 and S §8's outside link list. Merged duplicate lines in O §2, §3, §5 and §6. operations.md went from 121 to 110 lines.
- F no longer claims to add no outside guidance; lines that go beyond the articles are marked `[added]` or `[updated]`.
- Added `references/stack.md` (shadcn/ui with coss ui, Recharts in `ChartContainer`, Bklit, Motion). The site does not cover stack choice.
- Added `references/registries.md`: seven free shadcn registries ranked equally, a per-job comparison, consistency guards and licences. The site does not cover this either.

Summary: 38 articles: 30 covered, 6 partial (now fixed), 0 missing, 2 filler.
