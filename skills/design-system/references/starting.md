# Starting, auditing and structuring a design system

Sources: https://www.designsystems.com/six-myths-holding-you-back-from-embracing-design-systems/ · https://www.designsystems.com/why-we-build-design-systems-an-agencys-perspective/ · https://www.designsystems.com/about-wonder-blocks-khan-academys-design-system-and-the-story-behind-it/ · https://www.designsystems.com/how-a-small-team-built-figma-dot-coms-design-system/ · https://www.designsystems.com/building-a-design-system-one-brick-at-a-time/ · https://www.designsystems.com/schema-london-2022/ · https://www.designsystems.com/how-thumbtack-structures-their-design-system/ · https://www.designsystems.com/schema-new-york-2022/ · https://www.designsystems.com/the-case-for-an-open-design-system/ · https://www.designsystems.com/open-design-systems/ · https://www.designsystems.com/schema-tokyo-2022/

## Use

- Apply these lists for system scope, inventory, initial release and architecture; use operations.md for ongoing governance, communication, rollout and adoption.
- Adapt case-study numbers/tools to the product; they are examples, not benchmarks. Propose organizational actions as `[team practice]`; do not simulate them.

## 1. Decide why and when

- Start at any organization size, choosing goal-oriented techniques for efficiency, consistency and collaboration rather than fashion/perfection.
- Identify a recurring concrete cost (inconsistent UI, slow assembly, support explanations, inaccessible colors), named long-term system/product owners, design/engineering co-sponsors and a first slice with customer-visible benefit.
- Inspect operating-model failures and maintenance capacity before requesting major investment; find engineering/leadership allies. Treat staffing as strategy, adoption and cross-team connection, not just component production.
- Evaluate reuse/open-source fit first. Study public systems without copying their brand/users/goals; customize adopted systems to the organization.
- For agency work, scope stakeholder access, immersive kickoff and onboarding of new participants; include multiple disciplines/client levels in reviews. Prioritize extensibility and hand over technical/aesthetic recipes, templates, guidebook and ownership rather than one finished page. Post-mortem each project and revisit usage later.

## 2. Audit first

- Score each existing element with a written reason per grade, then converge by testing candidates in real screens (Khan). Inventory before designing a style guide/library; collect screenshots side-by-side in one board/document for asynchronous comparison.
- Cover all product/marketing/brand surfaces and supported platforms (web/iOS/Android/Windows), including typefaces/styles, colors/semantic use, spacing/padding/line-heights/sizes, grid/columns/layouts, icons/illustrations, buttons/links/variants, modals/tables/dropdowns/date pickers, focus/accessibility and other states.
- Count values, duplicates, usage and one-offs as the baseline/argument; merge near-identical styles, keep single-use components local and decompose large repeats into recombinable parts. Example: Figma.com's 12 heading sizes became H1–H6, one size per level.
- Rank by dependency: more dependents means earlier foundation work. Research existing successes/failures in component creation, comprehension, adoption and release before changing them (Farfetch).
- Re-audit with engineering after the initial system and before rollout; collect real-use failure reports such as restrictive layouts/missing type roles.
- Compare docs to code, including default path, escape hatch, maintainer notices, changelog and versioning. Use operations.md §5 to identify repeated workarounds/local components for promotion.

## 3. Ship the smallest useful release

- Sequence low-effort/customer-benefit wins: type, color, icons. Follow foundations.md for consolidated scales, functional colors, tokenization and icon consistency.
- Consider system fonts when load performance outweighs custom typography. Choose a clean icon delivery path; PlanGrid first swapped image assets behind its CSS mapping, then moved to inline SVG bundled with JS.
- Define the delivery container early so non-experts can assemble a standard page and universal changes happen once; Figma.com's example used Contentful.
- Start with a small producer/developer/designer team covering facilitation, code/CMS and refined/gap-filled components. Time-box bootstrap work only with organizational support.
- Deliver one type scale, semantic palette, icon set/delivery, code variables, usable assembly library, named owner, next-slice list and at least one measured before/after.
- Ship/measure with hard data and sales/support quotes (demo ease, fewer icon explanations); use evidence to secure permanent capacity and platform expansion.
- Roll out in stages (e.g. primary font before key-flow hierarchy), not a big bang. Budget for the final 80%: focus/state specs, shared library/update process, missing components such as popovers/tables and support responses to change.
- Justify deliberate deviations, ask whether they recur and promote repeated demand; do not design every component before shipping.

