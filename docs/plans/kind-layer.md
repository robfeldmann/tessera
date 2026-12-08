---
type: plan
stage: active
created: 2026-12-05
order: 40
description: Make `TesseraWidgets` a library of the 74 kinds of Tern's inventory, each a Tessera view with a cell drawing and a neutral description that an optional product sends as TSP, in seven milestones that are demo apps.
---

# Build the kind layer

Goal: Tessera's 1.0 view layer is a library of the 74 kinds of Tern's inventory, built on Tessera's own primitives. Each kind is one view with two outputs: a cell drawing composed from stacks, `Flex`, and text, and a neutral description (a role and its props) that an optional product sends as Tern Surface Protocol (TSP). When this is done, one app source runs in a plain terminal and in Tern or swift-tsp's viewer, every kind is drawn in cells or is a recorded stand-in, and the count of labelled fallback boxes, which starts at 74, is 0. The owner sees the work as seven demo apps, one per milestone, each judged in one sitting.

This plan carries out approach C of [the view-layer report](../research/view-layer-approaches.md) of 2026-12-05 ("A kind library on Tessera's primitives") as [its spike, "One page, two surfaces"](../research/spike-one-page-two-surfaces.md), qualified it. It replaces Slices 7 through 21 of [plan 036](phase-4-view-layer-and-developer-tooling.md), which ends at Slice 6.5 and keeps those slices' text as what was not done.

## Progress

- [ ] 0 Every kind on screen
  - [x] 0.1 Text that truncates and takes styled spans — `f22610d`, `bb5b710`, `3779851`; two critic rounds, the second a ship; gated with 0.2 and 0.8 on the branch (1047 tests, `quality:lint`, `docs:lint`, `core:examples`)
  - [x] 0.2 Stacks share space fairly — `e1ce88e`, `871ebd0`, `262b29b`; two critic rounds, the second a ship; the gate passed on it alone (1030 tests, `quality:lint`, `core:examples`)
  - [x] 0.3 `Flex` wraps, aligns, and keeps its weights — `dea6dab`, `0c31edb`, `50e0c10`; two critic rounds, the second a ship; gated on the branch (1060 tests, `quality:lint`, `docs:lint`, `core:examples`, `quality:kinds`)
  - [x] 0.4 Zero frames under a hidden child — `1183c9c`; the gate passed on it alone (1031 tests, `quality:lint`), and its critic said ship once the tests pinned the origin and every descendant
  - [x] 0.5 Reconciliation and rule fixes carried from plan 036 — `91ed095`, `f0d57ee`, `5900007`; two critic rounds, the second a ship with one finding fixed after it; gated on the branch (1072 tests, `quality:lint`, `docs:lint`, `core:examples`)
  - [x] 0.6 Multi-code-point graphemes keep their row — `c3da17d`, `37423a4`, `179c387`, `7eaceb7`, `32d705e`; its critic's ship; gated on the branch, with the Linux guest suite (1110 tests) and the Windows guest suite (1220 tests, at `7472602`, after two tests were made to hold there); the `text` demo started, took keys and quit with status 0 through a ConPTY in the Windows guest. Whether its clusters sit on their columns in a Windows terminal window is the owner's look
  - [x] 0.7 The kind layer in the spec — `863c0e6`; the gate passed (1027 tests, `quality:lint`), two critic rounds; the owner read the new page and approved it on 2026-12-07 ("Looks good!")
  - [x] 0.8 Kind pages, their schema, and the design guide — `30ef98f`, `473b5d6`; one critic round, its prose findings fixed and checked by the lead; gated on the branch (1034 tests, `quality:lint`, `quality:wireframes`, `quality:kinds`, `quality:docs`)
  - [x] 0.9 The description, its slots, and the walk — `97de8c2`, `86467c0`; two critic rounds, the second a ship after fixes, which the lead checked by reading the diff; gated on the branch (1092 tests, `quality:lint`, `docs:lint`, `core:examples`)
  - [x] 0.10 One event path — `145fdf3`, `243ffc0`; two critic rounds, the second a ship after fixes, which the lead checked by reading the diff; gated on the branch with 0.11's pattern (1164 tests, `quality:lint`, `docs:lint`, `core:examples`, `quality:kinds`)
  - [x] 0.11 Kind shells, the fallback box, and the counts — the pattern (`a332ad1` to `a2be3f7`), then `12a91f0` to `0c131d7`: the props every kind takes, eight pages, a normalizing pass and the join review's fixes; one critic round on the join, a ship after fixes, which the lead checked by running the widgets tests and reading the fixture; gated on the branch (1231 tests, `quality:lint`, `quality:kinds`, `docs:lint`, `core:examples`, `quality:docs`). All 74 kinds are described and draw the fallback box
  - [x] 0.12 The catalogue of states, the golden matrix, and the elements app — the contract (`fac8c67` to `d55988d`), `Row` and `Col` through the stacks (`bb12278` to `d5e7745`), eight pages (`46d4079` to `94945ba`), then `2dc1654` to `e33228f`: the coverage assertion, the pages' review fixes and the stacks' sizing; one critic round over the eight pages, all ships after fixes, which their authors applied, and three over `Row` and `Col`, the last a ship after one doc fix, which the lead applied; gated on the branch (1257 tests, `quality:lint`, `quality:kinds`, `docs:lint`, `core:examples`, `quality:docs`) and run on the Windows guest (1246 tests, and 46 in `Examples`). 307 states and 32 gaps over the nine pages, each state with goldens at 40, 80 and 120 columns
  - [ ] 0.13 The emitter
  - [ ] 0.14 The wire decoder and the replay bench
  - [ ] 0.15 Review of milestone 0
- [ ] 1 A status page
  - [ ] 1.1 Drawing sheet for the status page
  - [ ] 1.2 Styles, tones, and roles
  - [ ] 1.3 Wrapping
  - [ ] 1.4 Borders, backgrounds, and glyph families
  - [ ] 1.5 Fitting by priority, and `ViewThatFits`
  - [ ] 1.6 Pictures, `conform`, and the gallery
  - [ ] 1.7 The 19 kinds of the status page
  - [ ] 1.8 The status page demo and its review
- [ ] 2 A dashboard you drive
  - [ ] 2.1 Drawing sheet for the dashboard
  - [ ] 2.2 Focus and key routing
  - [ ] 2.3 Mouse and hit testing
  - [ ] 2.4 Column sizing
  - [ ] 2.5 The 11 kinds of the dashboard
  - [ ] 2.6 The dashboard demo and its review
- [ ] 3 A settings form
  - [ ] 3.1 Drawing sheet for the form
  - [ ] 3.2 The text editing model
  - [ ] 3.3 A layer above the page
  - [ ] 3.4 The 13 kinds of the form
  - [ ] 3.5 The settings form demo and its review
- [ ] 4 A live log
  - [ ] 4.1 Drawing sheet for the log
  - [ ] 4.2 Interactive scrolling
  - [ ] 4.3 The split's divider
  - [ ] 4.4 The clock and the tick requirement
  - [ ] 4.5 The 10 kinds of the log
  - [ ] 4.6 The live log demo and its review
- [ ] 5 A conversation
  - [ ] 5.1 Drawing sheet for the conversation
  - [ ] 5.2 Documents
  - [ ] 5.3 Images and the stand-ins
  - [ ] 5.4 The work kinds
  - [ ] 5.5 The omp bench
  - [ ] 5.6 The conversation demo and its review
- [ ] 6 The intro app, twice
  - [ ] 6.1 Live inspection
  - [ ] 6.2 Guide, skills, and the outside app
  - [ ] 6.3 The intro app on both surfaces, and closure

Next: 0.13 and 0.14 wait on the SDK's tag, since both read `TernWire`. Before 0.13: the kinds are checked against the SDK's tag; a wrapping `Row` lays out each line as the reference's does, with a fractional `basis` and `grow`, which `card/tones` waits on; the common prop `hidden` is added, which `editor/default`, `el/props`, `col/preview` and `row/flex-sizing` wait on. The kinds' `frame`, `grow`, `shrink`, `stretch` and a justified column given a height are laid out in rows and columns that do not wrap. The check that fails when a reference prop has no row in a kind's table test is built (the `Prop coverage` suite, reading the `props:` list of each kind page); when the SDK's pin moves, `scripts/kind_props.py --sdk <checkout> --check` says which pages' lists no longer match its builders. The owner's answer on how many blank rows the named gaps leave between a column's children is open; it changes `Spacing.cells(along:)` and re-records the goldens.

## Approach

Current state. Plan 036's Slices 1 through 6 are merged: `TesseraRuntime` with the `Application` contract, `TesseraHarness` with the registry, viewports, and the `tessera` command (`apps`, `launch`, `run`, `shot`, `tree`, `check`, `replay`), the scenario language, text and grid goldens, the projection, locators, five invariant rules, cost bounds, and traces. The view layer under them is small: `TesseraCore` (`View`, `ViewGraph`, the `LeafView` seam, a rigid `Text`), `TesseraLayout` (the `Layout` protocol, stacks, `Flex`, `frame`, `padding`, `Divider`), and `TesseraWidgets` (a static `ScrollView` of 129 lines and `SplitView` geometry of 596). `ViewGraph.dispatch` routes nothing, there is no focus, colour, or wrapping, and the projection has no role. Eight demos and 16 scenarios run in CI on three platforms. The design catalog under `docs/design/` has 21 primitive and 23 widget pages, most `ready`, with no widget built. The Kitty graphics substrate is built (transmission, placement, and cleanup in `TesseraTerminal`), and nothing draws an image from a view yet.

End state. `TesseraWidgets` holds one public view per kind of the TSP reference's nine pages, named as swift-tern-sdk names it. `TesseraCore` holds the description value and its hook, with no TSP type in it. `TesseraTern`, an optional product in this package, walks a graph and speaks TSP through the SDK's `TernWire` and `TernCore`. `Examples/` holds the elements app, six demo pages, and the intro app, each with scenarios, and a bench that draws recordings of other programs as cells. The spec has a page, "The kind layer", and each kind has a design page whose frontmatter records its state.

Patterns to follow. A kind's cell drawing is an ordinary Tessera body: stacks, `Flex`, the fitting layout, and `Text`; a kind that needs its own measurement says why on its page. A kind lands with its states in the catalogue, its goldens over the matrix, and its page moved to `implemented`. Substrate arrives with the demo that needs it, never ahead of a consumer (the risk register's "designs around missing substrate" row). The harness never compensates for a library bug. A wireframe the owner approved is the oracle for a cell drawing, and the TSP reference page is the oracle for a description. Counts live in tests and in the review, not in prose. Agents use the headless harness only.

Patterns to avoid. A wire spelling (`"44ch"`, `"sm"`, a wire id) in `TesseraCore`, `TesseraLayout`, or `TesseraWidgets`. A second event path for one surface. A private layout that restates a fitting rule another kind already has. A golden recorded to make a failing run pass. Opening Tern, swift-tsp's viewer app, or a real terminal window on the owner's Mac. `pkill` by pattern.

