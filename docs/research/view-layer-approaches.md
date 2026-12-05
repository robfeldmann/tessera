---
type: research
observed: 2026-12-05
status: resolved
description: Four approaches to Tessera's 1.0 view layer (one tree of kinds, Tessera's own views lowered, a kind library on Tessera's primitives, the SDK's builders), a recommendation, and an order; the owner chose the kind library after a spike.
---

# Tessera's view layer: approaches, a recommendation, and an order

## Question

What should Tessera's 1.0 view layer be, given that Tern's inventory of 74 kinds exists and the owner wants one app source to run in a plain terminal and in Tern? The report below compares four approaches, recommends one, and orders the work. Its outcome is under Conclusion at the end; the spike it asks for is [One page, two surfaces](spike-one-page-two-surfaces.md).

Written 2026-12-05 for the owner, by the principal engineer the swift-tsp lead asked. Nothing was built or run; no repository was changed. A claim marked **(scout)** was read by a helper agent and not reopened by me; a claim marked **(inference)** is my reasoning and no file says it. Calls that are yours are marked **(owner to weigh)**.

## 1. The answer in ten lines

1. **Approach:** make Tern's inventory a library of Tessera views built on Tessera's own primitives. Each kind (`table`, `stats`, `tabs`, `input`…) is one Swift view with two outputs: a cell drawing composed from Tessera's stacks, text and styling, and a description (a role and its props) that an optional product sends as TSP. It is the pattern omp already ships: every omp component has `render(width)` for cells and an optional `describe()` for Tern (`packages/tui/src/tui.ts`, lines 254 to 278).
2. **Keep the foundation.** `ViewGraph`, the `LeafView` seam, the `Layout` protocol, the stacks and Flex, the harness, the scenario language and the goldens all stay. What changes is what `TesseraWidgets` holds: the inventory's kinds in place of the 23 widgets of `docs/design/widgets/`, most of which have a kind anyway.
3. **"omp can draw most or all of it" is half true.** omp describes 43 of the reference's 74 kinds to Tern and draws its own components in cells; 31 kinds it never sends, and 12 of those are input kinds (`select`, `switch`, `slider`, `field`…). Stencil's own fallback, `plain()`, prints a view once as text and takes no keys. So there is no existing proof that the whole inventory works as an interactive cell UI. I still think it does, because the protocol sizes everything in `ch` and `lines`, colours only by tone, keeps selection and text as props the program sets, and leaves every key to the program.
4. **Four things Tern does for a program that Tessera must do itself in cells:** lay each kind out, move focus, run a clock for the moving kinds, and hold scroll positions. These are the paused plan's styling, focus, mouse, scroll and animation slices. They are still needed; they are reordered so each arrives with the demo that needs it.
5. **The spec:** its thesis stands. It needs one new page (I call it "The kind layer"), revisions to seven pages, and the plan's non-goal "A `TesseraTern` backend" reversed. Slices 7 to 21 are replaced, not patched.
6. **The order:** a contract and a fallback first, then five demos cut by family of kinds (a status page, a dashboard you drive, a settings form, a live log, a conversation), then the intro app on both surfaces.
7. **The first milestone, "Every kind on screen":** an elements app with nine pages, one per page of the reference. In swift-tsp's viewer it looks finished on the first day, because Tern draws the kinds. In a plain terminal every kind is a labelled box. The count of boxes is the number every later milestone lowers.
8. **Before any of it, one night's spike,** "One page, two surfaces": the design guide's dashboard page in about ten kinds, drawn as cells and sent to swift-tsp's viewer from one tree, with one event coming back. Its result picks between this approach and its two nearest rivals (part 5).
9. **What can go ahead tonight whatever you choose:** the library fixes of Slice 7 and the styling half of Slice 9 (styles, tones, wrapping, borders). Every approach here needs them.
10. **What is most likely wrong:** that one view per kind stays cheap with two drawings to keep in agreement, 74 times over, on a protocol that is a few weeks old in your hands (the reference copy is dated 2026-11-21) and may be replaced by whatever Rex adopts.

## 2. What exists and what it is worth

**Built and merged (Slices 1 to 6 of [plan 036](../plans/phase-4-view-layer-and-developer-tooling.md), Progress):** terminal colour reports; seams for the harness; `TesseraRuntime` with the `Application` contract; `TesseraHarness` with the registry, viewports and the `tessera` command (`apps`, `launch`, `run`, `shot`, `tree`, `check`, `replay`); the scenario language (`.scn`); text and grid goldens (`.txt`, `.grid.txt`); the projection, locators, five invariant rules, cost bounds and traces. 838 tests at Slice 5 by the plan's own count. Slice 6.5 (docs in normalized form) is the only active work; Slices 7 to 21 are paused since 2026-12-05.

**The view layer that exists (scout, under `Sources/`):**

| Module | What is there | What is not |
| --- | --- | --- |
| `TesseraCore` | `View`, `ViewBuilder`, the `LeafView` seam (`makeState`, `sizeThatFits`, `render(in:)`, `handleEvent`), `Text`, `ForEach`, `AnyView`, `EquatableView`, `Binding`, `EnvironmentValues`, `ViewGraph` (843 lines: update, layout, render, dump) | key dispatch (a stub that returns `.ignored`), focus, any role on a node, colour, text wrapping |
| `TesseraLayout` | the `Layout` protocol, `HStack`, `VStack`, `ZStack`, `Spacer`, `Flex` with `FlexConstraint`, `frame`, `padding`, `Divider`, layout priority | Flow, Grid, borders, backgrounds |
| `TesseraWidgets` | a static `ScrollView` (about 130 lines), `SplitView` geometry (596 lines, no input) | every control, every collection, mouse, scroll interaction, animation |
| `TesseraRuntime`, `TesseraHarness` | the app contract and the whole tool chain above | live inspection (Slice 19) |