## 4. Structure and layers

- Choose abstraction layers deliberately: shared tokens (colors/type/radius/space/size/shadow) → atomic utility CSS → accessible common components. Document that moving upward trades granularity/flexibility for quality/productivity.
- Route unsupported needs downward: missing component → utility layer; insufficient utilities/native platform → tokens. Support partial adoption with updates, rather than requiring all layers.
- Share values across native/web from one source. Keep docs/code connected in one repository or through an API; a monorepo or GraphQL bridge is an example, not a requirement.
- Prefer one UI framework where possible; do not build unnecessary cross-framework components.
- Layer separable concerns: default styled Modal over unstyled usability ModalCurtain; add commonly requested lower-layer behavior upward. Use components.md §2/§7 for composition/headless APIs.
- Layer tokens up to the needs of the product; Adobe's example has three tiers: button-cta-background-color → cta-background-color → blue-400. Consume the highest fitting layer. On the default stack, stop at shadcn's semantic variables ([stack.md](stack.md) Theme); add no component-level tier.
- Attach escape hatches at natural boundaries, not endless props or unrelated merged implementations. Allow image/caption replacement independently; do not bury a color-picker grid in a text dropdown.
- Document the happy path prominently, escape hatch subtly and when to ask maintainers. Make correct use easy and misuse inconvenient but possible; collect deviations as future-feature signals.
- Separate functionality and visual styling so either changes independently. Name the system and give it a home for principles, illustrations, copy style and how the team works.

## 5. Establish ownership

- Use operations.md §1 for council/sign-off, principles scorecards, cross-functional collaboration and permanent staffing; §2 for contribution paths and §6 for visible decisions/feedback.
- Schedule changes inside product efforts with PMs, rather than detached annual plans; require engineering participation and explicit capacity.
- Treat maintenance as ongoing, not the end of a bootstrap, component factory or unowned volunteer allocation.

## 6. Open deliberately

- Nurture early ideas; open a minimum lovable system as adoption grows, rather than opening only for free labor.
- Decide what stays private; increase appropriate access through cloud design files, source hosting, readable specs/docs, open discussion channels and sprint demos.
- Invite diverse perspectives and continuous accessibility/internationalization/testing expertise. Let imperfections surface through a clear issues/contributions route rather than hiding flaws.
- Before opening, follow operations.md §3 (Change safety, versions and retirement).
- Use operations.md §6 (Communication/trust) for demos, feedback and announcements.
- Adapt openness to goals; for public-sector/multi-organization systems, include many stakeholders and non-designers. Use operations.md §8 for audience readiness; public release is optional.

## 7. Schema practices

- Co-create roadmaps with the community; use cross-disciplinary sentiment research to derive goals. Treat buy-in as influence from practitioners to VPs; guide rather than enforce.
- Combine usage data with judgment when evolving a small initial system; use operations.md §5 rather than insertion counts alone.
- Use the DTCG token format for portability (the 2022 talk noted no standard yet; DTCG published a stable spec in 2025) `[updated]`; plan onboarding tooling for large rollouts, and branching/contribution tooling for broad releases.
- Structure libraries/production/delivery to sustain rebrands and concurrent systems when necessary; Qonto's three-month/two-active-system example is not a deadline or mandate for parallel sets.
- Define users/use cases beyond the immediate product team; document thought processes alongside conventional components to support innovation.
- Use components.md for properties mirroring code and splitting oversized components; use §2's research audit before changing a mature setup.


## 8. Public systems to study

- Browse https://www.designsystems.com/open-design-systems/ for open Figma systems; study, never copy, their brand, users or goals.