Files that orient a newcomer. This plan's Contract and Discoveries; [plan 036](phase-4-view-layer-and-developer-tooling.md) for the tooling and for the text of the slices this plan cites; [developer tooling](../architecture/developer-tooling.md); [the Phase 4 spec](../spec/phase-4.md), its [architecture](../spec/phase-4/architecture.md), [state model](../spec/phase-4/state-model.md), and [identity model](../spec/phase-4/identity-model.md); [design](../design.md) and [tokens](../design/tokens.md); `.agents/skills/tessera/` and `.agents/skills/tessera-contributing/`. Outside this repository: the TSP reference (`~/Developer/robfeldmann/ompanion-spikes/tsp-client/spec/`, its `elements/index.md` and `guides/design.md`), swift-tern-sdk (`~/Developer/robfeldmann/swift-tern-sdk/main`, with `docs/guides/adding-a-kind.md`), and swift-tsp (`~/Developer/robfeldmann/swift-tsp/main`, with `Sources/TSPViews/PreviewCatalogue.swift`, `scripts/elements/`, and `Tests/TSPWireTests/Fixtures/`). The report and the spike's findings are filed as [view-layer approaches](../research/view-layer-approaches.md) and [one page, two surfaces](../research/spike-one-page-two-surfaces.md); the spike's code is on the unmerged local branch `spike/one-page-two-surfaces`, and Discoveries below carries what it found.

Non-goals. Tessera as a product that draws other programs' TSP (tooling only; Decisions). The SDK's builders as Tessera's API, or one type shared between the two libraries. A sans font or a second density in cells. `Stepper`, `MultiPicker`, and `NavigationSplitView` in 1.0. Read-aloud, structured copy, CSS, hover cards, and context menus in cells. The Phase 5 runtime.

Open questions. The decisions marked "(owner to weigh)" under Decisions; each names the slice it must precede.

## Contract

The shared things every slice compiles against. Slices 0.7 through 0.14 write them down and build them; no later slice changes one without a Decisions entry. Swift spellings below are the spike's or a proposal, and the slice that builds each one settles its spelling.

1. **The description.** A value in `TesseraCore`: a role name, props, named slots, and children. Props carry the kind's own parameter names and typed values (a width is a count of cells, a tone is a tone, text is a list of spans), never a wire encoding, so the same value serves a second emitter for Rex's protocol. A view gives one through a hook (`DescribedView` in the spike). No type, prop name, or id rule of TSP appears below the emitter.
2. **Slots.** A kind's cell body places the content its caller gave it through a slot marker, default or named (`end`, `head`, `actions`). The walk stops at a described view's body and continues only through its slots, so a kind's own cells are never sent and the kinds it holds are always found. The app's root is treated as a slot.
3. **What the walk makes of a view in a slot.** A described view becomes a node. `HStack` describes as `row`, `VStack` as `col`, `Spacer` as `spacer`, `Divider` as `rule`. `padding` and `frame` are passed through and dropped. Any other view is an opaque cells node. Slice 0.9 records how `ZStack`, `Flex`, and a fixed `frame` are sent.
4. **Cells nodes.** On a described surface an opaque cells node is laid out by Tessera's own layout pass at the surface's width in columns, which TSP reports in the `hello` reply and in `resize` events, then rendered and sent as `rows` (ANSI lines with their `cols`). A described surface therefore runs the update and layout passes on every step and renders only its cells nodes. An environment value tells a view which sort of surface it is on, so a motion kind asks for no ticks where the surface animates for it.
5. **One event path.** A kind changes app state in one place, its `receive` of a described event (`select`, `click`, `change` with a value). In cells, a kind's key and pointer handlers only translate input into described events and pass them to `receive`. On a described surface the emitter turns a wire event into the same described event and delivers it to the node by identity. The scenario language gains `event SEL NAME [VALUE]`, so one scenario can drive either path headlessly. `Application.apply` stays the place for raw input no kind took, which is the one difference between the surfaces, because Tern owns the pointer and keeps some keys.
6. **Files and owners.** One kind, one file, one owner: `Sources/TesseraWidgets/<Page>/<Kind>.swift` holds the public view, its cell body, and its description, where `<Page>` is the reference page (`Layout`, `Text`, `Data`, `Lists`, `Motion`, `Input`, `Chrome`, `Work`, `El`). `Sources/TesseraWidgets/Shared/` is edited only by a contract or substrate slice. A kind's states live in `Examples/Sources/KindCatalogue/<Page>.swift`, and its wire exceptions in `Sources/TesseraTern/Lowering/<Page>.swift`.
7. **The fallback.** A kind with no cell drawing draws as a dashed box holding the kind's name, its title, and its slots' content. A test holds the count of fallback kinds per page, and the number may only fall.
8. **The catalogue of states.** One list of named states per kind, with sample data copied from swift-tsp's elements modules so both projects show the same data. Each state is a registered app (`kinds/<kind>/<state>`), so `tessera shot`, scenarios, goldens, the elements app, and the emitter's round trip all read the same list. State names are unique, and a kind of the reference with no state fails the gate.
9. **The golden matrix.** Each state at 40, 80, and 120 columns. From milestone 1 the matrix adds the derived and monochrome colour tiers and Unicode and ASCII glyphs. A cell picture depends on those and nothing else.
10. **Kind pages.** `docs/design/kinds/<kind>.md`, one per kind, with frontmatter the IWE schema defines: the wire name, the Swift name, the reference page, the group, the milestone, `cells` (`fallback`, `stand-in`, or `drawn`), `described`, and the catalog's status ladder, where `ready` means the owner approved the wireframes. `docs/design/kinds.md` is rendered from that frontmatter, and a test holds `cells` and `described` equal to what the code does.
11. **The emitter.** `TesseraTern` imports `TesseraCore`, `TesseraRuntime`, and the SDK's `TernCore` and `TernWire`, and nothing imports it. It derives wire ids by calling the SDK's public `SurfaceRegions.childID`, never by restating the rule. The SDK is pinned with `exact:` to a tag. Two wire conventions live here: a region's root that is not a `col` is wrapped in one, and a named slot becomes the wire id of the child it holds or is left out when empty. A lowering table turns each role and prop into its wire form, and a test fails on a role or prop of any catalogue state that is neither lowered nor listed as dropped.
12. **Names.** A kind takes the name swift-tern-sdk gives its builder at the pinned tag: the reference name capitalised (`Button`, `Tabs`), with the SDK's exceptions (`CalendarView`, `DateView`, `ProgressView`), and a styled run of text is a `TextSpan`. A kind whose SDK builder is not in the pinned tag stays `package` until it is.
13. **What "right" means.** For a cell drawing: the approved wireframes on the kind's page, then Tessera's design guide, then the reference page's behaviour. For a description: the reference page, checked against recordings of real programs and against swift-tsp's offscreen render.
14. **Measuring.** A kind's cells are measured by stacks, `Flex`, the text leaf, and the layout that fits by priority (slice 1.5); `table` and `tree` size their columns through that layout's solver (slice 2.4). A kind that needs a `Layout` of its own says why on its page, and a second kind with the same need moves the rule into `TesseraLayout`.

## Slices

How every milestone runs. It opens with a drawing sheet: each state of the milestone's kinds as text wireframes at 80 and at 40 columns on the kinds' pages, proposed by an agent from the reference page, the design guide, any widget page the kind replaces, and omp's cell drawing where one exists. The owner marks the sheet up in one sitting, and a kind's page turns `ready` on his approval; no kind is built from a page that is not `ready`. The substrate slices do not wait for the sheet. Kinds then fan out by reference page, one agent per page, each owning its files under Contract 6. The milestone ends with its demo, its scenarios, and the review bundle: the demo's command and what to try; the gallery of cell pictures for every state the milestone touched, with the previous milestone's beside it; for a sample of states, the cell picture beside swift-tsp's picture of the same emitted tree; the fallback count before and after; the new `public` names as a list; what an agent could not prove; and one diff.

What runs in parallel. Inside milestone 0, slices 0.1 through 0.8 are independent of each other; 0.9 through 0.14 are ordered by their "Depends on" lines; any edit to `Sources/TesseraWidgets/Shared/` is serial. After milestone 0, the substrate of the next milestone is built while the kinds of the current one are: 2.2 and 2.3, 3.2 and 3.3, and 4.2 through 4.4 depend on milestone 0 and on 1.2 only. After milestone 1 there are two tracks: the interactive one (2, then 3, then 4) and the documents slice 5.2, which needs only styling and wrapping. Each slice names its rung: senior (needs judgment), engineer (specified), or task (mechanical).

### 0 Every kind on screen

The demo: the elements app, nine pages, one per reference page. In swift-tsp's offscreen render it looks finished, because the viewer draws the kinds; in a terminal every kind is a labelled box. The count of boxes, 74, is the number each later milestone lowers. The first six slices are Tessera's own repairs and hold whatever the view layer becomes.

#### 0.1 Text that truncates and takes styled spans

`Text` ignores its proposal and carries one `Style`, so every kind in the spike needed a private leaf. Delivers: one text leaf holds a line of several styled spans (`TextSpan`, Contract 12), measures it once, and under a line limit of 1 shrinks below its natural width by truncating at a grapheme boundary with the catalog's ellipsis; `truncationMode` chooses the tail, the head, or the middle. Without a line limit `Text` measures as it does today, so no golden moves until wrapping lands in 1.3. `docs/design/primitives/text.md` is brought into line in the same change. Verify: integer tables for measurement and truncation at every width from 0 to the natural width plus 1, with wide graphemes, combining marks, and a span boundary inside the cut; a grid golden with two styles in one leaf; `mise run dev:run Examples/Scenarios` with no golden changed. Depends on: nothing. (senior)

#### 0.2 Stacks share space fairly

`_LinearStackLayout.distribution` gives the flexible children of a priority tier `ceil(remaining / left)` in child order. Delivers: a tier's space goes least-flexible-first, as SwiftUI does it, so leaves of natural width 7 and 3 offered 10 columns get 7 and 3, where today they get 5 and 3 and 2 columns go unused; and a higher tier reserves the minimums of the lower tiers (plan 036's Slice 7, item iii, owner decision Q15). Step 3 of `docs/spec/phase-4/slice-02-layout-protocol-and-stacks.md` and its tables are amended in the same change. Verify: the amended tables as tests, the 7-and-3 case by name, and `HStack { L; Spacer().layoutPriority(1); M; Spacer(); R }` keeping `M` and `R` on screen; the `stacks` demo drops the neighbour priorities it uses as a workaround; every changed golden is listed with its reason. Depends on: nothing (its tests use a shrinking test leaf). (senior)

#### 0.3 `Flex` wraps, aligns, and keeps its weights

