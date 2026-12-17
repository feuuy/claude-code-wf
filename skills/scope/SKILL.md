---
name: scope
description: Turn new features and unclear product requirements into a confirmed one-page spec before planning or code. Use for feature ideas and product requirements; bugs and hotfixes go to wf:fix.
---

1. Before questioning, run only explorer tracks a spec decision needs: repo context (README, `docs/product.md`, `docs/specs/`, nearby code, Context7 for involved libraries) and/or comparable products (web). Run independent tracks in parallel. Meanwhile ask only about goals, preferences and constraints research cannot answer. Read requested reports before another round or the spec.
2. Ask through the question tool; as a TARS-started Lead (`wf:lead`), first collect every explorer report, then stop `waiting-operator` with `questions` (`wf:lead`), and continue on the answer. Ask only what changes the spec; skip what research or the repo answers. Topics: goal/beneficiary; users, roles, devices, languages; deadline, budget, hosting, existing systems, compliance (GDPR for EU clients); data/integrations, owners, formats, volumes, failures; edge cases; non-goals; observable acceptance; copy/image/translation suppliers; editors, deployers, on-call owners, staging versus production-only (default: production only).
3. After each round, summarize changes in two or three lines; record unresolved assumptions.
4. Write about one plain-language page (roughly 60 lines) at `docs/specs/<slug>.md`; follow `wf:standards` Docs for lifecycle. For UI work, include key copy (headings, CTAs, empty/error states) per `wf:copywriting`:

```markdown
# <Title>

## Goal
## Non-goals
## Users
## Acceptance criteria
- [ ] <observable, checkable>
## UI copy (UI work only)
## Constraints
## Integrations and failure behavior
## Assumptions
## Open questions
(must be empty before planning)
```

5. Before asking for confirmation, map each criterion to a runnable check, resolve architecture-changing questions and list every assumption. As a TARS-started Lead (runner), commit the draft spec on a `docs/<slug>` branch (in a worktree, per `wf:build`) and push it, so TARS can publish it (`review` in `wf:lead`). Then run the doc review (`wf:lead`) on the draft and get confirmation (TARS, or the operator for a new product or major feature: reserved list in `global/AGENTS.md`) before planning or coding, then run `wf:plan`.
