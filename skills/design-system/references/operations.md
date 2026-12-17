# Design system operations

Sources: https://www.designsystems.com/how-to-govern-a-design-system/ · https://www.designsystems.com/productizing-your-design-system/ · https://www.designsystems.com/build-trust-by-taking-a-cross-functional-approach/ · https://www.designsystems.com/the-spectrum-of-maturity-for-design-systems/ · https://www.designsystems.com/keeping-design-system-contributions-in-check/ · https://www.designsystems.com/5-tips-from-an-airbnb-designer-on-maintaining-a-design-system/ · https://www.designsystems.com/design-systems-are-everybodys-business/ · https://www.designsystems.com/how-pinterests-design-systems-team-measures-adoption/ · https://www.designsystems.com/starting-a-newsletter-is-the-best-thing-you-can-do-for-your-design-system/ · https://www.designsystems.com/building-chimekit-with-atomic-design-and-a-collaborative-process/ · https://www.designsystems.com/a-collaborative-approach-to-defining-components-and-their-features/ · https://www.designsystems.com/building-a-design-system-one-brick-at-a-time/ · https://www.designsystems.com/about-wonder-blocks-khan-academys-design-system-and-the-story-behind-it/ · https://www.designsystems.com/the-case-for-an-open-design-system/ · https://www.designsystems.com/how-thumbtack-structures-their-design-system/ · https://www.designsystems.com/why-we-build-design-systems-an-agencys-perspective/

## Use

- Treat case-study numbers/tools as contextual examples. For `[team practice]` meetings, research, publications, staffing, approvals and organizational decisions, draft/prepare/propose; never claim they happened.
- Use components.md for component rationale/API and foundations.md for visual/content/accessibility rules. Treat the system as an evolving product with maintenance, not a launch-and-finish project.

## 1. Governance/intake

Governance processes below (weekly sessions, review gates, named owners and councils) are optional and only for systems with separate consumer teams.

- Govern change rather than freezing the library; balance creative freedom and structure through user feedback, not ego, gatekeeping or forced conformity.
- Establish current published patterns/components as status quo. Verify Figma, Git and documentation alignment/bidirectional links before reviewing proposals; use components.md §3 for parity.
- Let anyone propose (designer/developer/copywriter). First check docs: reuse an existing solution or clarify guidance where sufficient; then contact maintainers.
- Ask: What is the use case? Why do existing parts fail? Which properties/variables are needed? How could other apps/teams use this?
- Require proposal evidence: full use case/current examples; proposed fix preserving original purpose/cases; correctly applied foundations and affected parts; research/prior art from other systems.
- Map Discover (audit/requirements) → Define (taxonomy/properties/variations) → Design (reuse/requirements) → Deliver (stakeholder review/iteration/sign-off/publication).
- Run an open weekly multidisciplinary proposal session; collect current applications and have participants try the change in their own cases. Consolidate with at least one developer for types/states/options and relevant copy/other specialists. Set broader applicability in the shared playground before implementation. `[team practice]`
- Use the Figma component page as Definition of Ready: name, user story, anatomy, types/states/options, tokens/variables and phone/desktop/grid/overlay breakpoint behavior. Link from ticket or component README.
- Define two distinct weekly gates, as in ChimeKit: designer “Design System Review” for standard versus iterate; design-owner/PM/dev-owner council “Component Review” for entry into the code library. Publish entry criteria and give proposals/iterations a home separate from the backlog. `[team practice]`
- Judge candidates on foundation compliance/justified exceptions, clear use cases/states and flexibility for future content; never accept an extension that changes a component's rationale.
- Make product-team designers and developers the primary contributors; the system team curates. Name system lead, component design owners, platform dev owners and product champion; involve research/marketing and make Design accountable with cross-functional support. For product-style operation, dedicate design/engineering/PM resources with roadmap/backlog/planning/stand-ups/retros. `[team practice]`
- Map affected/influential roles, teams and organizations; research primary users qualitatively/quantitatively before priorities. `[team practice]`
- For cross-platform councils, include design leads and engineering representatives per platform; let anyone propose and obtain each platform's design sign-off before implementation (PlanGrid model).
- Write principles and a reasoned scorecard; use them for daily decisions and an explicit final tie-breaker (Khan used its design VP). Khan tried bootstrap guilds (visual/interaction/operations) and later dropped them for permanent owners. `[team practice]`
- Make engineering participation official; pair design/development through shared files, tracked requirements and design review of component PRs. Fund permanent ownership rather than volunteer-only/20% time; Khan's eventual model used infrastructure engineers and 2–3 scheduling/prioritizing designers. Schedule work with PMs inside real product timelines. `[team practice]`
- Record decisions/rationale, delivery team/sprint and business communication; do not leave governance only in calls.

