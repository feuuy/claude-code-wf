---
name: design-system
description: Auditing, starting and evolving a design system, from designsystems.com - tokens, foundations, component APIs, theming and governance. Use when creating or changing tokens or shared components, auditing a UI for consistency, or deciding how a design system should grow.
---

# design-system

Source: Figma's publication https://www.designsystems.com; references paraphrase its articles, and [stack.md](references/stack.md) sets the default stack. Coverage audit: `docs/design-system-audit.md`.

## Route

- Use for token/shared-component changes, UI consistency audits and system evolution. Load only the needed reference:
- Single token edit: go straight to [components.md §4](references/components.md#4-semantic-tokens), inspect affected usages, update the existing definition and stop.
- [stack.md](references/stack.md): the default stack (shadcn registries, Recharts in `ChartContainer`, Bklit, Motion) and when to use each.
- [registries.md](references/registries.md): the seven free component registries (coss ui, ReUI, dashboardblocks, Animate UI, Magic UI, Kokonut UI, Aceternity UI), a per-job comparison, consistency guards, licences and the `components.json` snippet.
- [foundations.md](references/foundations.md): color, type, icons, spacing, grids, motion, UI copy and accessibility.
- [components.md](references/components.md): APIs, variants/states, composition, naming, semantic tokens, theming, multi-brand, cross-platform, headless behavior and tooling.
- [starting.md](references/starting.md): starting, inventory, first priorities, layers and public systems to study.
- [operations.md](references/operations.md): contributions, extending versus one-offs, changes/retirement, documentation, adoption metrics, communication, rollout and maturity.
- Delegate audits/usage scans to the explorer under `wf:lead` Delegation; the lead decides what enters the system.

## Core checklist

- A provided design's exact values override this checklist's defaults (palette consolidation, spacing steps): map them into the existing system by role without changing them. Build on the default stack ([stack.md](references/stack.md)), styled to the design, before adding components.
- For small changes, inspect only affected parts; reserve system-wide audits for system-wide work. Otherwise audit existing tokens, type, colors, icons, spacing and components; count repeats and one-offs. Extend the existing system, except in a `wf:design` new design or redesign, which starts clean from its discovery (brand to keep, design principles) and registry gate, with no one-off blocks in app UI (marketing: advisory, `wf:design`). Outside `wf:design`, keep single-use parts local until reuse is proven.
- Settle foundations by dependency: typically type with spacing, then color, icons and components. Keep the palette consolidated with meanings, type scale short and spacing stepped on one base unit.
- Follow [components.md §4](references/components.md#4-semantic-tokens) for token definitions, semantic naming and consumption.
- Define component purpose, anatomy, states and API before code. Compose smaller parts; reuse token vocabulary in props. Keep concept names consistent across design, code and docs.
- Check every usage before changing/extending a token or component; preserve original cases and document changes.
- Document each part in the repo's design docs (`docs/design.md` here): purpose, use/avoid guidance, states, tokens and code link.
- Include declared foreground/background pairs and contrast targets, visible focus, keyboard behavior and interactive labels in the definition.
- Run relevant reference checks and fix gaps before review.
- Propose human practices (reviews, newsletters, office hours, metrics); never simulate them. Adapt article numbers/scales to the product; repo values win.
