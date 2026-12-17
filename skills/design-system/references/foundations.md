# Design system foundations

Sources: https://www.designsystems.com/color-guides/ · https://www.designsystems.com/typography-guides/ · https://www.designsystems.com/iconography-guide/ · https://www.designsystems.com/space-grids-and-layouts/ · https://www.designsystems.com/5-steps-for-including-motion-design-in-your-system/ · https://www.designsystems.com/guide-to-content-strategy-in-design-systems/ · https://www.designsystems.com/the-future-of-design-systems-is-accessible/ · https://www.designsystems.com/a-system-built-on-parity-how-to-treat-all-of-your-users-equally/

## Use

- Apply the relevant foundation list when defining tokens, components or layouts. Treat article scales/numbers as adaptable defaults when the repo has none. Lines marked `[added]` go beyond the articles.
- Use components.md for semantic token mechanics and cross-platform parity; operations.md for human testing, rollout and governance. Propose team practices without claiming they occurred.

## Color

- Start from brand personality; provide lighter/darker shades, not only full-intensity colors. Distinguish marketing/product usage when serving both.
- Consolidate near-duplicates into a small enumerable palette. Every UI color must resolve to it; use components.md §4 for semantic naming and token-only components.
- Build enough accessible text/control/background combinations, even if not every swatch passes. Declare and test foreground/background pairs with AA or AAA targets; defer numeric contrast thresholds to WCAG.
- Add stable functional meanings (red error, blue information, green confirmation); never reuse status colors for decoration.
- Add use modifiers to hue names so intent is explicit and platform values can change without renaming call sites.

## Typography

- Settle type early with icons/controls; let line-height drive spacing, grid, icon sizes, margins, padding and component heights.
- Balance personality, performance and screen legibility. Reserve an unsuitable distinctive face for display; pair with a readable body/small-text face. Consider native/system stacks when performance dominates.
- Load only justified weights/styles; prefer size changes to another weight. For one or two italic uses, weigh browser-rendered italics against a font download/licensing cost.
- Establish body size and derived line-height, starting around 1.5 × size. Use it as a baseline grid; sizes/line-heights must map to or divide evenly into the grid.
- Cover helper text, labels, body, subheads and headlines with named presets bundling size, leading and weight/style. Tokenize sizes/line-heights and inherit presets; never improvise per component.
- Define viewport/device behavior and choose px/rem/em/vh/vw deliberately. Let display sizes absorb most responsive variation; keep body sizes comparatively stable.

## Iconography

Background only: products here take icons and illustrations from existing free assets, never drawn (`wf:standards` UI Materials).

- Derive base size from the grid (8-based → 16/24/32; inspect whether the grid uses 8 or 10). Draw one common build size and let engineering scale, rather than redrawing every size.
- Add sizes only for complexity: example 24px product/80px marketing. Draw largest first, simplify downward: small sizes keep the metaphor with fewer details, never a shrunk large icon; begin with complex icons to establish rules before X/hamburger/chevron.
- Use brand adjectives to select hard/soft, casual/formal, luxurious/economical, literal/abstract language.
- Use black/one color for product; at most two marketing colors when crucial to brand. Three or more colors belong to illustration.
- Align straight lines/anchors and angled shapes to pixels; do not rotate rectangles off-grid. For organic forms, place points as straight lines then use corner-radius rounding.
- Center the dominant object vertically/horizontally in a fixed optical container, accounting for circles/curves appearing smaller than squares. Set edge padding equal to stroke weight, doubled for a 1px stroke.
- Keep the base set entirely filled or stroked; allow a filled selected-state variant. Stroked icons share weight and gaps ≥ stroke weight; never ship them below 10px with 1–2px strokes.
- Use one corner style (miter/bevel/round) and end cap (round/square); equal corners share radii, concentric inner radii are smaller.
- Keep filled/stroked internal shapes consistent. At 2px stroke, any filled detail is at most 4×4px. Simplify filled variants to read as shadows, not inverted line drawings.
- Use perspective consistently or only where deliberately improving legibility. Draw currency/similar glyphs; do not embed type.
- Preserve editability with boolean union/subtract/intersect/exclude, then union the finished icon for one fill property.
- Name the depicted thing, not its concept: `stopwatch`, not `speed`; keep names short/dash-separated. Encode variants with slashes (`coffee/stroked`, `coffee/filled`). Put conceptual/search terms in descriptions.
- Organize pages by size, frames by category, name order `size > category > file name`.
- Keep exactly one master/version per icon. Collect/audit contributions centrally; others view/recolor instances, not masters.
- Clean exports: no stray shapes/lines, all inside frame, second-person audit before publishing. Use SVG for design/engineering and PNG 1x/2x/3x for external partners.

## Space, grids and layout

