# Components, tokens and design–code parity

Sources: https://www.designsystems.com/a-collaborative-approach-to-defining-components-and-their-features/ · https://www.designsystems.com/building-chimekit-with-atomic-design-and-a-collaborative-process/ · https://www.designsystems.com/how-spotifys-design-system-goes-beyond-platforms/ · https://www.designsystems.com/taking-cues-from-code/ · https://www.designsystems.com/react-containers-some-assembly-required/ · https://www.designsystems.com/the-forge-harrys-approach-to-multi-brand-design-systems/ · https://www.designsystems.com/the-future-of-design-systems-is-complicated/ · https://www.designsystems.com/stack-mirroring-designing-for-code-and-coding-for-design/ · https://www.designsystems.com/the-future-of-design-systems-is-semantic/ · https://www.designsystems.com/white-labeling-putting-the-design-system-in-users-hands/ · https://www.designsystems.com/the-future-of-design-systems-is-automated/

## Use

- Apply the relevant list when defining components, tokens, themes or tooling. Treat source implementations/scales as examples, not mandates for every product.
- Use foundations.md for visual/content/accessibility rules; starting.md §4 for system layers; operations.md for contribution gates, ownership, docs, change management and adoption. Draft/propose `[team practice]` work without claiming it happened.

## 1. Purpose, anatomy, API and states

- Define concept → one-sentence purpose → name → usage → do/don't examples (including the case requiring a new component) before detailed design. Let rationale drive naming/functionality and outlive visual shape/code changes.
- Check whether an existing component owns the purpose. Separate lookalikes with different jobs: modal confirmation, unchangeable informational prompt, trigger-relative popover. Give a genuinely new purpose its own entity/rationale rather than deleting a modal's button; similar props may be duplicated when independent purposes require it.
- Record justification, alternatives, trade-offs and final decisions with design/behavior. State limits plainly, without “sometimes/in general/mostly” hedging that hides applicability. When an adopter hits a wall, have them report it and refine the rationale.
- Outline glossary, anatomy, variants, states, property combinations, names, platform specs and accessibility before detailed design. Specify disabled/focus/loading/empty treatment or explicit “none.”
- Ask actionability, text-line limits/truncation/max items, disabled treatment and general content rules; consider what else a banner may need to hold.
- Record platform implementation differences explicitly; code view alone misses differences such as shadow rendering. Review content flexibility beyond today's content, not polish alone.

## 2. Composition

- Settle grid, spacing, fonts, colors, shadows and atoms before templates/pages; use foundations.md. Maintain named screen templates as first-class system parts.
- Split a component into subcomponents once you keep adding prop after prop. Declare layers: base pieces that cannot decompose further and opinionated composites that arrange them (Forge); templates and pages sit above them (atomic design). Allow as-is use, independent documented subcomponents or custom assembly.
- Compose layout/orientation changes rather than multiplying variant combinations; use properties for arranged content variations. Keep reusable functional parts centered on actions (click/type/input/search), without predicting a mega-menu years ahead.
- Use Forge-style layered assembly when brands need distinct UX: one cart can compose Popup, another SidebarModal, sharing CartProducts/Button while choosing their own pricing section.
- Separate interaction/accessibility from presentation (§7). Headless structure and themed sublayers let one structural fix reach every brand; do not copy behavior into each styled component.
- Do not treat a finite atomic model as the only permitted organization or make every structural change require a fork.

## 3. Mirror design, code and docs

- Match design-layer names, nesting and order to the component/markup tree; keep child masters independently instanced. Avoid “Frame 427/Group 12/copy” names.
- Represent every code prop/option in design (a toggle may suffice), or document why not. Mirror library boundaries/dependencies to packages: e.g. shared Core plus Web/Native.
- Agree on one model/namespace across design, platforms and documentation, including deliberate `border-radius` versus `cornerRadius` vocabulary. Use the same token word for the same prop concept.
- Componentize the same type/color decisions in design and code; mirror all three environments, not a privileged source with neglected followers.
- Review design/code changes together. Use detached-copy overlays/blend mode to reveal visual differences and reviewed branches/merges for central files.
- Synchronize tokens mechanically via variables/APIs with one design↔code path; keep names diffable. Figma REST/Plugin APIs and Encore generation are examples, not required tools.

## 4. Semantic tokens

- On the default stack, the semantic layer is shadcn's theme variables, and spacing and type use Tailwind's scale; follow [stack.md](stack.md) Theme and add no custom token names. The guidance below covers projects off the stack and the reasoning behind it.
- Extract small repeatable radii, sizes, typography, colors, spacing and shadows as platform-independent decisions with exactly one definition site. Use tokens to prevent a consolidated palette expanding again.
- Reference base tokens from semantic tokens rather than duplicating values. Components resolve values through tokens, never raw hex/px/magic numbers; names state roles (`primary`, `text`, `borders`, `pageBackground`, `navBackground`), not `grey200Border`.
- Start taxonomy with action and alert color groups when appropriate; document ordered scale steps and aliases, pairing type sizes/leading. Example scales:
  - Space `[0,8,16,24,48,64]`, with tiny/small/base/large/xlarge aliases.
  - Type `[8,14,17,19,24,32,44]` px with matching line-heights; breakpoints `[32,48,64,80]` em.