**Also on hand:** 8 demos and 16 scenarios (scout). The design catalogue under `docs/design/`: 21 primitive pages and 23 widget pages, most `ready`, none of the widgets implemented. [`docs/design/tokens.md`](../design/tokens.md): the roles accent, info, success, warning, error and secondary, three colour tiers, `NO_COLOR`, glyph families with ASCII fallbacks, an icon catalogue. Two archive tags (`archive/phase4`, `archive/phase4-review-loop`) holding earlier styling, focus, pointer, Toggle, Picker, Stepper, a 623-line text field editor, List, Table and Grid, with known defects and a port map in [`docs/research/phase-4-salvage-review.md`](phase-4-salvage-review.md) (scout).

**What the foundation gives a view layer.** A graph with identity (slot paths, keyed `ForEach`) that can say why it redrew; integer layout that is tested as tables; a seam (`LeafView`) where a view measures and draws cells itself; controlled state through `Binding`, with no hidden state store; and tools that draw any app at any size with no terminal, pin the result as text, find nodes by locator, and play a scenario. That last part is the expensive part and it is done. It is also exactly what swift-tsp had to build in its second week (its render command, snapshot library and scenario runner).

**What a restart would throw away.** Of view code, little: stacks, Flex, `Text`, a static scroll view and a split view, perhaps 3,000 lines (inference from the scout's sizes). But the tools hang off `ViewGraph`: the projection, the locators, the invariant rules and the goldens all read its nodes. Replacing the graph means rebuilding or re-pointing Slices 3 to 6. So "start over" is cheap for the views and dear for the graph. No approach below needs the graph replaced; two of them stop using the public `View` composition and the public `Layout` protocol.

**What nearly every widget page turns into.** Your note of 2026-11-30 ("Tessera native in Tern and a Swift Tern SDK", in his notes) left open whether each Tessera widget has a TSP kind. Having read both lists, it does, with few exceptions:

| Tessera's page | The inventory's kind | Tessera's page | The inventory's kind |
| --- | --- | --- | --- |
| Button | `button`, `buttons` | Table | `table` |
| Toggle | `switch` | TabView | `tabs` |
| Picker | `select`, `picker` | Form | `field` in a `col` |
| TextField | `input`, `editor` | ProgressView | `progress`, `spinner` |
| ScrollView | `scroll` | LabeledContent | `kv` |
| SplitView | `split` | Label | `icon` with `text`, `item` |
| List, Section | `list`, `item`, `section` | Badge | `badge` |
| Outline | `tree` | KeyLegend | `status`, `seg`, `kbd` |
| Markdown, CodeView | `md`, `code` | ContentUnavailableView | `empty` |
| Image | `image` | Callout | `card` with a tone, or `toast` |
| Divider, Box | `rule`, `card` | **Stepper, MultiPicker** | **none** (`slider` is nearby) |

The other way round, about 45 kinds have no Tessera page: `stats`, `tree`'s cousins `json` and `trace`, `menu`, `menubar`, `nav`, `breadcrumb`, `pager`, `chart`, `meter`, `elapsed`, `rate`, `shimmer`, `skeleton`, `slider`, `otp`, `calendar`, `date`, `toast`, `diff`, `ansi`, and the ten work kinds (`tool`, `agent`, `message`…).

## 3. What "Tern's inventory in a TUI" really takes

**The evidence, measured.** The reference's index (`tsp-client/spec/elements/index.md`) lists 74 kinds; Stencil's wire file has 77, adding `web`, `doc` and `shell` (scout, `tern-sdk/typescript/src/wire.ts`, lines 17 to 95).

- **omp** does not draw the inventory as cells. It draws its own components as cells, and where a component can also name itself as a kind it sends that kind to Tern; where it cannot, Tern gets the component's cell text as a `rows` node (scout, `packages/tui/src/native/reconcile.ts`, about lines 921 to 954). It sends 43 of the 74. It never sends 31: `effort`, `empty`, `scroll`, `split`, `stats`, `avatar`, `avatars`, `carousel`, `attachment`, `skeleton`, `menu`, `menubar`, `nav`, `breadcrumb`, `pager`, `select`, `switch`, `slider`, `otp`, `calendar`, `date`, `field`, `toast`, `tool`, `trace`, `message`, `suggestions`, `questions`, `stacktrace`, `block`, `el` (scout). Its `picker` has no cell form of its own. How good its cell drawings are for the 43 was mostly not opened.
- **Stencil's fallback** (`plain()` in `tern-sdk/typescript/src/plain.ts`, scout) turns a view into lines of text once. It reads no keys, redraws nothing, and uses the width only for rules. Of 77 kinds it keeps the structure of 35 as text, degrades 33 (a `button` is `[Label]`, `tabs` show only the active one, a `select` loses its options), replaces or drops 5 (`icon`, `skeleton`, `image`, `media`, `attachment`), and flattens 4 (`split`, `scroll`, `web`, `block`). It drops tones, so a `badge` whose colour was its meaning prints as bare text. `ask()` without Tern returns "unsupported"; it does not prompt.

**The 74 kinds by what they need in cells.** Each kind appears once, under its hardest need.

| Group | Kinds | Count | omp | Stencil's `plain()` | What Tessera needs |
| --- | --- | --- | --- | --- | --- |
| Plain marks and text | `text`, `rule`, `spacer`, `badge`, `kbd`, `icon`, `avatar`, `avatars`, `seg`, `effort`, `breadcrumb`, `pager`, `rows`, `ansi`, `progress`, `meter` | 16 | sends 11; not `effort`, `avatar`, `avatars`, `breadcrumb`, `pager` | text kept, tones lost; `icon` dropped; `progress` as `[####----] 50%` | styles and tones, wrapping, the glyph and icon tables of `tokens.md`. None exists yet. |
| Layout Tessera has | `col`, `row`, `card`, `section`, `empty`, `kv`, `stats`, `item`, `status`, `tool`, `agent`, `checklist`, `message`, `stacktrace`, `block`, `prefs` | 16 | sends 10; not `empty`, `stats`, `tool`, `message`, `stacktrace`, `block` | head line over indented body; `row` joins with spaces; `stats` on one line | stacks, Flex and padding (built), plus borders and Flow for wrapping rows (not built) |
| Layout Tessera lacks | `table`, `tree`, `trace`, `json`, `md`, `code`, `diff`, `chart`, `scroll`, `split`, `overlay`, `toast`, `carousel` | 13 | sends 8; not `scroll`, `split`, `carousel`, `toast`, `trace` | aligned columns for `table`; raw source for `md`, `code`, `diff`; sparkline for `chart`; `scroll` and `split` flattened | column sizing that hides low-priority columns, indent guides, a Markdown layout, highlighting, interactive scrolling, a layer above the page |
| Input and focus | `editor`, `input`, `button`, `buttons`, `select`, `switch`, `slider`, `otp`, `calendar`, `date`, `field`, `list`, `tabs`, `picker`, `menu`, `menubar`, `nav`, `suggestions`, `questions` | 19 | sends 7; **not 12 of them**; `picker` only natively | all static: current value as text, nothing reads a key | key routing, a focus order, a text editing model, mouse hit testing, popovers |
| A clock | `spinner`, `shimmer`, `skeleton`, `elapsed`, `rate` | 5 | sends 4 and stops its own timers, because Tern animates (scout, `native/quiet.ts`) | label only; `skeleton` dropped | a clock in the environment and a tick requirement (the spec has the page; Slice 17) |
| Cannot be cells | `image`, `media`, `math`, `attachment`, `el` | 5 | sends 3 | `[image]`, `[path]`, raw source | a labelled text stand-in; terminal graphics for `image` later |

**What does not survive in cells, however well the kinds are drawn.**

- **The sans font and the two densities.** The design guide's first rule is "Open apps in sans", and its sixth is two control sizes. A terminal has one font and one row height. Tessera's cell drawing keeps one density.
- **Tern's layout.** In Tern the program says `grow`, `min`, `max` and Tern lays out. In cells Tessera decides every position, so each kind needs a written cell layout rule. This is the largest part of the work and no source supplies it for the 31 kinds omp never sends.
- **Tern's clock and scroll.** Tern animates a `spinner` and holds a `scroll`'s position with no help from the program. In cells the program's runtime does both, which means ticks and redraws, and scroll offsets held as state.
- **The pointer and the hover.** "Tern owns the pointer" (the guide's ninth rule). In cells, clicks and the wheel work where the terminal reports the mouse; `hovercard`, the hand cursor and context menus mostly do not. `href` survives as a terminal hyperlink.
- **A button that never takes focus.** In Tern a `button` is clicked or reached by its declared key. That suits a terminal better than SwiftUI's focus ring does, but it differs from Tessera's Button page, which gives a button focus (part 9).
- **Read aloud, structured copy, CSS, `el`.** Tern reads kinds aloud and copies them with structure; cells copy as text. An `el` with CSS can only be approximated the way `plain()` does it.
- **Pictures and typeset math.** A stand-in with the alt text; `math` as its source.

## 4. Four approaches

Titles, so they can be named without letters: **One tree of kinds** (A), **Tessera's own views, lowered** (B), **A kind library on Tessera's primitives** (C), **The SDK's builders are the view layer** (D).

| Point | A. One tree of kinds | B. Tessera's own views, lowered | C. A kind library on Tessera's primitives | D. The SDK's builders are the view layer |
| --- | --- | --- | --- | --- |
| What the author writes | Kinds only, as values: `Table(...)`, `Stats(...)`. No `View` protocol of his own. | SwiftUI-like views from the 23-widget catalogue, as the paused plan has it. | Kinds for the page; stacks, `Text` or his own `View` for anything else. | swift-tern-sdk's builders (sketch D or E), unchanged. Tessera is not in his source. |
| State | Props he sets, events back; same as the protocol. | `Binding`, as the spec says. | `Binding`, as the spec says; it maps onto the protocol's `selected` and `text` props. | The SDK's messages (`onClick(.refresh)`), one session. |
| Focus | The renderer's, per kind. | Tessera's focus slice. | Tessera's focus slice, used by the kinds. | The renderer's, per kind. |
| Layout | One cell layout per kind inside the renderer; no public layout. | Tessera's `Layout` protocol, public. | Kinds are bodies of Tessera's layouts; `Layout` stays public. | One cell layout per kind inside the renderer. |
| Animation | The renderer's clock. | The spec's clock and tick. | The spec's clock and tick in cells; nothing sent in Tern. | The renderer's clock. |
| In Tern | Exact: the tree is the wire's tree. | Poor: about 30 kinds reachable; the rest of the screen goes as cell text in `rows`. | Exact for kinds; `rows` for his own views. | Exact. |
| A future protocol of Rex's | The public API is TSP's shape; a different inventory means a new API. | Best insulated: nothing of TSP is public. | The names are TSP's, the seam under them is neutral (role and props); a second emitter is added beside the first. | Tied to the SDK entirely. |
| Cost (inference) | Middle. All 74 cell drawings, plus a renderer that redoes what stacks and Flex do. | Lowest to resume; the lowering comes later and never covers the inventory. | Highest in total: 74 cell drawings, the description, the emitter, and the substrate. | Lowest in Tessera, but it waits on the SDK's slices 8 and 9 (the builders for every kind), which are not started. |
| Main risk | No escape for a custom view; Tessera becomes a renderer for someone else's vocabulary. | It does not do what you asked: a Tessera app in Tern is mostly a terminal in a box. | Two drawings per kind drift apart; the work is large. | Tessera stops being a framework and becomes the SDK's fallback; its spec's state and identity pages no longer describe anything public. |
| Keeps of the work done | The graph and tools as an engine; drops public `View` composition and `Layout`. | Everything, and the plan as written. | Everything; the widget pages become the cell contracts of the kinds they match. | The terminal layers and the harness; the view modules become internal. |

**A. One tree of kinds.** Tessera's public view layer is the inventory and nothing else: a tree of kind values, a cell renderer that draws it, an emitter that sends it. It is the most honest reading of "use Tern's inventory", and the two surfaces can never disagree about what the tree means. Its weakness is the same as its strength: there is nothing under the kinds. An app that needs a view the inventory lacks (a hex viewer, a game board, a diagram) has only `rows` or `ansi` to draw into, and the layout work Tessera already tested (Flex, stacks, priorities) is redone inside each kind's renderer where no app can use it.

**B. Tessera's own views, lowered.** Resume the paused plan, and later write an exporter that maps roles to kinds; the plan's Decision 4 already shapes the projection's `role` and `label` "for a later accessibility or TSP export". It is the cheapest tonight and it protects you best if Rex goes another way. But the lowering is thin in both directions: Tessera's catalogue reaches about 30 kinds, so `stats`, `tree`'s cousins, `chart`, the menus and all the work kinds never appear in Tern, and whatever does not lower is sent as cell text. That is the result your note set out to avoid ("without writing the UI twice" means little if the Tern half is a terminal in a box).

**C. A kind library on Tessera's primitives.** `TesseraCore` and `TesseraLayout` stay Tessera's own and stay public. `TesseraWidgets` becomes the inventory: one view per kind, with the inventory's props (tone, title, selected, keys). A kind's cell drawing is an ordinary Tessera body, so a `Stats` is an `HStack` of small columns and a `Card` is a bordered `VStack`. Each kind also gives a description, a neutral value holding a role name and props, which is what the plan's Slice 13 ("Roles and labels in the projection") already meant to add, grown from two fields to a full node. An optional product walks the graph, stops at each kind, and sends its description through swift-tern-sdk's `TernWire` and `TernCore`; a view with no description is sent as `rows` holding its cell text, exactly as omp does. In a plain terminal none of that runs. Its cost is that it is the most work, and that each kind has two drawings (Tessera's cells, Tern's native view) which only tests and your eyes keep alike.

**D. The SDK's builders are the view layer.** The app is written once against swift-tern-sdk. In Tern the SDK talks to Tern. Elsewhere Tessera is the SDK's fallback: an interactive `plain()`, drawing the same node tree as cells and feeding keys back as the protocol's events. Because its input is the wire's node tree, it would draw any program's recording, in any language, in a plain terminal; that is a real product nobody has. But the SDK's API is not chosen (five sketches; `api-sketches/Sketches/README.md` recommends D, you lean D or E), its builders are five slices away, and under this approach Tessera's own spec (identity, state, "declarative at the edge, explicit in the core") describes an engine nobody sees. It also makes Tessera's 1.0 wait on a second project's 1.0.

**A fifth that I looked at and folded in.** "Tessera draws the wire": the cell renderer of D without the SDK's builders, as a tool. I do not recommend it as the strategy, but as a test tool inside C it is valuable: a decoder from a wire node to the matching kind view lets Tessera replay swift-tsp's 38 recordings, its gallery and the elements program as cells. Real programs' screens become Tessera's oracles for free. It is in the first milestone below as tooling, not as public API.

**How the SDK and Tessera relate under C.** Two vocabularies with the same names and props, not one type shared. The SDK's node is a value the reconciler diffs; Tessera's view is evaluated by a graph that owns identity and cell layout; they are different machines. They should read alike on the page (if the SDK takes sketch E's SwiftUI naming, Tessera's kinds take the same names), and both should be generated from one table of kinds and props where they can be: the sketches' README counts 215 prop names and 469 per-kind methods and already suggests generating them. Whether such a table exists as a file yet I did not check (inference that it will).

## 5. The recommendation

**C, "A kind library on Tessera's primitives".** The reasons, in order of weight:

1. **It is the only one that gives you both things you asked for:** apps that drive real TSP UIs, and a framework that draws well in a plain terminal and can draw what the inventory lacks.
2. **It is omp's proven shape,** not a new idea: one component, a cell drawing, an optional description, and `rows` as the catch-all so nothing ever blocks. omp shows that shape survives contact with Tern for 43 kinds.
3. **It keeps the spec's hard-won positions.** Controlled state is the protocol's own model (`selected` and `text` are props the program sets). "Keys are yours, and visible" is the spec's "no implicit Tab handling" said by someone else. The clock page already says a motion view stores no timer.
4. **It keeps the seam neutral,** as your note asked: Core knows a role name and props, never a TSP type. A second emitter for Rex's protocol is added beside the first.
5. **It degrades in the right direction.** If the two-surface part proves too costly, what remains is approach B with a better widget catalogue. Nothing is lost by having tried.

**What would change my mind.**

- **The spike's kinds do not use the primitives.** If the cell bodies of real kinds turn out to be custom drawing in `LeafView` with stacks and Flex unused, the primitives are not earning their place under the kinds, and A is the simpler design.
- **The SDK lands a builder core Tessera's floor can import, with a seam for a renderer.** Then D costs far less than it does today and the "one vocabulary" argument wins.
- **Rex announces a protocol whose inventory differs in kind, not in names.** Then the names in `TesseraWidgets` are a bet lost, and B's insulation is worth its thinness.
- **You decide a Tessera app never needs a view of its own.** Then A.

**The spike, "One page, two surfaces".** One night, one senior agent and a reviewer, in a folder under `spikes/` on a branch that is never merged (the plan's five tooling spikes set the pattern).

- **It builds:** the description value and the hook that lets a node give one; about ten kinds (`col`, `row`, `card`, `stats`, `tabs`, `table`, `badge`, `button`, `status`, `kbd`) with cell bodies using only bold, dim and reverse, since colour is not built; the design guide's page from them (head row, stats strip, tabs, a table with a detail card, a key legend in the dock); an emitter that walks the graph and writes TSP through `TernCore`; and one event back (a row selected in Tern changes the selection in the app).
- **It shows you:** the page as cells at 80 and at 40 columns from `tessera shot`; the same tree drawn by swift-tsp with no window (`mise run render` from the recording the emitter wrote); the page live in swift-tsp's viewer; and one page of findings.
- **What picks what:**

| Result | Reading |
| --- | --- |
| Cell bodies are mostly stacks, Flex and `Text`; describing needed only a walk and an id map | C, as recommended |
| Cell bodies bypass the primitives; each kind measures and draws itself | A: one tree of kinds with a renderer per kind |
| The event's way back needs the SDK's session and messages inside the app | D, or C with the SDK's session as the runtime in Tern |
| `TernWire` and `TernCore` do not build inside Tessera's package on Linux and Windows | C, with the emitter in its own package (decision 4 in part 9) |
| The guide's page reads badly at 40 columns whatever is tried | Keep C's structure; Tessera's own catalogue pages, not the guide, rule the cell drawing |

## 6. The spec

**The thesis stands.** [`docs/spec/phase-4.md`](../spec/phase-4.md) ("declarative at the edge, explicit in the core") is not weakened by any of this; C applies it to a larger catalogue and adds one output.

| Page | Verdict | Reason |
| --- | --- | --- |
| [`phase-4.md`](../spec/phase-4.md) | Stands; one paragraph added | Name the second output: a node may describe itself as well as draw itself. |
| [`phase-4/architecture.md`](../spec/phase-4/architecture.md) | Revise | Three layers and four passes stand. Say where description is read (after update, in place of layout and render when the surface is Tern). Its landing map (steps 8 to 17 of plan 032) is the old order and must be replaced. |
| [`phase-4/state-model.md`](../spec/phase-4/state-model.md) | Stands; one line | Bring-your-own state is the protocol's model too. Add that scroll position and motion are Tern's in Tern and the runtime's in cells. |
| [`phase-4/identity-model.md`](../spec/phase-4/identity-model.md) | Small revision | How a slot path becomes a wire id, and that a `ForEach` key is the protocol's `key`. |
| [`phase-4/frozen-module-and-ownership-contract.md`](../spec/phase-4/frozen-module-and-ownership-contract.md) | Revise | `TesseraWidgets` is the kind library; one optional product for the emitter and what it may import. |
| [`phase-4/what-tessera-keeps-from-swiftui.md`](../spec/phase-4/what-tessera-keeps-from-swiftui.md) | Revise | Add the naming rule for kinds, and what Tessera takes from Tern's design guide and what it cannot (part 3). |
| [`phase-4/slice-07-catalog-integration.md`](../spec/phase-4/slice-07-catalog-integration.md) | Revise | The catalogue is now the inventory. "Controlled-only is the hill to hold" stands and gets stronger. |
| [`phase-4/slice-04-focus-and-key-routing.md`](../spec/phase-4/slice-04-focus-and-key-routing.md) | Stands | Explicit focus ids and no implicit Tab match "Keys are yours". Whether a button takes focus is decision 3. |
| [`phase-4/motion-views-and-the-tick-requirement.md`](../spec/phase-4/motion-views-and-the-tick-requirement.md) | Stands; one line | In Tern a motion kind asks for no ticks. |
| [`phase-4/prerequisites-and-scheduling.md`](../spec/phase-4/prerequisites-and-scheduling.md) ("The 1.0 surface") | Revise | The list of 1.0 components is replaced by the kind table. Its prerequisites rule stays and is why each demo below carries its own substrate. |
| [`phase-4/testing-posture.md`](../spec/phase-4/testing-posture.md) | Revise | Add the catalogue of states, the fallback count, kind coverage, and the two-surface check. |
| [`phase-4/definition-of-done.md`](../spec/phase-4/definition-of-done.md) | Revise | The intro app runs on both surfaces; every kind is drawn or is a recorded fallback. "No SwiftUI import" stands. |
| [`module-and-file-layout.md`](../spec/module-and-file-layout.md) | Small revision | One file per kind under `TesseraWidgets`; the new product. |
| The two theses (terminal citizenship, ownership) | Stand | Tessera stays a producer; a Tern surface is one more capability it is told about, not something a view owns. |
| [`risk-register.md`](../spec/risk-register.md) | Add two rows | "The inventory changes under us" and "A kind's two drawings drift". Its row "Phase 4 view layer designs around missing substrate" is the rule the milestones below obey. |
| [`docs/design/tokens.md`](../design/tokens.md) | Small revision | Map Tern's tones onto the roles: `muted` is secondary; `pending` and `user` are new. |
| `docs/design/widgets/*`, `primitives/*` | Stand, re-homed | Each page becomes the cell contract of its kind. About 45 kinds need a page. |

**A new page is needed: "The kind layer".** It holds what no page holds now: the table of kinds (each with its group from part 3, its Tessera name, its milestone, and whether its cell drawing is a page, a stand-in, or not yet written); the description value and its rules; how the primitives are sent (`HStack` as `row`, `VStack` as `col`, `Spacer` as `spacer`, `Divider` as `rule`, padding dropped because Tern owns spacing, anything else as `rows`); the fallback rule; and the list of what cells cannot carry.

**Written before agents run unattended:** the new page with its kind table; the contract of part 7; the revised module contract; the tone mapping; a replacement for the plan's Slices 7 to 21 with the plan's own "Unattended execution" section rewritten; and, for each milestone, the cell wireframes of its kinds approved by you (see "the drawing sheet" in part 7).

**Decided as the work goes, by the lead, and recorded:** each kind's small drawing choices where a page exists; which archive code is ported; the golden matrix; the exact lowering of `frame` and `padding`; generation of the kind shells from a table.

## 7. The order, as milestones you can test

**The contract, written first, so slices fan out.** Seven things, small, by one senior agent with the lead; nothing else starts before it merges. It is the analogue of swift-tsp's `views-contract` branch, on which six groups were stacked (scout, swift-tsp's `docs/log.md`).

1. **The description value:** a role name, props, children and named slots, in `TesseraCore`, with no TSP type in it. Slice 13 of the paused plan, grown and moved to the front. The harness's projection carries it, so locators find `role=table` from the first day.
2. **One file per kind,** `Sources/TesseraWidgets/<Page>/<Kind>.swift`, holding the public view, its cell body and its description. One kind, one file, one owner; shared helpers in one folder that only the contract slice edits.
3. **The labelled fallback:** any description with no cell drawing draws as a dashed box with the kind's name and its title. A test holds the count per page; it may only fall.
4. **The catalogue of states:** named states per kind, one list, read by `tessera shot --kind K --state S`, by the goldens, by the elements app, and by the emitter's round-trip test. swift-tsp's `PreviewCatalogue.swift` is the model (64 states, 169 variants, scout); it cannot be imported, since it imports SwiftUI (checked), but its states can be copied as data.
5. **The kind table and the coverage test:** a kind of the reference that is in no state fails the gate, as `KindCoverageTests` does in swift-tsp.
6. **The golden matrix:** each state at 40, 80 and 120 columns, in the derived and the monochrome colour tier, with Unicode and with ASCII glyphs.
7. **The wire decoder (tooling only):** a wire node becomes the matching kind view, so a recording replays as cells.

**The drawing sheet.** For kinds with no `ready` page (about 45), agents cannot know what "right" looks like in cells; in swift-tsp Tern itself was the reference, and here nothing is. So each milestone begins with a sheet: every state of its kinds as a text wireframe at 80 and 40 columns, proposed by an agent from the reference page and omp's drawing where one exists. You mark it up in one sitting; the night's run builds what you approved. This is the one place your taste enters before the code, and it is cheap to change on paper.

**The milestones.** Each is a demo app in `Examples/` with scenarios, run with `mise run dev:launch NAME`; "viewer" means swift-tsp's viewer or Tern.

| # | The demo you run | Kinds it finishes | Behaviour and substrate it brings | What agents prove before you look |
| --- | --- | --- | --- | --- |
| 0 | **Every kind on screen.** The elements app, nine pages. Finished-looking in the viewer; labelled boxes in the terminal. | none drawn; all 74 described | the contract above; Slice 7's library fixes; the emitter | coverage test green; fallback count pinned at 74; every state round-trips through `TernCore`; swift-tsp renders every emitted state with its own fallback count at 0 |
| 1 | **A status page.** A read-only page in the guide's shape: head row, stats strip, cards, a key legend in the dock. Dark, light, `NO_COLOR`, 40 columns. | 19: `col`, `row`, `card`, `section`, `rule`, `spacer`, `empty`, `text`, `kv`, `stats`, `badge`, `kbd`, `icon`, `avatar`, `avatars`, `status`, `seg`, `progress`, `meter` | styles, tones and roles; wrapping and truncation; borders; Flow (Slices 8 and 9 of the paused plan) | goldens over the whole matrix; `tessera check` on every state; `tessera check workspace mobileScreen` passes (it fails today until `Text` wraps, by the nine-milestone outline) |
| 2 | **A dashboard you drive.** Tabs, a table with a detail card, a tree, one primary action; arrows, Tab, keys shown in the legend, clicks. | 11: `list`, `item`, `tabs`, `table`, `tree`, `button`, `buttons`, `nav`, `breadcrumb`, `pager`, `menubar` | key routing and focus; mouse hit testing; column sizing; the key legend from declared keys (Slices 10 and 11) | scenarios that reach every control by `role=` and `label=`; a focus list with none unreachable; selection in the app equals `selected` on the wire after every step |
| 3 | **A settings form.** Fields with validation, a picker that opens over the page, a toast on save. Typing, paste, emoji. | 13: `input`, `editor`, `field`, `switch`, `select`, `slider`, `otp`, `calendar`, `date`, `picker`, `menu`, `overlay`, `toast` | the text editing model (the archive's editor is the port candidate); a layer above the page; popovers | editing scenarios with grapheme cases; the same scenario driven by keys in cells and by the protocol's events on the wire gives the same model |
| 4 | **A live log.** Two panes, a long list that scrolls, counters and spinners that move, a chart; then its loading, empty and error states. | 10: `scroll`, `split`, `spinner`, `shimmer`, `skeleton`, `elapsed`, `rate`, `chart`, `effort`, `carousel` | interactive scrolling; the split's divider; the clock and tick requirement (Slices 12, 16, 17) | two runs of the motion scenario give the same bytes and no scenario sleeps; cost bounds on a scroll step; no ticks asked for when the surface is Tern |
| 5 | **A conversation.** A recorded omp session replayed as cells beside the same session in the viewer; then a small chat app of Tessera's own. | 21: `md`, `code`, `diff`, `ansi`, `rows`, `json`, `math`, `image`, `media`, `attachment`, `el`, `tool`, `agent`, `trace`, `checklist`, `message`, `suggestions`, `questions`, `stacktrace`, `block`, `prefs` | Markdown layout and highlighting; the stand-ins for what cannot be cells | every fixture recording replays with no fallback box and no rule broken; fallback count 0 |
| 6 | **The intro app, twice.** The plan's intro app in a plain terminal and in the viewer; live inspection; the guide. | none new | Slices 19 to 21 of the paused plan | the plan's Acceptance line by line; the gate on Linux and Windows |

**What each review shows you.** The demo's command and what to try; a browsable page of the cell pictures for every state the milestone touched, with last milestone's beside it (the nine-milestone outline's "gallery" and swift-tsp's `snapshots:browse` are the same idea); for a sample of states, the cell picture beside swift-tsp's picture of the same emitted tree; the fallback count before and after; the new public names as a list; what an agent could not prove; one diff. The first four are new; the rest is the review shape the nine-milestone outline already proposes, and it is right.

**What runs in parallel overnight.**

- **Inside a milestone:** kinds fan out by reference page, one agent per page, each owning its files. Milestone 1's 19 kinds are four groups (layout, text, data, chrome and motion).
- **Across milestones:** the substrate of the next milestone is built while the kinds of this one are. Focus and mouse (for 2), the editing model (for 3) and the clock and scrolling (for 4) do not depend on each other.
- **Two tracks after milestone 1:** the interactive track (2, then 3, then 4) and the documents half of milestone 5 (`md`, `code`, `diff`, `ansi`, `json`), which needs only styling and can run beside it.
- **Not parallel:** milestone 0, and any edit to the shared helpers folder.

**Where this differs from the nine-milestone outline** (`plan-036-milestones-proposal.md`, drafted the evening before by Tessera's agent and not filed in this repository). That outline groups Slices 6.5 to 21 in build order: layout, then a look, then all input, then the controls, then collections, then motion with eleven remaining views, then tools, then the intro app. It is a careful grouping of the old plan, and its review shape, its "settle first" lists, its gallery and its requirements ledger are worth keeping whole. My view differs in three ways. Its catalogue is the 23 widgets, mine the 74 kinds. Its milestones are layers, so the first real page you can judge as a page arrives at its sixth review; mine are pages from the second. And it has no fallback, so a view that is late blocks the demo that shows it; here the whole inventory is on screen from milestone 0 and nothing blocks anything. Its Milestones 1 and 2 ("Layout holds at 40 columns", "Tessera has a look") are nearly my substrate for milestones 0 and 1 and could start unchanged.

## 8. Lessons from swift-tsp

**Those that apply.** The first seven are the lead's list, verified against the files named (scout, except where I say checked).

| Lesson | Evidence in swift-tsp | What Tessera does because of it |
| --- | --- | --- |
| One catalogue of named states feeds everything | `Sources/TSPViews/PreviewCatalogue.swift`: previews, `mise run render` and the snapshot library draw the same states (checked) | The catalogue of states in the contract; `tessera shot --kind --state`; the goldens and the elements app read it |
| A labelled fallback for every kind not drawn | `FallbackView.swift`, `FallbackCountTests`; the remaining 38 kinds were then built unattended in six groups in a day (`docs/log.md`, line 101, checked) | Milestone 0. The count is the progress number you can trust |
| A test that fails when a kind is in no fixture | `KindCoverageTests` | The coverage test over the kind table |
| An elements program with sample data per page | `scripts/elements/`, one data module per reference page | Tessera's elements app has the same nine pages; its states are copied from those modules so the two projects show the same data |
| A picture of any state with no window | `mise run render -- --preview KIND --state NAME` | Already built: `tessera shot`. Add the kind and state arguments |
| A browsable snapshot page; contact sheets | `snapshots:browse`, `scripts/sheet.swift` | A static page of the cell goldens in colour, since a `.txt` golden shows no colour |
| Scenarios against a live program or a recording | `scenarios/`, `live:scenario --program` or `--recording` | Tessera's `.scn` files, plus the decoder so recordings replay as cells |
| Wrong tests pin wrong behaviour | A prop that does not exist (`actions.swipe`) was pinned by the views' own tests and found only at a milestone review | Check each kind's description against recordings of real programs, not only against Tessera's own tests: the round trip through swift-tsp in milestone 0 |
| A picture reads the machine it was made on | Snapshot noise from languages, the display's colour space and the scrollbar setting; a scroller bug the gate missed because of the owner's setting | The golden matrix: widths, colour tiers, `NO_COLOR`, ASCII glyphs. A cell picture depends on those and nothing else |
| Timing tests fail under load | Flaky gate tests; scenario replay failed half the runs | The plan already says it: no `wait` that sleeps, a clock the test supplies. Hold it for the motion kinds |
| Duplicate ids draw blanks | Duplicate preview ids | Unique state names enforced in the catalogue; the harness's `unique-collection-ids` rule on the demos |
| Counts in instructions go stale | Stale counts in `AGENTS.md` | Counts live in tests and in the review, not in prose |
| A milestone review names what could not be proved | The SDK plan's review shape (`build-a-swift-sdk-for-tern-programs.md`, line 100) | Kept, as the nine-milestone outline already has it |
| Agents must not take the machine | An agent took the Mac's focus; a `pkill -f` matched the owner's processes | Agents use the headless harness only, never the real terminal; stop processes by pid |

**Those that do not carry over to cells.**

- **Tern was the reference for "right".** swift-tsp's views had Tern's own look to match. A cell drawing of `stats` or `calendar` has no reference at all. This is why the drawing sheet exists, and it is the biggest difference in how the nights will go: swift-tsp could build 38 kinds unattended because the target was known.
- **SwiftUI previews.** There are none; the catalogue and `tessera shot` replace them.
- **Pixel snapshots that cost most of the gate.** swift-tsp's snapshot library takes about 4.5 of the gate's 5.5 minutes (scout). Cell goldens are text and exact, so the whole matrix can run in the gate and a difference is always real.
- **Recordings of real programs as the only oracle.** Tessera's apps are new; no one has recorded them. Recordings help on the TSP half and through the decoder, not for behaviour in cells.
- **Layout was SwiftUI's.** swift-tsp's views leaned on SwiftUI for layout, text and scrolling. Tessera supplies all three itself, which is why its milestones carry substrate and swift-tsp's did not.

## 9. The decisions that are yours

**1. Which approach?** Facts: parts 4 and 5. (A) One tree of kinds: exact and simple; no custom views. (B) Tessera's own views, lowered: cheapest, best insulated; does not deliver TSP UIs. (C) A kind library on Tessera's primitives: delivers both; the most work. (D) The SDK's builders: one vocabulary; waits on the SDK and dissolves Tessera's public layer. **My pick: C, after the spike.** (owner to weigh)

**2. Run the spike first, or start milestone 0?** Facts: the spike is one night and is thrown away; milestone 0's contract is perhaps two nights (inference) and is kept. (a) Spike first: a night later, and the contract is written knowing how description really works. (b) Start milestone 0: a night sooner; if the spike would have said A, the contract's file layout changes. **My pick: (a).** (owner to weigh)

**3. Does a button take focus?** Facts: Tern's guide says a button never takes focus and is reached by its key; Tessera's Button page gives it focus; [`slice-04-focus-and-key-routing.md`](../spec/phase-4/slice-04-focus-and-key-routing.md) already refuses implicit Tab. (a) Follow the guide: focus moves only among fields, lists and panes; every action has a visible key. Fewer stops, and the same model on both surfaces. (b) Keep focusable buttons: familiar from SwiftUI; in Tern the focus order then differs from the cells'. **My pick: (a).** This is taste you will feel in every demo. (owner to weigh)

**4. Where does the emitter live, and is the plan's non-goal reversed?** Facts: the plan lists "A `TesseraTern` backend" as a non-goal; your note proposes an opt-in product on the SDK's wire and reconciler; both packages declare macOS 26 and Swift tools 6.3 (checked); the SDK also declares iOS. (a) A product in Tessera's package: one gate, simplest for the nights; every user's package resolution then fetches the SDK. (b) Its own package: clean, a second gate to keep. (c) Inside swift-tern-sdk: Tessera stays free of it; the SDK then knows Tessera. **My pick: (a) until 1.0, with the split to (b) recorded as a known step.** (owner to weigh)

**5. What are the kinds called?** Facts: Tern's names are lower-case words (`kv`, `seg`, `stats`); sketch E gives the SDK SwiftUI's naming; Tessera's pages say `LabeledContent`, `Outline`, `TabView`, `Toggle`. Public API, hard to change later. (a) The SDK's chosen names, the same in both libraries. (b) Tessera's existing names where a page exists, Tern's for the rest. (c) Tern's names, capitalised, everywhere. For (a): one thing to learn, and generation from one table. Against: it waits on the SDK's choice between D and E. **My pick: (a); until the SDK chooses, the kinds stay non-public so the nights are not blocked.** (owner to weigh)

**6. Does Tern's design guide become Tessera's?** Facts: the guide's rules (a page not a pile of cards, colour only for meaning, one primary action, four states, keys visible) fit a terminal well; "open in sans" and two densities cannot be kept. (a) Adopt it for the kind library and the demos, less those two rules. (b) Keep Tessera's own catalogue as the taste, and use the guide only for names. **My pick: (a).** It is why the demos in part 7 are pages. (owner to weigh)

**7. What is in 1.0?** Facts: 74 kinds; 10 are work kinds made for agent harnesses; 5 cannot be cells. (a) All 74 drawn or a recorded stand-in. (b) Through milestone 4 plus `md` and `code`; the work kinds after 1.0. **My pick: (a) as the target, with milestone 5's work kinds the part to cut if time runs out.** (owner to weigh)

**8. What becomes of Stepper, MultiPicker and the layout pages with no kind?** Facts: Flow, Grid and ViewThatFits are layouts that kinds will use; Stepper and MultiPicker have ready pages and no kind. (a) Layouts stay; Stepper and MultiPicker leave 1.0. (b) Keep both as Tessera-only views, sent to Tern as cell text. **My pick: (a).** (owner to weigh)

**9. Images in 1.0: a stand-in, or terminal graphics?** Facts: the Image page is `specified`, not `ready`; the nine-milestone outline plans Kitty graphics. (a) A labelled stand-in now, graphics after 1.0. (b) Kitty graphics in milestone 5. **My pick: (a).** (owner to weigh)

**10. Handlers: bindings and closures, or the SDK's messages?** Facts: the spec's state model is `Binding` and plain closures; sketches D and E type every node by a message. Public API. (a) Keep the spec: the two libraries read alike but an app is not source-compatible between them. (b) Messages in Tessera too: one style; `View` gains a type parameter everywhere. **My pick: (a).** (owner to weigh)

**11. Does Tessera also draw other programs' TSP as a product?** Facts: the decoder in the contract makes it nearly free; it would let omp run natively drawn in any terminal. (a) Tooling only for now. (b) A named product. **My pick: (a); look again after milestone 5.** (owner to weigh)

**12. One new plan, or plan 036 revised in place?** Facts: Slices 1 to 6.5 are tooling and unaffected; 7 to 21 are replaced. (a) Close plan 036 at Slice 6.5 and open a new plan for the kind layer. (b) Rewrite 036's remaining slices. **My pick: (a); the old slices remain readable as what was not done.** (owner to weigh)

**Calls a lead can make and record.** The file layout under `TesseraWidgets`; the look of the fallback box; the golden matrix's exact sizes; the order of kinds inside a milestone; which archive code is ported after reading it against its page; tick intervals; ASCII glyph choices that follow `tokens.md`; how `frame` and `padding` are sent; the kind table's format and whether shells are generated; test names; how the gallery page is built.

## 10. What I did not check

- I built and ran nothing: no Tessera demo, no SDK build, no viewer. Every "it can" above about description, the emitter and the decoder is design reasoning.
- The live reference. The copy read is dated 2026-11-21; the index has 74 kinds and Stencil's wire has 77. Kinds or props added since are not here.
- How well omp's cell drawings look for the 43 kinds it sends. The scout read how omp decides, not most of the drawing code.
- Tessera's source, beyond one file (`Flex.swift`) and the package manifest. Sizes, the stub in dispatch and the absence of focus and colour are a scout's reading.
- The archive tags' code and the 44 design pages themselves; only their titles and statuses.
- Sketch E beyond its file list and the README's comparison; it was being written while I read.
- Whether `TernWire` and `TernCore` build on Tessera's Linux and Windows gates. The SDK's plan lists it as acceptance; I did not see a run.
- Whether a table of kinds and props exists in swift-tern-sdk to generate from.
- Whether Tern accepts and draws a `rows` node from a program that is not omp the way it does omp's.
- Cost. Every count of nights is an inference from swift-tsp's pace, where the target was known and layout was SwiftUI's.
- The nine-milestone outline's slice-level claims (requirement counts, the 16 rows "not yet expressible"); I read the outline, not the pages behind it.

## Conclusion

The owner chose C, "A kind library on Tessera's primitives", after the spike reported ([One page, two surfaces](spike-one-page-two-surfaces.md) verdict: C, as recommended, with qualifications). His picks on the twelve decisions of part 9 are listed in the Decisions of [Build the kind layer](../plans/kind-layer.md), which carries the work out; where this report and that plan differ, the plan holds. Slices 7 through 21 of [plan 036](../plans/phase-4-view-layer-and-developer-tooling.md) were replaced by it.