## 2. Contributions

### Decide scope

- Use existing when it solves the case; improve docs if unclear.
- Extend when the original rationale/cases remain valid and all known applications still work.
- Create core only when no existing solution fits and other teams can apply the presentable use case; state reuse in one sentence.
- Keep one-feature work team-local/one-off; test broader applicability before promotion. A more robust team component may replace core after validation.
- Distinguish delivered contribution (DoR may suffice) from compliant/reusable contribution (docs, usage/non-usage examples, sometimes extra types/features). Track missing attributes instead of blocking all product delivery.

### Phase the work

- Consolidate: verify need/quality, attempt existing solutions, present the use case, identify impacted components, apply fundamentals and examine related solutions before delivery. Make these steps mandatory, even for regular contributions; order them by phase and phrase them as questions, e.g. "Have you tried existing components?"
- Deliver: provide anatomy/naming, tokens, states/options/types, viewport behavior and the alignment-meeting Figma record. A design-only component can suffice for the handoff to development; attach/link the DoR (§1).
- Achieve compliance after delivery: docs, do/don't and live-copy examples, remaining accessibility/features; designers refine auto layout/booleans/enums for publication and developers add remaining adopter guidance/features.
- Track every contribution in a shared, visible component matrix (phase, owner, missing attributes) so bottlenecks show; defer compliance only when the gap is listed there, never silently. Embed the checklist in the starting design template and refine it with users.
- Ensure contributors can see their work enter the system; review isolated branches/forks/local patterns for upstream adoption. Keep the smallest robust component set covering broad cases.
- Build ownership via embedded engineers, rotations, hack days, office hours, one-on-ones and demos. Atlassian examples: 1–3 month rotations, 15–20% extra component time, monthly hack days documenting patterns to 80–90%. These are options, not quotas. Before hack days, share the pattern list and a guideline template. `[team practice]`
- Queue requests in tickets, prioritize weekly with design-lead approval, update affected templates and give engineering partners subtasks: one paragraph/screenshot for simple changes, spec for complex. Frame borrowed engineers as a shared tax every team pays for the common benefit. `[team practice]`

## 3. Change safety, versions and retirement

- Scan every change's dependencies: product surfaces, other platforms, docs, education/training, marketing, sales and other affected teams. Visual/accessibility/bug fixes are not exempt.
- Test contributions separately and QA before the master library. Synchronize design library/code/docs in one change; record before/after, rationale and adopter actions from intake/DoR, then communicate to all affected stakeholders (§6).
- For external consumers, provide identifiable versioned UI/production components with stability/performance and self-serve documentation.
- Vet replacement for broader robustness; continuously audit duplicates/unused parts. Retire obsolete library/docs entries once replacement/retirement is decided, rather than accumulating old/new indefinitely.
- Publish roadmap and release cadence. Changelog dependency updates through visual breaking changes. Workday uses semantic versioning with breaking changes bundled into majors, and twice-yearly visual releases separate from technical ones. A version number never replaces impact communication.
- Establish supported-browser visual regression and formal documentation guardrails before broader opening.
- The articles define no deprecation windows, migration-guide formats or changelog templates; follow the repo's conventions.

## 4. Documentation

- Treat guidelines/resources as more than half the system; explain principles, rationale and fundamental operation, not only inventory. Iterate docs as the system evolves.
- Provide one searchable, visual source for designers/developers, with current per-platform screenshots rendered from production code and direct Git/component links; do not rely on static screenshots alone.
- Document every component: name, user story, purpose/anatomy, types/states/options, tokens/variables, viewport behavior, usage/non-usage, do/don't, live copy, accessibility, code link and owner. Follow components.md §1 for explicit rationale/limits.
- Use §1's DoR and §2's starting/guideline templates; keep shared names across design/code/docs. Give guideline authors a template and needed-pattern list.
- Match depth to creator–consumer distance (§7): avoid platform-scale documentation burdens on small aligned teams; require self-serve motivation/usage/stability when direct access disappears.
- Treat docs as onboarding, review and knowledge-sharing infrastructure; update with components rather than after complaints.

## 5. Measure adoption and re-audit