- For end-user theming, make CSS custom properties the single source and let JS read them with `var(--primary)` rather than duplicate values.
- Use modes for light/dark, language and screen size instead of component variants, extra libraries or bespoke plugins. Variables can represent reusable strings/easings as well as tokens.
- Off the stack, use starting.md §4's highest-fitting token layer; keep prop/token vocabulary aligned (§3).

## 5. Themes, brands and white-labeling

- Keep building blocks in code and customer theme in data; fetch/merge runtime overrides over the base (`merge(theme,userTheme)` into ThemeProvider is the article's example). Verify the base works with zero overrides.
- Validate stored theme shape before rendering; the article uses a GraphQL schema. Keep overridable values tokenized, with a small explicit prop allowlist rather than arbitrary styling/internals access.
- Separate inherited theme values from permitted overrides: e.g. Heading inherits family/size/weight/leading/margin/color but only permits fontFamily/textAlign overrides.
- Prefer validated theme tokens and allowlisted overrides. The article adds a global-CSS escape hatch and warns it opens XSS; if users must supply CSS, expose CSS variables so it stays on-system and validate it as CSS `[added]`: HTML sanitizers such as DOMPurify do not check CSS.
- For genuine multi-brand needs, allow different layouts/UX through composition and themed headless sublayers, not only color/font changes. Render supported themes from shared components rather than hard-coded brand components.
- Keep brand assets/colors/icons/utilities in shared Core, with product libraries above it.
- Allow deliberate local systems/forks on the core; give useful patterns an upstream route rather than treating all divergence as drift.

## 6. Cross-platform cohesion and parity

- Audit iOS/Android/web/other surfaces before fixing shared APIs; capture desktop space, TV distance, Watch density, input and screen constraints. Obtain platform sign-off on §1's common outline.
- Unify variant hierarchy (e.g. primary/secondary/tertiary), size framework and names. Agree non-negotiables while documenting platform-specific focus, gesture, density and usage differences; aim for cohesion rather than identical pixels or total independence.
- Judge feasibility on all platforms before building; choose platform versus system parity deliberately. Use neutral shared component names (iOS navigation bar/Android app bar → header), with decision trees/cheat sheets for equivalent choices.
- Tap targets at least 44×44 (iOS) and 48×48 (Android); Lyft chose 48×48 on both to fit its 8pt grid.
- Give each component one project lead and named design/engineering platform reviewers; limit simultaneous cross-platform projects. Create tasks for both platforms before work and capture code differences in the spec.
- Where helpful, add a shared subsystem between core and specialist systems; absorb complexity centrally and permit local patterns without forking the shared API.
- Track legacy/unmigrated surfaces and missing parity as owned bugs, prioritized over roadmap work; catch the other platform up when only one migrates.
- Announce readiness only after design, Android and iOS are complete in the cited multi-platform workflow. Use foundations.md for accessible behavior/testing.

## 7. Headless behavior

- With the default stack, Base UI (under coss ui) already supplies these primitives; use them before writing hooks ([stack.md](stack.md)). The rules below apply when you must write one.
- Reuse no-UI primitives for keyboard/mouse, RTL, orientation and ARIA; keep behavior, accessibility and visuals separate. Zendesk's example targets WAI-ARIA Authoring Practices 1.1 and offers hooks plus thin render-prop wrappers; do not require a styled package just for behavior.
- Return state and prop getters: `useTabs()` → selectedItem/focusedItem/getTabProps/getTabListProps/getTabPanelProps; spread getters onto consumer elements so ARIA stays shared.
- Require identifiers only: `getTabProps({item,index,focusRef})`; item is unique string/number, index maps generated tab/panel IDs, focusRef identifies focus target. Match item/index in `getTabPanelProps({index,item})`.
- Compose override/default event handlers in order until `preventDefault()`; let consumers cancel without forking, not silently replace internal handlers.
- Let consumers own refs explicitly (`useTooltip({tooltipRef})`, then spread ref with getTooltipProps); avoid inaccessible hidden hook refs.
- Document the API and examples for every state/getter, not only demos.

## 8. Automation

- Automate repeated asset generation/compression, flows, design-to-HTML and spec tables; generate prop tables from source components rather than screenshots/manual copies.
- Put accessibility checks inside existing designer/developer/PM/QA workflows, and visual regression/diff checks before library merges.
- Use AI suggestions with parsable files/existing components and review against tokens/components; never invent a component where one fits or outsource the customer problem/judgment to a generator.
- Automate mechanical review, branching/merging and schema checks; keep system-inclusion judgment human. Fix names/tokens/metadata before buying automation; poor inputs undermine results.
- Lower token-management barriers with suitable turnkey tooling or maintained code/Git/audits/automation, retaining one sync path (§3).

## 9. Route governance

- Use operations.md §1–3 for two review gates, candidate criteria, contribution phases, owners and change safety. Use §5 for re-audits/feedback; keep proposals/iterations distinct from the delivery backlog.
