---
kind: primitive
status: ready
swift:
- HStack
- Spacer
- VStack
no_kit: draws nothing of its own; it only sets where views go
---

# Linear stacks

`HStack`, `VStack`, `Spacer`, and `layoutPriority` form one stateless linear-layout contract. HStack lays children left-to-right with vertical cross-axis alignment; VStack is the transposed top-to-bottom form with horizontal alignment. Spacer is a flexible empty child whose minimum main-axis length is `minLength`. `layoutPriority` is immutable view configuration read by stacks, not widget state.

The normative distribution algorithm remains [Slice 2 stack algorithm](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#the-stack-algorithm-normative). This document fixes fixture-grade outcomes and composition expectations rather than restating that algorithm.

## Prior art

- Ratatui `Layout`: `~/Developer/ratatui/ratatui/main/ratatui-core/src/layout/layout.rs` — copy explicit integer allocation and deterministic ordering. Reject solver-driven constraints and implicit fractional rounding.
- Apple SwiftUI [HStack](https://developer.apple.com/documentation/swiftui/hstack) and [Spacer](https://developer.apple.com/documentation/swiftui/spacer) — copy familiar composition vocabulary. Reject a platform-dependent default gap; Tessera defaults to 0.
- Tessera [Slice 2](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md) — owns public APIs, priority tiers, flexibility probes, rounding, and overflow policy.
- omp2 `Col` ([col.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/col.rs#L15-L21)), `Row` ([row.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L13-L23)), and `Spacer` ([hr.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/hr.rs#L300-L304)) are the counterparts. Their attributes take the [translation key](../translation-key.md#b-attributes)'s forms: `gap` is `spacing:`, `align` and `valign` are `alignment:`, `justify` is Spacers between children, and `sep` is explicit `Divider()` children (key B4); `grow` is `.grow(_:)`, or a `Spacer()` (keys B2 and G5), and `w=40%` is a [frame of a fraction](frame.md#a-bound-that-is-a-fraction) (key G8). Copy the gap-between-visible-children rule of omp2's [`stack_place`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/layout.rs#L33-L60). Reject Row's default cross-axis stretch (key G7), and a row cap on a stack (key B8); see [Decisions and deferred scope](#decisions-and-deferred-scope).

## Anatomy

An `HStack(spacing: 1) { Text("A"); Spacer(); Text("B") }` assigned width nine:

```wireframe 9x1
A       B
```

```text
Callouts (9x1, 0-based):
1. r0 c0 Leading child -- rigid child placed first at the main-axis origin.
2. r0 c1-c7 Gap and Spacer region -- one spacing cell follows the leading child; Spacer consumes the remaining five cells.
3. r0 c8 Trailing child -- rigid child placed after Spacer at the final main-axis cell.
```

`VStack` uses the same semantics after transposition: `spacing` is rows, Spacer consumes rows, and `.leading` / `.center` / `.trailing` align each child on the horizontal axis.

`VStack` rows stack with no gap at the default `spacing: 0`, and `.leading` keeps every child at the left edge:

```wireframe 13x3
Build started
pass core
warn 2 lints
```

```text
Callouts (13x3, 0-based):
1. r0 c0-c12 Leading child -- first row at the main-axis origin.
2. r1 c0-c8 Next child -- placed directly below; spacing 0 adds no row.
3. r2 c0-c11 Trailing child -- last row; `.leading` pins every child to column 0.
```

Two equal-priority Spacers split the leftover main-axis cells, and the earliest Spacer takes the odd cell:

```wireframe 40x1
left             middle            right
```

```text
Callouts (40x1, 0-based):
1. r0 c0-c3   Leading child -- `left`, rigid four cells.
2. r0 c4-c16  First Spacer -- 13 cells; receives the one-cell remainder.
3. r0 c17-c22 Middle child -- `middle`, rigid six cells.
4. r0 c23-c34 Second Spacer -- 12 cells.
5. r0 c35-c39 Trailing child -- `right`, rigid five cells.
```

## Variants

| Component                       | Default                             | Main axis                                                         | Cross-axis alignment                              |
| ------------------------------- | ----------------------------------- | ----------------------------------------------------------------- | ------------------------------------------------- |
| `HStack`                        | `alignment: .center`, `spacing: 0`  | left-to-right columns                                             | `.top`, `.center`, `.bottom`                      |
| `VStack`                        | `alignment: .leading`, `spacing: 0` | top-to-bottom rows                                                | `.leading`, `.center`, `.trailing`                |
| `Spacer()`                      | `minLength: 0`                      | flexible empty extent                                             | no rendered cross-axis content                    |
| `Spacer(minLength: n)`          | non-negative `n`                    | flexible extent, never below `n`                                  | no rendered cross-axis content                    |
| `Spacer(size)`                  | a named size                        | set length: columns in a row, rows in a column or outside a stack | no rendered cross-axis content                    |
| `.layoutPriority(p)`            | `p = 0` absent modifier             | groups descending by integer `p`                                  | consumed only by a parent linear stack            |
| Invalid `spacing` / `minLength` | none                                | rejected by `precondition` before layout                          | neither creates an overlap or negative allocation |

Spacing occurs only between adjacent children that take room: an empty stack has no spacing, a one-child stack has no leading or trailing spacing, and a child of no size, such as a hidden view or an `EmptyView`, takes no gap. `Spacer` is a child, so spacing on each side of it is still ordinary inter-child spacing. Negative spacing and negative `Spacer.minLength` are rejected by `precondition` before layout; neither can create an overlap or negative allocation. See [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions).

Children keep their measured cross-axis extent: a stack places each child at the size it reports and positions it with `alignment`; a public stack never stretches a child across the cross axis. A stack that was itself offered no cross extent, as a row in a scroll view is offered no height, settles its extent and then offers that to each shorter child, so a child that fills what it is offered, such as a frame with an infinite maximum, is as tall as the tallest one. The alignment acts in the extent the stack reports, the greatest of its children's, also where it is placed in more, as the root of a screen is: a lone text in a root `HStack` stands on the first row, and a root `VStack(alignment: .center)` starts at the leading edge. omp2's Row stretches its children to the tallest by default ([row.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L239-L274)); Tessera rejects that as a container default (key G7). A child that fills the cross axis does so itself, as [Divider](divider.md) and a [frame with an infinite maximum](frame.md#variants) do. Only the kinds have a stack that stretches, `stretchingChildren()`, which is `package`, for the `stretch` a host knows.

## Sizing

For `HStack(spacing: 1) { A; B }`, where `A` and `B` are rigid `1x1` leaves, the stack's ideal is their main-axis sum plus one inter-child spacing cell; it never adds outer padding. A narrow proposal does not force a child below its reported minimum: the stack is as wide as it is offered and cuts the trailing content at its edge.

When the children's natural lengths (each child's ideal, each `Spacer`'s minimum) plus the spacing fit the proposal, every child takes its natural length and only the surplus is shared, the higher priority first, among the children that take more than that: spacers and children that fill what they are offered. Within a priority they share it the way they share any room, by flexibility and then source order, so two `Spacer`s between labels still split the surplus evenly. Two or more children that each say they fill the stack's axis, as frames with an infinite maximum do, share what the others leave equally: in a row each starts from its longest word instead of its whole text, and in a column one that needs more rows than its share takes them first. A `Text` beside a `Spacer` or a filling bar therefore keeps its words whole whenever the row has room for them. Only when the natural lengths overflow does the stack squeeze its children by flexibility, as the fixtures below show. In a row, each child then keeps at least one cell. Where the row has no cell for each, spacers, bars and the later texts leave it first, so a button that fits stands whole, also one in a row of its own. No child is then offered more than its natural length, so a filling child leaves the others their share. In a row, a filling child that needs no width and holds no words, such as a bar, is offered only what the others of its priority leave. A `Spacer` is left with its `minLength` and whatever the text beside it leaves by wrapping. A row offers no `Text` less than its longest word while the longest words of all its children fit, as CSS stops a shrinking item at its `min-content` width; when they do not all fit, words break, down to a cell for each child, and a row with fewer cells than that keeps its first children.

A column is given a height by `.frame(height:)`, by a least height, by a row that stretches it, by its own `grow` in a column given one, or as the pane of a split, a screen of a `NavigationStack` or a slide of a `Carousel`; being offered one does not count, nor does a greatest height, so a column that grows in a column only offered a height keeps its own. In a given height, children with `grow` take the spare rows before a `Spacer`. A child of a column that cannot get shorter, such as a row with a `Divider` in it, keeps its natural height, unless a view in it fills the height, which the runtime reads from the views without measuring them. A `Spacer` or a scroll view that scrolls up and down also fills a height that is only offered. A row, a text or a `Card` that grows in a column takes the rows and stays as tall as its content, so a border around it does too, and a `Box` fills them only when its content does; `.frame(minHeight: .fraction(1))` inside the border makes the border fill them. A border hides a `grow` written inside it, and a padding passes it on.

| Proposal  | Result | Rule                                                                                   |
| --------- | ------ | -------------------------------------------------------------------------------------- |
| nil x nil | 3x1    | Ideal is two rigid `1x1` children plus one inter-child spacing cell.                   |
| 3x1       | 3x1    | Tight proposal fits both rigid children and the gap exactly.                           |
| 2x1       | 2x1    | Rigid children keep their minimum widths; overflow clips trailing placement.           |
| 80x24     | 3x1    | Extra main- or cross-axis proposal does not stretch a stack without flexible children. |

## Allocation fixtures

| Stack proposal and children                                                    | Child frames                                                                                          | Rule                                                                                                     |
| ------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| `HStack`, `9x1`: `A`, `Spacer()`, `B`, spacing 1                               | `A: (0,0) 1x1`; `Spacer: (2,0) 5x1`; `B: (8,0) 1x1`                                                   | The single flexible Spacer consumes the post-spacing remainder.                                          |
| `HStack`, `5x1`: `Spacer()`, `Spacer()`                                        | first: `(0,0) 3x1`; second: `(3,0) 2x1`                                                               | The earliest of equally flexible children (here two Spacers) receives the one-cell integer remainder.    |
| `HStack`, `11x1`: `A` (ideal 10, shrinks to 0), `B` (ideal 9, shrinks to 0)    | `A: (0,0) 5x1`; `B: (5,0) 6x1`                                                                        | The less flexible child is measured first, so it receives the one-cell integer remainder.                |
| `HStack`, `4x1`: `Spacer().layoutPriority(1)`, `Spacer()`                      | first: `(0,0) 4x1`; second: `(4,0) 0x1`                                                               | Descending priority tiers receive allocation before lower-priority flexible children.                    |
| `HStack`, `9x1`: `L`, `Spacer().layoutPriority(1)`, `M`, `Spacer()`, `R`       | `L: (0,0) 1x1`; first Spacer: `(1,0) 6x1`; `M: (7,0) 1x1`; second Spacer: `(8,0) 0x1`; `R: (8,0) 1x1` | A higher tier leaves every lower-tier child its minimum.                                                 |
| `HStack`, `10x1`: `A` (ideal 7, shrinks to 0), `B` (ideal 3, shrinks to 0)     | `A: (0,0) 7x1`; `B: (7,0) 3x1`                                                                        | Within a tier the least flexible child is measured first and leaves what it does not take to the others. |
| `HStack`, `8x1`: `A` (minimum 5, ideal 12), `B` (ideal 5, shrinks to 0)        | `A: (0,0) 5x1`; `B: (5,0) 3x1`                                                                        | A child's offer leaves the tier's children not yet measured their minimums.                              |
| `HStack`, `6x1`: `Spacer()`, `Spacer(minLength: 5)`                            | first: `(0,0) 1x1`; second: `(1,0) 5x1`                                                               | A child's offer leaves the tier's children not yet measured their minimums.                              |
| `HStack`, `10x1`: `A` (ideal 3, shrinks to 0), `B` (fills any offer, ideal 2)  | `A: (0,0) 3x1`; `B: (3,0) 7x1`                                                                        | What a child leaves unused is offered again to the children that took their whole offer.                 |
| `HStack`, `20x1`: `Text("Downloading")`, `B` (fills any offer), spacing 1      | `Text: (0,0) 11x1`; `B: (12,0) 8x1`                                                                   | When the natural lengths fit, each child keeps its own and the filling child takes the surplus.          |
| `HStack`, `8x1`: `Text("Status")`, `Spacer()`, `Text("ok")`                    | `Status: (0,0) 6x1`; `Spacer: (6,0) 0x1`; `ok: (6,0) 2x1`                                             | A row exactly as wide as its labels keeps them whole.                                                    |
| `HStack`, `14x2`: `Text` `Save`, `Open`, `Quit`, `Spacer()`, `Help`, spacing 1 | `Save: (0,0) 3x2`; `Open: (4,0) 3x2`; `Quit: (8,0) 2x2`; `Spacer: (11,0) 0x0`; `Help: (12,0) 2x2`     | Labels wider than the row together share it by flexibility and wrap; the spacer gets none.               |
| `HStack`, `12x1`: `Text("Downloading")`, `B` (fills any offer), spacing 1      | `Text: (0,0) 11x1`; `B: (12,0) 0x1`                                                                   | On overflow a filling child without words is offered what the text leaves, here nothing.                 |
| `VStack`, `3x5`: `Text("A")`, `Spacer()`, `Text("B")`, spacing 1               | `A: (0,0) 1x1`; `Spacer: (0,2) 1x1`; `B: (0,4) 1x1`                                                   | The algorithm transposes and preserves one spacing row between each adjacent child.                      |
| `HStack`, `2x1`: `A`, `B`, `C`                                                 | `A: (0,0) 1x1`; `B: (1,0) 1x1`; `C: (2,0) 1x1`                                                        | No allocation is negative or below minimum; only trailing overflow is clipped.                           |
| `HStack`, `3x1`: `Text("A")`, spacing 2                                        | `A: (0,0) 1x1`                                                                                        | A single child receives no leading or trailing spacing.                                                  |
| Empty `HStack`, `9x1`, spacing 2                                               | no child frames                                                                                       | An empty stack has no inter-child spacing, reports `0x0`, and paints nothing.                            |

Each listed origin is absolute after the parent origin is added. A custom Layout may read priority through `Subviews`; only a linear stack consumes it according to this contract.

## Environment

Linear stacks consume no environment token and have no mutable state model. Each stack establishes `stackAxis` as layout context for its subtree during its layout pass. The nearest enclosing linear stack wins; the value is not application-visible state. Divider is the first consumer.

| Container | Published `stackAxis` | Descendant rule                               |
| --------- | --------------------- | --------------------------------------------- |
| `HStack`  | `.horizontal`         | Divider renders a vertical cross-axis rule.   |
| `VStack`  | `.vertical`           | Divider renders a horizontal cross-axis rule. |

Child priority, measured ideal/minimum sizes, final frames, and clipping intersections are derived for each layout pass and never stored (key D10).

## Requirements

- `hstack reports rigid children plus inter-child spacing` (sizing: nil x nil).
- `hstack preserves rigid child minima under a narrow proposal` (sizing: 2x1).
- `stack rejects negative spacing and spacer minima before layout` (variants: Invalid `spacing` / `minLength`).
- `spacer consumes the remaining main-axis allocation` (allocation fixtures: `HStack`, `9x1`: `A`, `Spacer()`, `B`, spacing 1).
- `equally flexible children give the extra cell to the earliest of them` (allocation fixtures: `HStack`, `5x1`: `Spacer()`, `Spacer()`).
- `the less flexible child takes the extra cell` (allocation fixtures: `HStack`, `11x1`: `A` (ideal 10), `B` (ideal 9)).
- `higher layout priority allocates before lower priority` (allocation fixtures: `HStack`, `4x1`: `Spacer().layoutPriority(1)`, `Spacer()`).
- `a higher tier leaves the lower tiers their minimums` (allocation fixtures: `HStack`, `9x1`: `Text("L")`, `Spacer().layoutPriority(1)`, `Text("M")`, `Spacer()`, `Text("R")`).
- `the least flexible child of a tier is measured first` (allocation fixtures: `HStack`, `10x1`: `A` (ideal 7), `B` (ideal 3)).
- `a tier keeps the minimums of its unmeasured children` (allocation fixtures: `HStack`, `8x1`: `A` (minimum 5, ideal 12), `B` (ideal 5); `HStack`, `6x1`: `Spacer()`, `Spacer(minLength: 5)`).
- `a filling child takes what a bounded child leaves` (allocation fixtures: `HStack`, `10x1`: `A` (ideal 3), `B` (fills any offer)).
- `a label beside a bar that fills keeps its words when both fit` (allocation fixtures: `HStack`, `20x1`: `Text("Downloading")`, `B`).
- `shares a row equally however long its texts are` (frames with an infinite maximum).
- `shares a column equally unless a view needs more rows` (frames with an infinite maximum).
- `takes the spare rows of a column` (rows that hold a frame with an infinite maximum).
- `labels around a spacer keep their words when the row is exactly wide enough` (allocation fixtures: `HStack`, `8x1`: `Text("Status")`, `Spacer()`, `Text("ok")`).
- `labels too wide for the row share it and wrap` (allocation fixtures: `HStack`, `14x2`: `Save`, `Open`, `Quit`, `Spacer()`, `Help`).
- `vstack transposes spacer allocation and cross-axis placement` (allocation fixtures: `VStack`, `3x5`: `Text("A")`, `Spacer()`, `Text("B")`, spacing 1).
- `linear stack clips trailing overflow without negative allocation` (allocation fixtures: `HStack`, `2x1`: `Text("A")`, `Text("B")`, `Text("C")`).
- `single-child stack introduces no spacing` (allocation fixtures: `HStack`, `3x1`: `Text("A")`, spacing 2).
- `empty stack introduces no spacing and paints nothing` (allocation fixtures: Empty `HStack`, `9x1`, spacing 2).
- `linear stack publishes its axis to descendant layout context` (environment: `HStack` and `VStack` rows).

### Pointer

- `stacks take no press or focus behaviour and name no hit region` (Decisions and deferred scope)

### Scroll

- `stacks never scroll` (Decisions and deferred scope)

## Degradation

Stacks, Spacer, priority, and alignment have no glyph or style dependency. Every terminal capability mode preserves integer distribution, source order, and parent-frame clipping.

## Wrapping

`HStack` with `wrap(_:)` is omp2's `wrap` row (key G6). Its children keep their source order:

1. A child takes its ideal width, or the whole width when it is wider: such a child stands alone on its line. A child whose least width is wider keeps that, and the row cuts it at its edge.
2. The first child that does not fit what is left of a line, spacing included, starts the next one.
3. Children with `grow` and spacers share the room their own line has left.
4. A line is as tall as its tallest child, and `alignment` places the others within that line. A row that stretches offers each child its line's height.
5. Lines are half the row's spacing apart, rounded down, since a cell is about twice as tall as it is wide.

A width that nothing limits gives one line. A row offered fewer rows than its lines need is cut at its edge; one whose every line must be reachable goes in a [ScrollView](../kinds/scroll.md).

## Decisions and deferred scope

A plain `HStack` centers its children, as SwiftUI's does (owner decision, 2026-12-29); a row whose shorter children belong beside the first line of a taller one says `alignment: .top`. A `VStack` starts them at the leading edge, where SwiftUI's centers them. A stack that names no alignment describes none, so a host aligns the children by its own default.

`HStack` and `VStack` take `VerticalAlignment` and `HorizontalAlignment`, as SwiftUI's do, and a child that is to fill the stack's height or width asks for it itself (owner decision, 2026-12-30) with `.frame(maxHeight: .infinity)` or `.frame(maxWidth: .infinity)`. The frame also says where the child sits in what it takes.

Negative spacing and `minLength` use the pre-layout `precondition` diagnostics in [catalog layout decisions](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#catalog-layout-decisions). Baseline alignment is explicitly excluded from Phase 4 pending the scoped [deferred baseline alignment](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#deferred-baseline-alignment) proposal; it must not appear as an undocumented enum case.

Two equal Spacers share the remainder by source order: the earliest Spacer takes the extra cell (owner decision, 2026-10-10). omp2's `<spacer>` is a `grow=1` child ([markup.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/markup.rs#L515-L517)), and its track solver gives each surplus cell to the best-scoring grow track, breaking ties toward the later one ([layout.rs](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/layout.rs#L153-L164)), so the 40-column anatomy row gets gaps of 12 and 13 cells. Tessera keeps the earliest-Spacer rule, as the allocation fixtures above state, under the normative [Slice 2 stack algorithm](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#the-stack-algorithm-normative).

Priority and flexibility follow SwiftUI's `HStack`: a higher `layoutPriority` tier takes what is left less the minimums of every lower-priority child (owner decision, 2026-10-25), so a priority `Spacer` cannot push its neighbours past the edge, and within a tier the least flexible child is offered its share first, so a child that needs less than an equal share leaves the rest to the others instead of leaving it unused.

A row that goes on to more lines is an `HStack` with [`wrap(_:)`](#wrapping), not a container of its own, so a row that wraps and one that does not take the same alignment, spacing, and `grow`.

Stacks take no row cap and no press or focus behaviour. omp2's `max-rows` and its `... N more` footer become `.maxRows(_:)` only on views whose doc defines the footer; an overflowing stack goes in a ScrollView (key B8). A `col` with `focus` and `id` that emits `Pressed` is a `Button` with a custom label, and a container that wants keys is `.focusable(_:)` and handles them with `.onKey` (keys B10 and C12). A stack names no hit regions of its own (key F1).

Reviewed against the [Phase 4 theses](../../spec/phase-4.md): stacks are value descriptions lowered to layout nodes, allocation is deterministic integer math that `dump()` shows, they hold no state, and they touch no terminal capability.

## Inspiration

A terminal stack is readable integer allocation, not a constraint solver. Remainder order is part of the visual contract because one cell is observable in snapshots.