Delivers: `Flex` takes a wrap option, so children that do not fit the main axis continue on a next line and each line is solved by the fill, minimum, and maximum rules `Flex` already has; `Flex` takes `alignment: FlexAlignment = .start` (`.start`, `.center`, `.end`; item v, Q16); and fill weights keep their order when the children are larger than the space (item iv). Wrapped `Flex` meets the plain requirements of `docs/design/primitives/flow.md`, and the slice records whether `Flow` stays as its name or the page folds into `flex.md`. Verify: integer tables for wrapping at 80 and 40 columns, for the three alignments, and for oversized weights; the `flex` demo gains a wrapping page with scenarios at both sizes ending in `check`. Depends on: nothing. (senior)

#### 0.4 Zero frames under a hidden child

A child its layout did not place gets a 0x0 frame, but its descendants keep their measured sizes, so a dropped column reports `frame-inside-clip` warnings (16 per size in the spike). Delivers: every descendant of an unplaced child has a 0x0 frame at the layout's origin. Verify: graph tests for a hidden layout child and a hidden leaf's parent; `tessera check` on a fixture that drops two children prints no warning. Depends on: nothing. (engineer)

#### 0.5 Reconciliation and rule fixes carried from plan 036

Items i, ii, vi, and viii of plan 036's Slice 7, as its text has them: a graph rooted at a `@ViewBuilder` body is clean after an idle update; an unchanged environment is not reported as changed; the rules match Tessera's own `ZStack` and `ScrollView` by module; and each flex-trial finding is fixed or recorded with its reason. Item ix, the demo redesigns, is not carried: the catalogue of states and the milestone demos replace the per-primitive demos as what is reviewed. Verify: an idle step of `stacks`, `flex`, and `foreach` reports `drew: false`, no bytes, and no environment reason; an app's own `ZStack` is held to `siblings-disjoint`. Depends on: nothing. (senior)

#### 0.6 Multi-code-point graphemes keep their row

Item vii of plan 036's Slice 7 (Q19): the session enables DEC mode 2027 where the terminal reports it and repositions the cursor after a multi-code-point grapheme where it does not; the headless terminal enables it. Verify: the `text` demo's Unicode samples sit where a drift would show, and their goldens agree with the width table; cleanup bytes on exit and suspend. Depends on: nothing. (engineer)

#### 0.7 The kind layer in the spec

Delivers: a new page, `docs/spec/phase-4/the-kind-layer.md`, stating Contract 1 through 5, 7, 11, and 13 as rules, and what cells cannot carry (the sans font and two densities, Tern's layout, clock, and scroll, the pointer's hover, read-aloud and structured copy, CSS, typeset math). Revisions to the pages [the report's](../research/view-layer-approaches.md) part 6 table names: `phase-4.md` (the second output), `architecture.md` (where description is read; its landing map replaced by this plan's milestones), `state-model.md`, `identity-model.md` (a slot path becomes a wire id through the SDK's rule; a `ForEach` key is the protocol's key), `frozen-module-and-ownership-contract.md` and `module-and-file-layout.md` (`TesseraWidgets` is the kind library; `TesseraTern` and what it may import), `what-tessera-keeps-from-swiftui.md`, `slice-07-catalog-integration.md`, `motion-views-and-the-tick-requirement.md`, `prerequisites-and-scheduling.md` (the 1.0 surface is the kind table), `testing-posture.md` (the catalogue, the fallback count, kind coverage, the two-surface check), `definition-of-done.md`, and two rows in `risk-register.md` ("the inventory changes under us", "a kind's two drawings drift"). `docs/project-status.md` gets the new roadmap. The pages describe the system and name no slice. Verify: `mise run quality:lint` and `iwe schema validate` from `docs/`; the owner reads the new page before 0.9 merges. Depends on: nothing. (senior, with the lead)

#### 0.8 Kind pages, their schema, and the design guide

Delivers: Contract 10. A schema for `docs/design/kinds/**`, 74 pages with their frontmatter, `scripts/kinds.py` rendering `docs/design/kinds.md` (the kind table, and counts by milestone and by `cells`) with `--check` in `mise run quality:lint` and tests beside `scripts/test_plans.py`, and the `iwe find` queries that answer "which kinds are still boxes" in the `design-catalog` skill. Each widget page whose component is now a kind is moved with `git mv` to its kind's page, keeping its wireframes and requirement tables where they still apply; a moved page's status drops to `wireframed`, because the kind's props are the reference's and not the widget's, and its milestone's sheet makes it `ready` again. The primitive pages stay as they are, and the pages for `Stepper`, `MultiPicker`, and `NavigationSplitView` stay and say they are after 1.0. `docs/design/guide.md` is Tessera's design guide: the TSP guide's rules less "open in sans" and the two densities, in Tessera's own words (a page, not a pile of cards; colour carries meaning only; one primary action; four states for every view; keys are the app's and visible). `docs/design/tokens.md` maps the tones onto its roles (`muted` is secondary; `pending` and `user` are new). Verify: `iwe schema validate`; `python3 scripts/kinds.py --check`; the 74 `wire` names equal the reference index's; `mise run quality:wireframes`. Depends on: nothing; 0.11's test later ties the pages to the code. (engineer, with page stubs as task work)

#### 0.9 The description, its slots, and the walk