- Define measurement, sizing and spacing rules with one declared base and optional half-step. Known bases: 4/5/6/8/10pt; prefer 8pt plus 4pt half-step for icons/small text and a 4pt type baseline (line-heights divisible by 4). The web places text by line-height, not baseline, so the grid governs line-heights and box sizes.
- Avoid excessive indistinguishable steps (12 vs 16 padding) and odd bases such as 5pt: centering a 25px element or scaling 1.5× can split pixels.
- Apply the scale to padding, margins, width and height, not only gaps; align component geometry with the type baseline.
- Choose element-first strict size for predictable buttons/inputs or content-first strict padding with content-driven height for indeterminate table content. State which wins when padding and height conflict.
- Align border accounting between design and CSS: Figma excludes borders; choose `content-box`/`border-box` explicitly (CSS default `content-box`; resets commonly set `border-box`) to avoid 2px discrepancies.
- Specify column count and scale-derived gutters; 12 columns divide into halves/thirds/fourths/sixths. Scope strict modular row+column grids to regions needing them, not an entire fluid page.
- Declare per-surface strategy; combine when useful: adaptive = tailored desktop/tablet/mobile, costly rebuilds; responsive = fluid single build, weaker touch/mouse differentiation; strict = fixed scrollable dimensions where shrinking hurts tables/graphs.
- Retrofit a button then sibling fields before broader migration. Have engineers own enforcement rather than designer policing; record before/after time-saving quotes and milestones/end date so migration finishes.

## Motion

- Audit curves, use (express/focus/inform), moving-object count/choreography, scale/opacity/elevation effects, missing motion and excess motion. Promote repeats; keep one-offs contextual.
- Write principles specific enough for consistency but permissive of new patterns. Distinguish usability from delight; options include Material's informative/focused/expressive × hierarchy/feedback/status/character, IBM productive/expressive, Salesforce contextual personality/branding.
- Define four blocks: duration, ease, start/end effects, multi-object choreography. Keep reusable templates for curves/durations/components.
- Name a duration scale (`t1`–`t5` or Extra Fast/Fast/Normal/Slow/Extra Slow); bundle ease if useful. Derive timing from object/size/distance/count, not one global duration. Article examples:
  - Small buttons/components 100–200ms; page transitions 500–700ms.
  - 100ms per 10% viewport movement.
  - 2–5 objects: 300–400ms; 6–10 objects: 500–700ms.
- Use only 2–3 named curves, such as custom default/ease-in/ease-out; name by timing (`T1-subtle-spring`) or scale (`t1` cubic, `t2` linear).
- Alternatively separate productive (quick/functional/linear) from expressive (emotional/springy). Use expressive animate-in/productive animate-out for modals, toggles, cards and transitions; avoid brand flourish on every functional action.
- Name effects descriptively (`Card-Fade-In`) or expressive onomatopoeia; specify animate-in/out states.
- Choose choreography basis: container-following children; principles (focus/spatial context); narrative (new users 2–3 objects, power users 4–8); accessibility (less intensity, containers rather than elements). Define reduced-motion behavior for every animation `[added]`.
- Supply translatable diagrams and/or text, never video alone: Gantt timeline with color-coded objects, effect/duration/object labels and easing shapes; text opacity 0–100%, scale units/%, elevation z (0,1,2…), x/y or screen-% movement, hex color.

## Content and voice

- Standardize content within component guidelines plus a general style overview. Specify case by type: article examples use title case for nearby short strings (buttons/table headings), sentence case for single/longer strings (modal titles/placeholders).
- Define overlapping terms (delete/discard/remove; export/download/share) in a glossary where users work; compare related terms side-by-side with good/bad examples.
- Make empty states unblock users with needed/useful context before choosing illustrations; document copy beside illustration guidance.
- Define message shapes, voice intensity, apologetic versus factual errors/tooltips, product “we” and user pronouns; avoid per-feature improvisation.
- In confirmations, match the header's leading action verb to the confirm button and define header/confirm/cancel relationships.
- Plan localization early: allow longer strings and type scaling in nav/high-traffic areas; avoid English-length/word-order assumptions and sentence-completion multi-field inputs.
- Keep text outside illustrations, check metaphors across cultures, and give localization its own guide section with examples of broken designs.

## Accessibility

- Build standards into every component/code element from day one and every layer: tested color pairs, behavior and docs. Propagate fixes centrally instead of retrofitting.
- Verify non-mouse use, keyboard-emulated drag/drop and assistive technology. Annotate design specs using top-level-frame checks and action items/reasons, including informative-image alt text, labels and roles.
- Use semantic structure/code, not overlays or widgets as an accessibility strategy.
- Use AI narrowly for controlled charts/infographics or unlabeled images, not subjective/emotional judgments; keep assistive features under user control.
- Include people with disabilities as team members and paid testers throughout design/development; combine human and machine testing. Give the team authority to enforce accessibility and block regressions. `[team practice]`
- Use components.md §6 for cross-platform feasibility, naming, targets and parity release requirements.