- Measure code and design together: code use/location/modification/full-component versus custom use; design demand begins before code ships. Note supported-platform gaps and code-adoption lag.
- Use relative design share, not raw instance/insertion counts: library-origin layers ÷ total layers per frame, then page/organization aggregate. Examples: 10/1,000 = 1%; 7/15 = 46.6%.
- Collect automatically in the background, not via a plugin people must adopt. Pinterest ran nightly over files edited in the last two weeks and pages marked “handoff”; hidden layers and file churn are known limits.
- Drill organization → team → file; 50% versus 2% prompts investigation, not a universal target. Establish baseline before targets according to actual system coverage/use.
- Track style hygiene: styled versus raw text, fill styles versus hex, off-brand fonts and one-offs.
- Inspect modified and widely reused local components/workarounds as unmet-need/promotion signals. Compare design/code demand before declaring a low-code component unwanted.
- Re-audit regularly for duplicates, unused components, gaps and user-reported failures; aim for few robust broadly useful parts, not insertion totals.
- Add surveys and a qualitative research repository (e.g. communication/docs/education themes) to inform roadmap; record a recent change caused by user feedback. `[team practice]`

## 6. Communication/trust

- Publish regular updates for the whole company, including PMs, leadership, sales/support and non-product consumers. Explain technical work to designers and design work to engineers without jargon. `[team practice]`
- Lead with visible/component changes and before/after screenshots for big work; cover shipped items, current challenges, next work, rationale and impact as problem → work → result rather than a task list. Link each item to its docs or library page.
- Explain invisible infrastructure work too; silence can look like inactivity and harm buy-in/hiring/adoption.
- Reinforce a common lexicon, contributor/partner visibility and shared ownership; “your system, not ours” signals a problem. Use §2's participation programs.
- Admit breakage, delays, fixes and prevention honestly; keep tone upbeat, kind and inclusive. The team's accessibility/approachability shapes perceptions of the system.
- Keep a steady cadence on channels people already read (Gusto: alternate Wednesdays by plaintext email, archived in a shared document); repeat in all-hands and demos. Offer a read-only announcements channel for decisions/roadmap. `[team practice]`
- Listen systematically through interviews/feedback: impact on my team, current work, what the library is, why something changed. Capture questions and show how feedback affects decisions. `[team practice]`
- Prepare roadshows on fundamentals, philosophy, resources, demo/selling points and design-thinking exercises for broader audiences (§8).

## 7. Maturity

- State creator–consumer distance in one sentence; diagnose process weight by that distance, not by copying a public system. Treat stages as fluid/overlapping, not a mandatory ladder. `[team practice]` for staffing/transitions.
- Stage 1, creators = consumers: optimize flexibility/speed, discuss new patterns together, rely on shared context and avoid unnecessary documentation/process.
- Stage 2, some consumers aren't creators: document components more thoroughly, open contributions, acknowledge side-project capacity; direct messages/desk visits still handle edges. Identify gaps in motivations, principles and usage.
- Stage 3, separate system team: side work stops scaling; establish Design Ops/Systems for docs/organization/rationale, self-serve/automated interactions and named wardens managing reuse/contributions. Consider a secondary system for a distinct area only where needed.
- Stage 4, external platform consumers: supply thorough self-serve docs, versioned production UI across platforms and stable/performance expectations without direct creator access.
- Grow asynchronously shared understanding with the organization. Use participation programs when growing contribution, guardians when consumers outnumber creators. Identify next-stage triggers (headcount/reuse/external consumers); keep evolving instead of adding meetings to compensate for missing shared language.

## 8. Rollout by audience

- Propose overlapping, ongoing phases with owners and small achievable goals; iterate on each audience's feedback rather than one company-wide launch. `[team practice]`
- Product designers: shared libraries/docs to simplify workflows, onboarding and knowledge sharing.
- Cross-company designers: include brand/marketing/product teams early, especially before code in siloed organizations; align vision and ownership to avoid imposed-system refactors.
- Developers/PMs: introduce codified color/icon/type tokens, basic buttons/inputs/menus and documentation as shared kickoff/handoff source.
- Executives/sales/everyone: translate value through §6's roadshows/demos/exercises.
- Public: optional; compare documentation/component coverage to Material UI/Bootstrap or relevant alternatives before publishing; support third-party implementation and recognize hiring/awareness effects.
- Allow late starts/overlap while earlier work continues. Aim for coherent, not consistent, for later audiences; never force product components into marketing where unsuitable.