Delivers: Contract 1 through 4 in `TesseraCore` and `TesseraLayout`: the description value, the hook, the slot marker, the walk from a graph to a tree of described nodes with cells nodes for what is opaque, and the stacks, `Spacer`, and `Divider` describing themselves. The harness's projection carries each node's role, label, and props (plan 036's Slice 13, grown), and locators gain `role=` and `label=`; a node without a role derives one from its type and a label from its text, as plan 036's Decision 4 has it. Verify: walk tables for a kind's own cells (never sent), a kind in a kind's slot, a named slot, a plain `Text` in a slot (one cells node, where the spike dropped it silently), stacks in a slot, and a `ForEach` key; a scenario finds a node by `role=`; `scripts/check-package-boundaries.py` still shows no new dependency for the view targets. Depends on: 0.7. (senior)

#### 0.10 One event path

Delivers: Contract 5 as far as it can exist before focus: the described event type, `receive` on the hook, delivery to a node by identity through the graph, and the scenario statement `event SEL NAME [VALUE]` with its grammar entry and help text. Verify: a fixture kind's selection changes through `event` in a scenario, and the trace names the node that received it; an event for a node that is gone fails the step by name. Depends on: 0.9. (engineer)

#### 0.11 Kind shells, the fallback box, and the counts

Delivers: Contract 6, 7, and 12. All 74 kinds as views with their props and slots, each describing itself and drawing the fallback box; the fallback count test per page; and the test that holds each kind page's `cells` and `described` equal to the code. The contract agent writes the `Layout` page's kinds as the pattern, then the other eight pages fan out, one agent per page. Whether the shells are generated from a table is the lead's call. Verify: the count test reads 74; every kind's description lists the props its reference page lists, checked by a per-page table test. Depends on: 0.8, 0.9. (senior for the pattern, engineer per page)

#### 0.12 The catalogue of states, the golden matrix, and the elements app

Delivers: Contract 8 and 9. The states, copied as data from swift-tsp's `scripts/elements/` modules and `PreviewCatalogue.swift`; the coverage test over the kind table; goldens for every state at the three widths; and the `elements` app in `Examples/`, nine pages with a scenario each. Verify: the coverage test fails when a state is removed (probe, then revert); two runs give the same bytes; `tessera check` passes on every state; `mise run dev:launch elements` pages through all nine. Depends on: 0.11. (engineer, per page)

#### 0.13 The emitter

Delivers: Contract 11 and the cells-node half of Contract 4. `TesseraTern` as a product with its boundary allowlist row, the walk to `SurfaceRegions`, wire events back to described events, a host that runs an `Application` over a TSP session and follows `resize`, and a task that writes a recording (`NAME.raw` beside `NAME.jsonl`) from a scripted session. Its host API stays `package` until 6.3 names it. Verify: every catalogue state round-trips through `TernCore` with no error; a `select` on the wire changes the app's selection and the next frame is the reconciler's minimal diff; a cells node is re-sent at the new width after a `resize`; the lowering test of Contract 11; `swift build --target TesseraTern` on the Linux and Windows guests; and, outside CI, `mise run focus:watch -- mise run render` in swift-tsp draws every emitted state with swift-tsp's own fallback count at 0. If the Windows build fails for a reason inside the SDK, the split of decision 4 to its own package is taken now and recorded. Depends on: 0.9, 0.10, 0.12, and an SDK tag with public `childID` (Decisions). (senior)

#### 0.14 The wire decoder and the replay bench

Delivers: tooling in `Examples/`, not public API: a wire node becomes the matching kind view, so a recording replays as cells through the registry (`replay/<recording>`). The recordings it reads are swift-tsp's, which has no remote, so where they live for CI is a decision (Decisions); until it is made the bench takes their folder from an environment variable and CI runs it over the recordings 0.13 writes. Verify: all 38 top-level recordings in swift-tsp's fixtures decode with no unknown kind and draw as labelled boxes; `tessera check` passes on each. Depends on: 0.11; it reads `TernWire` and so shares 0.13's pin. (engineer)

#### 0.15 Review of milestone 0

The bundle, with the fallback count at 74, the list of new `public` names, and the kind table rendered from the pages. An agent cannot prove that the page "The kind layer" says what the owner means, or that the elements app looks finished in the live viewer.

### 1 A status page

The demo: a read-only page in the guide's shape (a head row, a stats strip, cards, a key legend in the dock) in a dark terminal, a light one, under `NO_COLOR`, and at 40 columns. It finishes 19 kinds.

#### 1.1 Drawing sheet for the status page

Wireframes at 80 and 40 columns for every state of `col`, `row`, `card`, `section`, `rule`, `spacer`, `empty`, `text`, `kv`, `stats`, `badge`, `kbd`, `icon`, `avatar`, `avatars`, `status`, `seg`, `progress`, and `meter`, and for the demo page itself. Verify: `mise run quality:wireframes`; the owner's approval turns each page `ready`. Depends on: 0.8, 0.12. (senior)

#### 1.2 Styles, tones, and roles

Plan 036's Slice 9, step 9.1: the style environment, tones, and each role resolved in the `derived`, `slots`, or `monochrome` tier from the colour report. Verify: role tables per tier; `term colors=none` and `NO_COLOR` runs draw no colour and lose no meaning a glyph can carry. Depends on: 0.1. (senior)

#### 1.3 Wrapping

Step 9.2: content word-wraps at any finite width, breaking inside a word only when the word is wider than the line, with `lineLimit` and `truncationMode`. `Text` now wraps by default, so existing goldens change once, here. Verify: wrap tables; `tessera check workspace mobileScreen` passes, where it fails today. Depends on: 0.1. (senior)

#### 1.4 Borders, backgrounds, and glyph families

Step 9.3: border glyph families with their ASCII fallbacks, `Box`, `background`, and `overlay`; the harness's `term glyphs=` key, which it refuses today. The golden matrix gains its colour and glyph axes. Verify: styled grid goldens for every family beside its ASCII fallback. Depends on: 1.2. (engineer)

#### 1.5 Fitting by priority, and `ViewThatFits`

The spike wrote the same rule twice, in a `TableLayout` and a `StatusLayout`: drop the lowest-priority children whole until the rest fit, then give what remains to the child that grows. Delivers: one solver in `TesseraLayout` for that rule and one row layout over it, with a primitive page in `docs/design/primitives/`; and `ViewThatFits` from its `ready` page (plan 036's Slice 8). `status`, `breadcrumb`, `pager`, `menubar`, `buttons`, `tabs`, and the key legend use the layout, and 2.4's column solver uses the solver, so no kind restates the rule. Verify: integer tables, with dropped children at zero frames (0.4); the spike's status bar at 80 and 40 columns as a fixture. Depends on: 0.2, 0.4, and the decision on the layout's public name (Decisions). (senior)

#### 1.6 Pictures, `conform`, and the gallery

Plan 036's Slice 9 tooling: SVG shots, the `theme=probe` palette with `fg=ROLE` assertions, `expect wireframe`, `conform` over `docs/design/kinds`, and the gallery page that shows wireframe, current, and previous for each state. From here an approved wireframe is checked against the drawing by a command. Verify: SVG hashes equal on macOS and Linux; `conform` reports pinned of held fences in JSON; CI fails on an unpinned `implemented` wireframe (probe, then revert). Depends on: 1.2. (engineer)

#### 1.7 The 19 kinds of the status page

Four groups: layout (`col`, `row`, `card`, `section`, `rule`, `spacer`, `empty`), text and marks (`text`, `badge`, `kbd`, `icon`, `avatar`, `avatars`), data (`kv`, `stats`, `progress`, `meter`), and chrome (`status`, `seg`). Verify: goldens over the whole matrix; `conform` pins every wireframe; `tessera check` on every state; the fallback count falls by 19. Depends on: 1.1 through 1.6. (engineer per group)

#### 1.8 The status page demo and its review

Delivers: the demo with scenarios at `desktop` and `mobile`, and the bundle. An agent cannot prove that the colours and contrast suit the owner's themes, or that the glyphs draw in his fonts. Depends on: 1.7.

### 2 A dashboard you drive

The demo: tabs, a table with a detail card, a tree, and one primary action, driven by arrows, Tab, the keys the legend shows, and clicks. It finishes 11 kinds.

#### 2.1 Drawing sheet for the dashboard

Wireframes, with focused and selected states, for `list`, `item`, `tabs`, `table`, `tree`, `button`, `buttons`, `nav`, `breadcrumb`, `pager`, and `menubar`, and each kind's key table. Depends on: 1.6. (senior)

#### 2.2 Focus and key routing

Plan 036's Slice 10, with one change: a button does not take focus (decision 3). Focus moves among fields, lists, and panes; an action is reached by the key it declares, and the key legend is built from declared keys. A key resolves, in order, to the focused kind, its ancestors, a visible kind that declares it, and then `Application.apply`; whichever kind takes it calls its own `receive` (Contract 5). The focus tooling of that slice comes with it: `focused` and `focusable` in the projection, `focus SEL`, `expect focused`, the focus rules, `tessera coverage`, and dispatch and focus records in the trace. Verify: routing tables for focused, bubbled, declared, ignored, and removed responders; coverage reports no `unreachable` focusable; a swallowed key's trace names the node that took it. Depends on: 0.10. (senior)

#### 2.3 Mouse and hit testing

Plan 036's Slice 11: clipped, deepest-first hit testing, click to focus, capture, and mouse tracking requested only while a handler needs it; a click becomes the same described event a key would. Text selection is recorded as after 1.0 unless the owner says otherwise (Decisions). Verify: overlap, clipping, and capture scenarios; the trace shows tracking switched off when the last handler goes. Depends on: 2.2. (senior)

#### 2.4 Column sizing

Delivers: a column solver for `table` and `tree` over 1.5's solver: natural widths from the rows, columns dropped by priority, the remainder to the growing column, the same answer for every row. Verify: tables at 120, 80, and 40 columns; the spike's deploys table keeps Service, State, p95, and Errors at 40. Depends on: 1.5. (engineer)

#### 2.5 The 11 kinds of the dashboard

Three groups: lists (`list`, `item`, `tabs`, `nav`, `breadcrumb`, `pager`, `menubar`), data (`table`, `tree`), and input (`button`, `buttons`). Each interactive state in the catalogue lists its key sequence and the equivalent described events. Verify: scenarios reach every control by `role=` and `label=`, never by coordinates; for every interactive state, one graph driven by the keys and one driven by `event` end with equal models; after each step the app's selection equals `selected` in the emitted frame; `unique-collection-ids` fails closed on a duplicate-id fixture; the fallback count falls by 11. Depends on: 2.1 through 2.4. (engineer per group)

#### 2.6 The dashboard demo and its review

An agent cannot prove that focus is visible enough in the owner's themes, how the no-focus buttons feel, or mouse reporting in Terminal.app, Windows Terminal, tmux, and over SSH. Depends on: 2.5.

### 3 A settings form

The demo: fields with validation, a picker that opens over the page, and a toast on save, with typing, paste, and emoji. It finishes 13 kinds.

#### 3.1 Drawing sheet for the form

Wireframes for `input`, `editor`, `field`, `switch`, `select`, `slider`, `otp`, `calendar`, `date`, `picker`, `menu`, `overlay`, and `toast`, with their disabled, invalid, and open states. Depends on: 1.6. (senior)

#### 3.2 The text editing model

A grapheme-safe editing core shared by `input`, `editor`, and `otp`; text is written through a `Binding` and node state holds only the cursor and the reveal offset (the spec's "controlled-only is the hill to hold"). The archive's `TextFieldEditor.swift` is the port candidate, read against the page first. Verify: state-machine tests with no terminal for cursor movement, replacement, paste, and submit over emoji, combining marks, and wide text; the hardware cursor is requested at the caret. Depends on: 2.2. (senior)

#### 3.3 A layer above the page

Delivers: a layer the graph draws after the page, which takes focus while it is open and gives it back when it closes, for `overlay`, `picker`, `menu`, `select`, and `toast`. This reverses plan 036's non-goal on modal overlays, because the inventory has them. Verify: focus enters and leaves the layer in a scenario; hit testing reaches the layer first; `siblings-disjoint` treats the layer as a layer. Depends on: 2.2, 2.3. (senior)

#### 3.4 The 13 kinds of the form

Three groups: fields (`input`, `editor`, `field`, `otp`), choices (`switch`, `select`, `slider`, `calendar`, `date`, `picker`, `menu`), and chrome (`overlay`, `toast`). Verify: editing scenarios with grapheme cases; the same scenario driven by keys and by `event` gives the same model; the fallback count falls by 13. Depends on: 3.1 through 3.3. (engineer per group)

#### 3.5 The settings form demo and its review

An agent cannot prove that an input method or a real terminal's paste works in the fields. Depends on: 3.4.

### 4 A live log

The demo: two panes, a long list that scrolls, counters and spinners that move, a chart, and then the page's loading, empty, and error states. It finishes 10 kinds.

#### 4.1 Drawing sheet for the log

Wireframes for `scroll`, `split`, `spinner`, `shimmer`, `skeleton`, `elapsed`, `rate`, `chart`, `effort`, and `carousel`, with each motion kind's frames in order. Depends on: 1.6. (senior)

#### 4.2 Interactive scrolling

Plan 036's Slice 12 with step 9.4's `ScrollIndicator`: keyboard and wheel scrolling, boundary bubbling, reveal on focus change, and the rules `scroll-offset-within-content` and `selection-visible`. On a described surface the offset is the surface's. Verify: moving focus into hidden content scrolls it into view; `expect cost` bounds a scroll step of a long list. Depends on: 2.2, 2.3. (senior)

#### 4.3 The split's divider

Plan 036's Slice 16: the divider moved by key and by pointer, reset, nesting, and the pane-content rule. Verify: scenarios move the divider both ways and pin the pane frames. Depends on: 2.2, 2.3. (engineer)

#### 4.4 The clock and the tick requirement

Plan 036's Slice 17: a clock in the environment that the harness advances, a tick requirement aggregated like the terminal requirements, and the scenario statements `wait` and `settle`. A motion kind stores no timer, and on a described surface asks for no ticks (Contract 4). Verify: two runs of the motion scenario give the same bytes and no scenario sleeps; a described-surface run of the same app reports no tick requirement. Depends on: 0.9, and the clock's design decision (Decisions). (senior)

#### 4.5 The 10 kinds of the log

Three groups: panes (`scroll`, `split`), motion (`spinner`, `shimmer`, `skeleton`, `elapsed`, `rate`, `effort`), and data (`chart`, `carousel`). Verify: goldens at sampled clock instants; the fallback count falls by 10. Depends on: 4.1 through 4.4. (engineer per group)

#### 4.6 The live log demo and its review

The demo shows its four states (loading, empty, error, success), as the guide asks of every view. An agent cannot prove that the motion is smooth and cheap in a real terminal. Depends on: 4.5.

### 5 A conversation

The demo: a recorded omp session replayed as cells beside the same session in swift-tsp's render, then a small chat app of Tessera's own. It finishes the last 21 kinds.

#### 5.1 Drawing sheet for the conversation

Wireframes for `md`, `code`, `diff`, `ansi`, `rows`, `json`, `math`, `image`, `media`, `attachment`, `el`, and the ten work kinds, with omp's cell drawings captured from a pty as input where omp has one. Running omp in the owner's Tern.app is asked of him first. Depends on: 1.6. (senior)

#### 5.2 Documents

`md`, `code`, `diff`, `ansi`, `rows`, and `json`: a Markdown layout over spans and wrapping, highlighting by tone, and ANSI input drawn as cells. Verify: goldens over the matrix; `md` wraps at 40 columns with no clipped word. Depends on: 1.2, 1.3, and the sheet for these six kinds, so it can run beside milestones 2 through 4. (senior)

#### 5.3 Images and the stand-ins

`image` draws with Kitty graphics where the session reports them and as half-block cells where it does not (decision 9); `media`, `math`, `attachment`, and `el` are recorded stand-ins (`cells: stand-in`): a labelled box with the alt text, the source, or the path. Verify: a harness placement test for the Kitty path; a half-block golden; a monochrome run shows the labelled stand-in. Depends on: 1.2, and the decision on where half-block pixels come from (Decisions). (senior)

#### 5.4 The work kinds

`tool`, `agent`, `trace`, `checklist`, `message`, `suggestions`, `questions`, `stacktrace`, `block`, and `prefs`. This is the slice to cut if time runs out (decision 7); a kind cut here stays a labelled box and is listed in the Outcome. Depends on: 5.2, 2.2. (engineer, two groups)

#### 5.5 The omp bench

Delivers: every recording in swift-tsp's fixtures, the 57 of its `gallery/` included, replays as cells through 0.14's decoder, and a host that reads TSP from a running omp and draws it in the terminal Tessera owns. Verify: every recording replays with no fallback box and no rule broken. Depends on: 5.2 through 5.4. (engineer)

#### 5.6 The conversation demo and its review

The fallback count is 0, less any kind 5.4 cut. An agent cannot prove how Markdown and images look in the owner's terminal. Depends on: 5.5.

### 6 The intro app, twice

#### 6.1 Live inspection

Plan 036's Slice 19, as written. Depends on: 2.2. (engineer)

#### 6.2 Guide, skills, and the outside app

Plan 036's Slice 20: both skills in final form, `docs/guides/developer-tools.md`, `conform` in the gate, and an app outside this repository that depends on a tagged Tessera, adopts the harness, and runs a scenario in its own CI. Depends on: how an app gets `tessera`, and a tag only the owner creates (Decisions). (senior)

#### 6.3 The intro app on both surfaces, and closure

Plan 036's Slice 21, changed in two ways: the intro app is a page built of kinds and runs in a plain terminal and through `TesseraTern`, and each kind page's durable content moves into DocC as the page turns `implemented`. `TesseraTern`'s host gets its public name here. Verify: this plan's Acceptance, line by line with evidence; the gate on the Linux and Windows guests. Depends on: everything above. (senior)

## Acceptance

- [ ] Every kind of the TSP reference's index is a public view in `TesseraWidgets`, and its page says `drawn` or `stand-in`; the fallback count is 0, or the Outcome lists each kind that was cut and why.
- [ ] One source of the intro app runs in a plain terminal and through `TesseraTern`, and `swift-tsp`, run on the owner's Mac because it has no remote, draws every catalogue state Tessera emits with its own fallback count at 0.
- [ ] `TesseraCore`, `TesseraLayout`, and `TesseraWidgets` import nothing of swift-tern-sdk and hold no wire spelling; `scripts/check-package-boundaries.py` enforces the first and the emitter's lowering test the second.
- [ ] For every interactive state, the keys in cells and the described events give the same model, and `selected` and `text` on the wire equal the app's values after every step.
- [ ] An app's own undescribed view inside a kind reaches a described surface as `rows` at the surface's width, and reflows on `resize`.
- [ ] Every state's goldens cover the matrix; `conform` pins every `implemented` wireframe; two runs of any scenario give the same bytes and none sleeps.
- [ ] `docs/design/kinds.md` is rendered from the kind pages' frontmatter, and a test holds that frontmatter equal to the code.
- [ ] `mise run dev:run Examples/Scenarios` passes on macOS, Linux, and Windows in CI, and `TesseraTern` builds and tests on all three.
- [ ] The acceptance lines of plan 036 that its Slices 7 through 21 would have met hold here: an outside app runs a scenario in its own CI; focus is addressable, traced with cause, checked, and coverage-walked; control scenarios use semantic locators; the spec carries every amendment; [developer tooling](../architecture/developer-tooling.md) describes every tool as built.

## Unattended execution

Rules for an agent running slices of this plan without the owner. No run starts before the plan's stage is `planned`.

- Base: `main`, once this plan's pull request has merged. Where agents work: one worktree per change, created from the milestone's branch with `wt switch --create BRANCH --base kind-layer/mN --no-cd`, then `npm ci`; the `main` worktree is not touched, and `edit` headers use absolute worktree paths.
- Delivery: one branch per milestone, `kind-layer/m0` through `kind-layer/m6`, each cut from `main` after the milestone before it has merged. A change lands on the milestone's branch once its reviewer agent says "ship" and the gate passes, and the branch is pushed after each landed change. The branch has one pull request, not a draft, with a Conventional Commit title, opened at the latest before the milestone review so CI runs on it. Work for the next milestone that starts early is built on branches from the current milestone's branch and rebased onto `main` after it merges.
- Changes: one change per slice; a kinds slice is one change per group.
- Availability: stated in each run's goal, away or reachable. Away: the run asks in the Plannotator Inbox, keeps working on what does not depend on the answer, and finishes when only waiting work is left. Reachable: it holds at that point until he answers.
- Limits: the run never pushes to or merges into `main`, force-pushes a branch another run uses, deletes a branch, worktree, tag, or release, creates a tag or release in this repository or in swift-tern-sdk, or changes repository settings. It reads swift-tsp, swift-tern-sdk, and the TSP reference and writes to none of them. It never opens Tern, swift-tsp's viewer app, or a terminal window on the owner's Mac; pictures of a described surface come from `mise run focus:watch -- mise run render` in swift-tsp. It stops a process by its pid. Any other step that is hard to undo is asked of the owner in the Plannotator Inbox, and only the work that depends on it waits.
- Checks: the commit hooks on every commit. Before a change goes to review and before handoff, in order: `mise run quality:format`; `mise run core:test` on the baseline toolchain (`DEVELOPER_DIR=/Applications/Xcode-26.6.0.app/Contents/Developer`); `swift test --package-path Examples`; `mise run dev:run Examples/Scenarios`; `mise run quality:lint`; and `mise run docs:lint` when DocC or public API changed. mise is not activated in a plain shell; use `mise exec --` or `mise run`.
- History: amend, fix up, and rebase a change's own branch freely before it lands; a landed change is one logical commit with a Conventional Commit subject.
- Shared resources: the Lima guest `tessera-linux` and the UTM guest `tessera-windows-11` are shared between runs. Start them with `mise run vm:linux-start` and `mise run vm:windows-start`, deliver a worktree with the `*-push` tasks, run one VM test at a time per guest, and leave them running.
- CI waits: watch runs with `gh run watch` or `gh run view`; a hosted-runner flake (a cancelled leg, a runner that never starts) is retried once with `gh run rerun --failed` and recorded in Discoveries.
- Handoff: after each slice, check its box only with evidence on the line (a SHA, a run ID, a command and its result), update `Next:`, and record Decisions, Discoveries, and carry-alongs as they happen; the run's own calls are marked "(owner to weigh)". Plan edits made on a branch land with that branch's change. The run will outlast one context; the plan is the handoff.
- Owner decisions: a slice whose text names an open decision does not start until the decision is recorded under Decisions, and no kind is built from a page that is not `ready`. A question this plan, the spec, and the kind's page do not answer is decided by the run and recorded under Decisions marked "(owner to weigh)", unless it is his by his guidelines (irreversible steps, public API, product scope, taste he will see); that one is asked in the Plannotator Inbox, and only the work that depends on it waits. The lead may decide and record: the file layout under `TesseraWidgets`, the look of the fallback box, the matrix's exact sizes, the order of kinds inside a milestone, which archive code is ported after reading it against its page, tick intervals, ASCII glyph choices that follow `tokens.md`, how `frame` and `padding` are sent, whether shells are generated, test names, and how the gallery is built.
- Review: the parent spawns a reviewer agent for each change, gives it the kind pages' approved wireframes for a kinds change, and returns its findings to the implementing agent, for at most two rounds. After round two an open blocker or major follows the Stuck rule; open minors and nits become carry-alongs, and the change ships.
- Stuck: before recording a slice as blocked, spawn a principal reviewer with the slice, what was tried, and the first error, and try what it proposes. Record its advice and the result in Discoveries either way.
- Blocked slices: record what was tried, the principal reviewer's advice, and the first error in the slice, leave the box unchecked, and stop the work that depends on it; everything else continues. A kind that is blocked stays a labelled box, which blocks no demo.
- Left for the owner: each drawing sheet; each milestone review, whose approval merges that milestone's branch into `main`; and the "(owner to weigh)" calls, which stand unless he raises them. Nothing goes to him for review before its CI is green.

## Decisions

The owner's twelve, numbered as in [the report's](../research/view-layer-approaches.md) part 9.

- 2026-12-05 Decision 1, the approach: C, a kind library on Tessera's primitives, taken after the spike reported C with qualifications. (owner)
- 2026-12-05 Decision 2, the spike ran before milestone 0. Done; its findings are under Discoveries. (owner)
- 2026-12-05 Decision 3, a button does not take focus: an action is reached by its declared key, and focus moves among fields, lists, and panes. Taken as a trial, because it may feel less tedious by keyboard in a terminal; the owner doubts it will feel right, so the review of milestone 2 asks him again. (owner)
- 2026-12-05 Decision 4, the emitter is a product in Tessera's package until 1.0, which reverses plan 036's non-goal "a `TesseraTern` backend". Moving it to its own package is a known step, taken at 1.0 or as soon as 0.13 finds the SDK does not build on a platform Tessera's gate covers. Until then every package that depends on Tessera also resolves swift-tern-sdk, because SwiftPM fetches a package's dependencies whichever product is used. (owner)
- 2026-12-05 Decision 5, the kinds take the names swift-tern-sdk gives its builders, the same in both libraries. The SDK has since chosen its API (sketch E, HTML tags lowercase, `Action` for what a handler sends), so Contract 12 can take effect. (owner)
- 2026-12-05 Decision 6, Tern's design guide becomes Tessera's for the kind library and the demos, less "open in sans" and the two densities. (owner)
- 2026-12-05 Decision 7, 1.0 is all 74 kinds, drawn or a recorded stand-in; the ten work kinds of 5.4 are the part to cut if time runs out. (owner)
- 2026-12-05 Decision 8, `Stepper` and `MultiPicker` leave 1.0; the layouts with no kind (wrapping, `Grid`, `ViewThatFits`) stay, because kinds use them. (owner)
- 2026-12-05 Decision 9, images: (b), Kitty graphics in milestone 5, with half-block cells where the terminal lacks them. Tessera already has the graphics substrate from Phase 3 Slice 7; what is missing is a view that uses it. (owner)
- 2026-12-07 Decision 10, handlers: (a), keep the spec: `Binding` and plain closures. The two libraries read alike in names and props, and an app is not source-compatible between them. The alternative was (b), the SDK's actions in Tessera too, with a type parameter on `View` everywhere. Until the SDK's closure handlers land (slice 14 of its plan), an app reads differently in the two libraries. (owner)
- 2026-12-05 Decision 11, drawing other programs' TSP: not picked. (a) Tooling only: 0.14's decoder and 5.5's bench, where Tessera draws omp's recordings or a live omp. (b) A named product. Recommendation: (a), and look again after milestone 5; the owner wants the bench and doubts the product. Nothing waits on it. (owner to weigh)
- 2026-12-05 Decision 12, plan 036 ends at Slice 6.5 and this plan replaces its Slices 7 through 21, whose text stays in plan 036 as what was not done. (owner)

The owner's requirements, 2026-12-05: a kind's description must not assume Tern (Contract 1 and 11; "Tern becomes the practice" for describing to Rex's UI later), and the kind layer's per-kind state lives in frontmatter an IWE schema defines, so it can be queried and a report derived (Contract 10).

This plan's own.

- 2026-12-05 The four repairs the spike found (0.1 through 0.4) come first and are their own slices, because they are defects in Tessera whatever the view layer becomes. Plan 036's Slice 7 fixes ride with them (0.2, 0.3, 0.5, 0.6). (this plan)
- 2026-12-05 A description holds the kind's own vocabulary and typed values, and the emitter owns every wire spelling. The spike's kinds wrote Tern's prop names and encodings (`cols`, `size: "sm"`, `"44ch"`) into a neutral type, which is Tern's schema under another name and would fail the owner's requirement. (this plan)
- 2026-12-05 The two surfaces share one event path (Contract 5). The spike had two, an app-wide `apply` switch for keys in cells and each kind's `receive` on the wire, and only the page's own function was shared. Raw input no kind takes still goes to `Application.apply`, on both surfaces. (this plan)
- 2026-12-05 The emitter calls `SurfaceRegions.childID` and is pinned with `exact:`. In 0.4.2, the newest tag, that function is internal; it is public on the SDK's `main` (commit `db37b77`) and in no tag. The SDK's `main` also holds a builder for every kind (`Sources/TernSDK/Kinds/`), whose public names reach the owner in the SDK's next milestone review, and Contract 12 takes each kind's name from the builder at the pinned tag. Options: (a) a new SDK tag is cut after that review and before 0.11, and Tessera pins it; (b) pin 0.4.2 and restate the rule behind a test, as the spike did. Recommendation: (a); (b) is what this plan was asked to avoid, and a revision pin would stop apps depending on Tessera by version. Slices 0.1 to 0.10 need no tag; 0.11 takes its names from it, and 0.13 cannot build without it. On 2026-12-07 the owner found (a) reasonable but did not commit to a date: ask him again before 0.11 starts. The SDK's lead cuts it when the owner says. (owner to weigh)
- 2026-12-05 Fitting by priority becomes a layout primitive (1.5): one solver and one row layout in `TesseraLayout`, with `table` using the solver for its columns. Options: (a) that; (b) each kind keeps a private layout, as the spike's `table` and `status` did; (c) wait for a third use. Recommendation: (a), because at least seven kinds drop by priority and (b) is the report's signal for approach A. Its public name and whether it is public in 1.0 are the owner's; it stays `package` until he says. (owner to weigh)
- 2026-12-05 A styled run of text is spelled `TextSpan`, the name the owner already settled for the SDK, following decision 5. This closes plan 036's open question between `Text + Text` and interpolation. (owner)
- 2026-12-05 A state of the catalogue is a registered app, not a new flag on `tessera shot`: the CLI is part of the 1.0 surface app authors use, and `TesseraHarness` does not know Tessera's kinds. (this plan)
- 2026-12-05 `Text` keeps its default measurement in 0.1 and changes it once, in 1.3, so goldens move one time. (this plan)
- 2026-12-05 Half-block images need decoded pixels, and Tessera has no image decoder. Options: (a) the app passes PNG bytes for Kitty graphics and may pass a pixel buffer for half-blocks, and without one the stand-in is drawn; (b) Tessera gains a PNG decoder as a dependency or per platform. Recommendation: (a) for 1.0. Settle before 5.3. (owner to weigh)
- 2026-12-05 Carried from plan 036 and still open: the clock's design, which is new public API and needs a design review before 4.4; how an app gets `tessera` (its Decision 9 (iii), where the owner leans to a SwiftPM command plugin), before 6.2; and text selection, which 2.3 records as after 1.0. (owner to weigh)
- 2026-12-05 Plan 036 left "must a demo show every style and variant" to be settled when the plan was reworked. Proposed here: the catalogue of states carries every state of every kind, and a demo is a page that need not. (owner to weigh)
- 2026-12-07 The widget pages the kinds supersede: (a), each moves into its kind's page with its wireframes, at status `wireframed`, as input to the milestone's sheet, which may still replace any of them. The alternative was (b), deleting them and drawing every kind fresh. (owner)
- 2026-12-05 Delivery is one branch and one pull request per milestone, merged on the owner's approval of that milestone's review, which is plan 036's delivery decision of the same day applied to seven milestones. (owner to weigh)
- 2026-12-07 swift-tsp's recordings and its elements modules' sample data: (a), copy both into `Examples/` with the MIT notices. swift-tsp has no remote and Tessera's repository is public; the recordings come from throwaway sessions or omp's sample data, and a scan of all 193 found no host name, private path, or address but `@example.com`. The alternative was (b), copying only the sample data and reading recordings from a local path CI does not have. (owner)
- 2026-12-07 Slices are built on the owner's laptop, each in its own copy-on-write checkout of `kind-layer/m0`, and the whole gate runs once per slice on a second Mac before the slice lands; nothing unfinished goes to GitHub. This replaces the worktree clause under Unattended execution for attended work. (owner)
- 2026-12-07 0.4: a child its layout did not place is not laid out at all, and neither are its descendants; each gets a zero frame and an empty clip at the layout's origin. The alternative was to keep running the hidden subtree's layout and zero the result, which keeps the old measurement counts and does needless work. (owner to weigh)
- 2026-12-07 0.7's wording calls: the description's second emitter is "another protocol" and Rex is not named; the page names `receive`, `TextSpan`, and `SurfaceRegions.childID` and leaves final Swift spellings to DocC; how the walk sends a `ZStack`, a `Flex`, or a fixed `frame` is left unspecified for 0.9; a stand-in is a cell drawing and does not count as a fallback; a kind cut from 1.0 records its reason on its kind page, where Acceptance says the Outcome; the emitter delivers a wire event to the node that held that id in the last frame it sent, which Contract 5 implies and does not say. What happens to a wire event whose node is gone is left to 0.10. (owner to weigh)
- 2026-12-07 0.1's rules where the design page was silent or wrong for a `Text` that does not wrap yet: when a row fits and only hidden lines below it earn the mark, every mode cuts as tail does (the alternative keeps each mode's own cut, and head mode then eats the first letter); a hidden line earns the mark only if it or a later line holds something to draw, so a trailing newline earns none (the alternative marks any hidden line); in middle mode a cell the leading side cannot use goes to the trailing side (the alternative is two fixed halves, which wastes cells beside wide characters); under a line limit above 1 every visible row wider than the width is cut. `Text.style` is removed with no shim, and `Text(_ spans: TextSpan...)` is the SDK's own spelling. The page's `.clip` mode and the ASCII mark are not built here; they stay with wrapping in 1.3. (owner to weigh)
- 2026-12-07 0.2: a tier's flexible children are offered space least flexible first, flexibility being ideal less minimum, each offer leaving the tier's unmeasured children and every lower tier their minimums; what a child leaves unused is offered again to the children that took their whole offer, until none is left or none takes more. The alternative to offering again was a second measurement of each child at the largest size it could get. (owner to weigh)
- 2026-12-07 0.8: the schema's `kind` field gains `view` (a kind page) and `reference`; each kind's group, milestone, and Swift name are taken from the reference index and from swift-tern-sdk's `main`, to be checked against the pinned tag in 0.11; the gallery lists kind pages under a Kinds group with `kind-<name>` slugs; the design guide says Tab and Shift-Tab move focus and `[` and `]` switch views, where the reference guide uses Tab for views, and that a page must read at 40 columns; a kind page is `ready` when the owner approves its wireframes. No colour role or tone value is added to `tokens.md`: tones are settled with their drawing sheet. (owner to weigh)
- 2026-12-07 0.3: wrapping is an option of `Flex` and the `Flow` component and its page are gone. A `percentage` or `ratio` child is sized against its line's own extent both when lines are broken and when a line is solved, so four quarters share one line as they do without wrap; such children are outside the guarantee that a wrapped `Flex` keeps its lines when re-proposed its reported width (the alternative, the whole width in both places, breaks four quarters 3 and 1). A child with no constraint keeps its natural width on a wrapped line and moves to a new line rather than shrink. Lines have no main-axis alignment. `Flex` reserves nothing for lower tiers, because every child starts at its own minimum before any tier grows, which answers plan 036's question about its tiers. (owner to weigh)
- 2026-12-07 0.5: environments are compared by value, with the identity of a value's box as the fast path, so a value passed down unchanged equals itself whatever its type; the alternative, one storage kept across updates, would need every modifier and stack to reuse the previous update's storage. `Spacer` and `Divider` stay publicly `Equatable`, which is what keeps them clean on an idle update. An app's own `Layout` that is not `Equatable` is laid out again on every update. The check rules exempt only the library's `ZStack` and `ScrollView`, matched by module. `ScrollView` and `SplitView` lay out the values their bindings held when the view was built. (owner to weigh)
- 2026-12-07 The kind shells start from swift-tern-sdk's `main` (`9d38b75`) and not from a tag, and every kind stays `package` until the tag it is checked against exists; the alternatives were to wait for the tag, or to pin 0.4.2, which is known to be stale. The shells are hand-written, one file per kind, and not generated from a table (the lead's call, as 0.11 leaves it). (owner)
- 2026-12-07 0.9, the walk: an app's own view with a `body` is walked through; a `ZStack`, an app's own `Layout`, a `ScrollView`, and a `SplitView` are each one cells node, so a kind under a `ZStack` does not reach a described surface, which matters for 3.3's layers; props are projected as text; everything new is `package`. A node carries a neutral layout value (flex constraint, priority, a fixed frame's width and height), and padding and flexible frames are dropped; the alternatives were a prop bag, or padding carried as insets. A value on a layout's only child belongs to that layout, as layout itself reads it; the alternative changed what layout reads. The library's structural views have no role, an app's own `Layout` takes its role from its type, and a label comes only from a `Text`. A role derived from a type name lowercases a leading acronym whole and treats a plural `s` as part of it (`IDs` gives `ids`). (owner to weigh)
- 2026-12-07 0.9, keys: under a keyed slot with key `X` a node is `X` when the item can hold one node and `X#p` when it can hold several, `p` being its position in the item and not its order among the nodes present, so a node keeps its key when a sibling appears; the alternative documented "the first in order" and remounted both. A keyed slot inside another joins the keys with `/`, since the SDK joins a key to its parent's id with `.`; the alternative required apps to make inner keys unique, and the rule gives `x/x` for `ForEach { Row().id(item) }`. Siblings that still share a key get `key#n` with the smallest free `n`. (owner to weigh)
- 2026-12-07 0.10: an event's value is typed strictly, so an integer, a decimal, `true` and `false` are typed, anything else is a string, and a quoted value is always a string. An event its node ignores fails the step; the alternative let it pass silently. The `event` statement matches described nodes only and its `nth` counts described nodes, so a node under an opaque layout or in a kind's own body cannot be reached by an event, and the failure names that layout or kind. A node receives an event without mutating and answers handled or ignored. A trace's event record gained the node, the name and the value, with a decimal written in plain form and never with an exponent; replay refuses event records. Delivering an event skips `Application.apply`. (owner to weigh)
- 2026-12-07 0.11, the kinds' surface: the kinds and their values are `@_spi(Kinds) public` and not `package` as the entry above says, so `Examples/` can build the catalogue from them; `KindView` stays `package`. The shells follow swift-tern-sdk's `main` at `3c9a712`. Props, slots and values describe under their Swift names (a slot is `header` where the wire says `head`), and the emitter maps them. One role rule gives `calendarView`, `dateView`, `progressView` and `textSpan`. In a file that imports `Tessera` and the kinds, `Text("x")` and `Spacer()` build the kind, while `Text(TextSpan)`, `Text([TextSpan])` and a bare `Alignment.center` are ambiguous and are written `TesseraWidgets.Text` and `TesseraWidgets.Alignment`; which `Text` survives when the kinds go public is open. `IconName` mirrors the SDK's 190 icons as cases; the alternative was a string wrapper. Enums the SDK leaves open are closed here. A prop the reference has no row for is left out (`Toast`'s action label, `Input`'s `typeahead`), and `El` keeps a `text:` argument the SDK takes as leading string children. Where a page chose a Swift label over the reference's (`selection`, `isOn`, `bounds`, `naturalSize`, `lineLimit`, `truncationMode`, `columns`, `fileExtension`), the kind's table test names the reference prop it covers. (owner to weigh)
- 2026-12-07 0.11, the fallback box and the props every kind takes: the box's label is the text of the first prop named `title`, `head`, `label`, `name`, `path` or `tag` and never the kind's content, so `Avatar`, `Chart`, `Image`, `Seg` and `Toast` have none; the alternative let each kind pick its own. A named slot with content starts with a dim `name:` line, the box is never under two rows, and a cut title ends in `…`. For the props every kind takes, the modifier nearer the view wins, where the SDK takes the last applied; `hidden` and `hovercard` are left out; and a kind inside a fixed `frame`'s cells node is not described. The kinds' `frame` records its bounds and does not lay out, and the layout's `frame` lays out and is not described, with the same labels in a different order; the proposal is that the kinds' `frame` does both, before 0.13. Values follow three rules: a case with several payloads is a record of one field, a `nil` entry in a list is the name `none`, and a prop that is a flag or a text is two Swift properties. (owner to weigh)
- 2026-12-07 0.6: where a terminal does not cluster, the row after a multi-code-point grapheme is repaired by writing blanks to the right margin; the alternative turned autowrap off (`?7l`) around the row. With no mode 2027 report, the detected terminal decides: Ghostty, iTerm2 and WezTerm cluster; kitty, Apple Terminal, Windows Terminal and Rex are taken not to; a nested terminal never is, and Zellij is not detected. `Mode.graphemeClustering` is not among the modes an app sets, the session enables 2027 only where the terminal reports it reset, and it leaves it as it found it on exit and suspend. The harness's terminal reports 2027 set. `TerminalCapabilities.graphemeClustering` is public. (owner to weigh)
- 2026-12-07 `Row` and `Col` stay as the SDK-named kinds beside `HStack` and `VStack`, over one implementation: they draw by laying out through the existing stacks and `Flex`, never as a fallback box, while `HStack` and `VStack` stay the spelling that counts cells. The kind `Spacer` is renamed in Swift, keeping the wire name `spacer`, so `Spacer` always means flexible space; it becomes `SpacerView`, by the rule that names `CalendarView`, `DateView` and `ProgressView`, where the alternatives were `Gap`, `FixedSpacer` and `VerticalSpace`. The alternatives were to keep the two sets separate, or to drop the three kinds and give the layout views the reference's props. (owner)
- 2026-12-08 0.12, the catalogue: the app is `elements`, with one fixture per page (`elements/<page>`) and every state also an app of its own (`kinds/<kind>/<state>`). Its keys are `[` and `]` for pages, `j`, `k` and the arrows for states, `Home` for the first and `q` to quit, and switching pages returns to the page's first state. A state is named after the reference's section without the kind's word, a step is `-step-N`, a preview is `preview` or `preview-<name>`, a section whose name would be `preview` is `preview-section`, a section that names no kind keeps its whole title (`empty/blank-pane`), and a kind whose every section is a gap gets a state `minimal`. The reference's preview variants are not catalogued. A state that sets a prop the kind lacks is left out whole and listed as a gap; the alternative drew it without the prop. Two states of a kind never draw the same view: where the reference tells two previews apart by something outside the node (a host setting, the layer it is placed in, the document's focus), one is drawn and the other is a gap; the alternatives were to leave such previews out, or to give a state a layer, a focus and blob bytes. Content the reference places in the dock or a layer is drawn in place. The reference's `title` is drawn with `.help`, `aria` with `.accessibilityLabel`, `min` and `max` with `.frame`, an image's `href` with `.link`, and an icon's alias with the icon it names. (owner to weigh)
- 2026-12-08 0.12, how `Row` and `Col` lay out: the named gaps are 0, 1, 1, 2 and 2 rows along a column and 0, 1, 2, 3 and 4 columns along a row, and a stack with no gap set has none; the row counts are with the owner. `wrap` with `justify` wraps and ignores the justification; a `Col` records `wrap` and ignores it, as the reference does; `baseline` and `stretch` align as `start`. A justified row fills the width it is offered, through a private layout in `TesseraWidgets` built on the flex resolver; the alternative was a justification option on `Flex` in `TesseraLayout`. A justified column takes its content's height and draws as a plain one, since in the reference a column's height is its content's unless something sizes it; the alternative filled the height offered, which drew gaps of thirty rows the reference never draws. A wrapping row takes at most the height it is offered and cuts the lines past it. The kind `SpacerView` has the role `spacerView`, and the wire name `spacer` appears only on its kind page until the emitter maps roles. (owner to weigh)
- 2026-12-08 the reference prop check (owner to weigh): a kind page's `props:` is the union of the wire props the SDK's builders write at `3c9a712` and the props the reference's sample data sets that the SDK has no builder for, since the SDK alone lacks the picker's `modal`, `search`, `anchor`, `flow` and `completion`; the alternative is the SDK's props only, which a script can regenerate whole. A common prop's name is on a page only when the kind's builder writes it as a prop of its own (a breadcrumb's `max`) or, for `actions`, `hidden` and `hovercard`, when the builder or the samples set it, and those three are left out per kind rather than once for all, so the check fails when one kind gains one. `props:` is a block list, which makes each page 5 to 36 lines taller; one line of names would be shorter and the schema could not check it. `scripts/kind_props.py` compares the pages with an SDK checkout and is run by hand, since the SDK is not a dependency of the package; its fixture tests run in `quality:kinds`. The sample-only props are kept by hand. The reasons in the suite's `leftOut` are the implementing agent's wording.
- 2026-12-08 how the kinds' `frame` lays out (owner to weigh): the kinds' `frame`, whose bounds are `Extent`s, records its bounds and lays them out; Tessera's `frame`, whose bounds are cells, stays a separate overload, so the two are not one modifier. A frame larger than its view places the view at the top-leading corner, where Tessera's centres. A fraction is of the enclosing `Row` or `Col`: the stack publishes its length to its children, and a child that is cut is offered the length whose fraction comes to its share, since a layout can hand a child nothing but an offer; the alternative is a channel in the core layout that carries the stack's length. A greatest bound on a kind the fallback box draws is described and not laid out, so a placeholder is never capped and a scroll's picture keeps its lines; it applies once the kind is drawn. The alternative was to let the catalogue's states stop setting it.
- 2026-12-08 how `Row` and `Col` share room (owner to weigh): a row or column that does not wrap follows the reference's `FlexRow`. Spare room goes to growing children by `grow`; children that do not fit are cut to one common size, none below what it takes when offered nothing; a child with `shrink(0)` or `basis(.content)` keeps its size; a fractional `basis` is read by wrapping rows only, as in the reference. A column grows and spreads its children only when it is given a height (its own least height, its `grow` in a column that has one, or a `Row` with `stretch`), and hugs its content otherwise; that travels in the environment, is reset at the fallback box, and passes through a plain Tessera view. `stretch` offers each child the whole cross length; `baseline` lays out as `start`, since a row of cells has no baseline below a first line. An empty child that does not grow takes no room and no gap. A row given a length reports at most that length and its children past the edge are cut; offered no length it answers its children's least lengths, as the reference does.

## Discoveries

- The spike drew the design guide's Deploys page from thirteen kinds, once, as cells at 80 and 40 columns and through swift-tern-sdk 0.4.2 into swift-tsp's offscreen render, with a `select` event coming back and the next frame a minimal diff. The page and the kinds imported only Tessera. — [one page, two surfaces](../research/spike-one-page-two-surfaces.md)
- Of the spike's thirteen kinds, four were stacks with a text leaf, four were a single text leaf, three sat on a wrapping row the spike wrote, and two (`table`, `status`) measured themselves through private layouts that each restated "drop by priority, give the rest to the grow child". No kind used `Flex` or `Text`. — the same; slices 0.1, 0.3, 1.5
- The spike's walk treated undescribed views as transparent, which cannot tell a kind's own cells from an app's undescribed view, and dropped a plain `Text` inside a described `col` without a report. Its host kept a fixed 80x24 graph and never laid it out. — the same; Contract 2 through 4
- TSP gives a program the surface's width in columns in the `hello` reply and in `resize` events, and a `rows` node is ANSI lines with a `cols` prop, which is what Contract 4 needs. The reply's width is optional (`columns: Int?`), so slice 0.13 chooses and records the width a cells node gets before the first `resize` on a surface that sends none. — `swift-tern-sdk` `Sources/TernWire/Event.swift` and `TerminalMessage.swift`; the reference's `elements/text.md`
- `TernCore` and `TernWire` import no Foundation and cross-compile for Linux; Windows was not built, and Tessera's own Linux cross-build failed in the spike's environment on a toolchain mismatch, not on code. — `FINDINGS.md`; slice 0.13 settles both on the guests
- swift-tern-sdk's `Kind.reference` lists the same 74 kinds as the reference index, in nine pages: layout 9, text 7, data 14, lists 9, motion 9, input 11, chrome 4, work 10, el 1. Several builders (`kv`, `stats`, `seg`, `input`, `select`, `switch`) were not yet written on its `main` at `77065c5`. — `Sources/TernWire/Node.swift`; Contract 12
- swift-tsp's fixtures hold 38 top-level recordings (24 of omp, 14 of the TypeScript SDK) and 57 more under `gallery/`. — `Tests/TSPWireTests/Fixtures/`; slices 0.14 and 5.5
- omp sends 43 of the 74 kinds and never sends 31, 12 of them input kinds, so no existing program proves the whole inventory as an interactive cell UI. For the roughly 45 kinds with no Tessera design page nothing says what a right cell drawing is, which is why each milestone opens with a drawing sheet. — [the report](../research/view-layer-approaches.md), parts 3 and 7
- `HarnessCLITests`' completion tests fail intermittently, with extra blank lines on stdout, while several builds run on the same Mac; they passed in both gate runs on a quiet machine. — reports of 0.4 and 0.5; a race between parallel tests is suspected and not shown
- Over SSH the login keychain is locked, so SwiftPM cannot download the `GhosttyVTLibrary` binary artifact (status -25308) and `core:test` stops before compiling; `swift package resolve --disable-keychain` fetches it. — the first gate run of 0.4
- A language server rooted in a checkout rewrites its `Package.resolved`, dropping the `swift-issue-reporting` pin, as a plain SwiftPM command does. — the main checkout and three slice checkouts, 2026-12-07
- In a `VStack`, `Spacer().layoutPriority(1)` always gets 0 rows: the priority wrapper is proposed no height, so the `Spacer` falls back to its `minLength`. The fair distribution of 0.2 therefore does not reach a prioritised spacer on the vertical axis. The base commit behaves the same. — 0.2's critic, `ViewGraph.swift` where a priority wrapper measures its child; not fixed
- `tessera check flex 80x24` reports 17 `measured-within-proposal` violations on the base commit: the demo's bars are wider than their allocations. — 0.5's report, confirmed byte-identical on `2bc394a` by its critic; 0.3 sizes the wrapping page's texts to their allocations
- `scripts/check-package-boundaries.py` reads `swift package dump-package` on standard input; run bare it reports "Invalid SwiftPM package description". — 0.9's report
- A commit made with `git commit -a` in a checkout a language server watches can carry the rewritten `Package.resolved`; two slice commits did and were amended before landing. — 0.1 and 0.9
- An idle update of a 3,504-node tree with four extra environment keys took about 13 ms before 0.5's second round and about 7 ms after (debug build, median of 30): each node had walked the whole environment twice. — 0.5's report, review round 1
- The `adopts Application` tests in `TesseraRuntimeTests` crash on build files left from before a rebase; rebuilding the target clears it. — 0.5's critic, round 2
- A test that waits on a silent fake terminal and has no time limit hangs at 0% CPU for as long as it is left: `injected probe image ID reaches the active Kitty graphics query` did for 26 minutes when its copy of the probe mode list differed from the session's. — 0.6's critic, reproduced
- `Examples/` is a separate package and cannot call `describedNodes()`, which is `package`: a test of a kind's description lives in the main package's tests, or reads the projection. — 0.9's report
- A `RuntimeNode` is 328 bytes with and without the flag that marks a node the layout did not place. — 0.9's report, review round 2
- swift-tern-sdk's kind list is `Kind.reference` in `Sources/TernWire/Node.swift`, its kinds by reference page are in `Tests/TernSDKTests/BuilderCoverageTests.swift`, and each kind's props and slots are in `Sources/TernSDK/Kinds/<Page>*.swift`; where they and the reference disagree, the reference wins. — the SDK session, 2026-12-07
- swift-argument-parser keeps the shell a completion script was last generated for in one process-wide value, so candidate lists gain a blank line once a zsh script has been generated in the same process; two `HarnessCLITests` failed about one whole-target run in three until the suite was serialized and asked as bash. — 0.10's critic, round 2, confirmed by a probe
- Two things kept the work Mac's Windows guest from starting remotely. `utmctl` never returns while UTM waits at macOS's first-launch dialog ("an app downloaded from the Internet"), which a Mac where UTM was installed and never opened shows on the first `open -a UTM`: a run sat on `utmctl list` for fifty minutes, from SSH and from a Rex tab alike, because `vm.py` gave the call no time limit (it now gives it ten seconds). With the dialog answered, `utmctl` over SSH fails at once with `OSStatus -1743`, and the same call from a Rex tab in the desktop session works, so `vm:windows-start` ran from a Rex tab; push and test then ran over SSH. A screenshot taken from a Rex tab showed the dialog; `screencapture` works there. — the lead, 2026-12-07
- Through a ConPTY under OpenSSH in the Windows 11 guest, the console keeps only the first code point of a multi-code-point cluster: the `text` demo's emoji row comes back as `👩|🧑|🇯|❤️|`, where the app wrote a ZWJ sequence, a second one, and a flag. The mode 2027 query and its answer do not appear in what the console sends on, so that path never enables clustering. What Windows Terminal draws for the same row was not looked at. — the lead's smoke of the `text` demo, 2026-12-07
- Drawing every Layout kind through `tessera check` showed three faults in the fallback box that no kind test had: it laid one frame over its heading and content, so `siblings-disjoint` failed for every box; given fewer rows than its content it measured outside its proposal; and the `text` kind passed its box no text. The box is now drawn from edge runs beside its heading and content, lays its content out at full height and clips it, and still places content it has no room for, so a kind's children stay in the node tree. An app's own flexible view in a fallback kind's slot now gets its ideal height and is clipped, where it filled the box before; nothing in the repository does that. (owner to weigh) — 0.12's contract and the fallback fix's critic, 2026-12-08
- Goldens under `Examples/KindGoldens/` are forced to LF in `.gitattributes` and left out of codespell (in `.codespellrc` and in the hk step, which passes files by name): a Windows checkout with `core.autocrlf` would otherwise fail every byte comparison, and a line cut by the box ends in a fragment of a word. The guest's suite cannot show the first, since `vm:windows-push` delivers files with line endings untouched; CI's Windows leg is its first proof. — 0.12's critic, 2026-12-08
- Two page authors each deleting their own line from a list of unfilled pages conflict in git whenever the lines are neighbours, so the catalogue has no such list: a page is filled once it has states, and `GoldenFileTests` fails on a golden that belongs to no state. — 0.12's critic, by a scratch-repository merge
- A measurement cache hit in `ViewGraph` restored only the node it was taken of, so a layout that measured a subview under one proposal, then another, then the first again drew the subview's descendants as sized for the second: a wrapping row asking for its least height recorded `badge/default`, `card/tones` and others blank. Only chains of views with no layout among them were affected, since a layout's subviews are measured again before they are placed; placing any node now does the same for its children, each a hit in the pass's cache. — the senior agent's fix for 0.12 and its critic, 2026-12-08
- A wrapping `Flex` measures every line whatever height it is offered: eight twelve-letter words at thirty columns measured four rows where one, two and three were offered, which `measured-within-proposal` reports, where a stack taller than its offer gives only `frame-inside-clip` warnings. `TesseraLayout` is unchanged; a wrapping `Row` clamps to its offer in `TesseraWidgets`, which cuts whole lines where a stack would compress each. Fixing `Flex` would let the clamp go. (owner to weigh) — 0.12's probe and its critic, 2026-12-08
- What the catalogue's 32 gaps say the kinds lack against the reference's sample data: the common props `hidden` and `hovercard` (on `el`, `agent` and a code fold); on a text span `href`, `cite`, `fx` and `status`, and on `text` `spend`; an `el` type for a text input; the meter style `wave`; a scatter chart and a chart's axis props; `access` on `tool`, and a `shell` kind for a run's command; `disabled` on `editor` and `typeahead` on `input`; a card's `kind` and `expansion`; an icon name that carries a role prefix, an alias or an unknown name, on `icon` and `avatar`; on `picker` the props `modal`, `search`, `anchor`, `flow` and `completion`, a tiles layout, an image on a mark and a preview placed aside; and a way for `ansi` to show its codes undecoded. Without `hidden`, no `editor` state shows `gutter`, `virtualText`, `nowrap`, `topline`, `followCursor`, `highlight`, `variant` or its buttons. — 0.12's pages and their critics, 2026-12-08
- Until a kind is drawn, its goldens hold only its box, name and title, so most pages' goldens cannot show a wrong prop, and states that differ only in props (a checked and an unchecked `el`) record the same picture; the pages' values were checked against the reference by reading. Three states are taller than any screen as boxes (`icon/glyphs` at 104 rows, `overlay/preview-sheet` at 125, `el/tags` at 58): `GoldenTests` checks each state at its own height, and `tessera check` at 80x24 fails on `icon/glyphs` and on `col/default` at 40x24, whose least height is 25 rows. — 0.12's pages, 2026-12-08
- A global git ignore with macOS's `Icon` entry hides new files under `Examples/KindGoldens/icon/`, which then need `git add -f`; the six recorded there are tracked. Nine page builds at once on one Mac ran into the system's limit on open files. — 0.12's fan-out, 2026-12-08
- Listing each kind's reference props showed lacks the catalogue's gaps had not: `toast` has no button, so the `action` and `label` the SDK's `onAction` writes have nowhere to go; `actions` is set on `button`, `editor`, `el`, `image`, `item`, `kbd`, `seg` and `text`, and `hidden` on `text` as well as `col`, `editor` and `el`; `editor` has no `disabled`. Sixteen kinds have a prop left out, 35 props in all, each named with its reason in the `Prop coverage` suite. Thirteen kinds write a common prop's name as a prop of their own (`max` on `avatars`, `breadcrumb` and `list`, `min` and `max` on `calendar`, `chart`, `date` and `slider`, `min` on `split`, `title` on `empty`, `picker`, `prefs` and `trace`, `href` and `title` on `tool`), so a check that counted the common props as covered everywhere missed them. The check sees a missing prop, not a missing value: `el`'s `input` type `text`, the meter's `wave` style, the picker's `tiles` layout and icon names stay in the catalogue's gaps. — the reference prop check
- Laying out the sizing props left two limits: a child grown past its fractional greatest bound is capped against its grown share, so its slot can keep a gap, and a fractional least bound is no floor when the row shrinks the child. `split/default` did not move, since its bounds are already met and its `grow` sits in a column given no height, and `col/default` at 40x24 still measures 25 rows. A review found that `Col(alignment: .stretch)` had narrowed to its widest child, that a frame placed in bounds larger than itself did not clip, and that a layout value read down a chain of single children reaches through a `VStack` or padding, so whether a frame is around a placeholder is decided from the frame's own content. — the sizing props

## Outcome

Not started.

## References

- Plan 036, [Build the Phase 4 view layer with the tooling that proves it](phase-4-view-layer-and-developer-tooling.md): the tooling this plan stands on, and the text of the slices this plan cites by number.
- The spec: [Phase 4](../spec/phase-4.md), its [architecture](../spec/phase-4/architecture.md), [state model](../spec/phase-4/state-model.md), [identity model](../spec/phase-4/identity-model.md), [testing posture](../spec/phase-4/testing-posture.md), and [the 1.0 surface](../spec/phase-4/prerequisites-and-scheduling.md); the [risk register](../spec/risk-register.md).
- The catalog: [design](../design.md), [tokens](../design/tokens.md).
- Research: [Phase 4 salvage review](../research/phase-4-salvage-review.md), the port map for the archive tags.
- Research: [View-layer approaches](../research/view-layer-approaches.md), the report this plan carries out, and [One page, two surfaces](../research/spike-one-page-two-surfaces.md), the spike that qualified it. The owner's annotations and go-ahead of 2026-12-05 are not filed; their substance is in Decisions.
