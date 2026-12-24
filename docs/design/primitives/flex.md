---
kind: primitive
status: ready
---

# Flex

Flex is a stateless main-axis layout that resolves explicit integer constraints for each ordered child, then places those children with deterministic spacing and cross-axis alignment. With `wrap: .wrap` it is also the wrapping row: a child that would pass the end of the main axis starts a new line, and each line is resolved by the same rules. It owns allocation only: it does not render separators, retain sizes, scroll, focus, or handle input. `HStack` never wraps ([stacks decisions](stacks.md#decisions-and-deferred-scope)); wrapped Flex is the wrapping row (key G6 of the [translation key](../translation-key.md); [fitting](../../spec/phase-4/slice-06-grid-table-and-fitting.md#flow-layout-and-viewthatfits)). Flex wraps children within one arrangement, and [ViewThatFits](view-that-fits.md) chooses between arrangements.

## Prior art

- Ratatui `~/Developer/ratatui/ratatui/main/ratatui-core/src/layout/constraint.rs` supplies the `Length`, `Min`, `Max`, `Percentage`, `Ratio`, and `Fill` vocabulary. Tessera keeps those integer constraint meanings but uses its own `Layout` measurement and clipping rules.
- Ratatui `~/Developer/ratatui/ratatui/main/ratatui-core/src/layout/flex.rs` demonstrates deterministic excess-space distribution. Tessera exposes one weighted policy rather than a second set of start/end/space-around modes.
- [Linear stacks](stacks.md) establish Tessera's ideal/minimum probes, source-order integer remainder, and sole `.layoutPriority(_:)` API. Flex reuses those rules rather than creating a parallel priority property.
- SwiftUI's flexible frame vocabulary motivates separating a child's measured minimum, ideal, and cap. Tessera retains explicit integer-cell constraints and tolerance-free results rather than proposing floating-point geometry.
- omp2 has no Flex component. Its counterparts are the shared track solver [`distribute`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/layout.rs#L142-L188) and Row's [`solve_row`](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L180-L237), and the [translation key](../translation-key.md#g-layout) maps their `grow` weight to `.flex(.fill(n))` (keys B2 and G5) and a `w=40%` width to `.flex(.percentage(40))`, resolved against a finite proposal only (key G8). Copy the track's base, floor, and cap, which become this doc's resolver item. Reject its floating-point weights, its one-cell-at-a-time growth that breaks ties toward the later track, its widest-track-first shrink, and its one-cell minimum per track: Tessera uses integer weights, priority tiers, earlier-child remainders, and zero-cell allocations.
- omp2 Row in `wrap` mode ([row.rs#L13-L17](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L13-L17)) "flows children into as many lines as the width allows". Copy its greedy break ([row.rs#L106-L143](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L106-L143)): a child that would pass the width starts a new line, and a line always keeps its first child. Copy the child's pack width, its natural width capped at the line ([row.rs#L91-L104](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L91-L104)), the wrapping minimum, which is the widest child's rather than the sum ([row.rs#L409-L446](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L409-L446)), and the height, the sum of each line's tallest child ([row.rs#L448-L469](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L448-L469)). Copy its per-line track solving, which is this doc's resolver run once per line. Reject the `justify` modes, the cross-axis stretch default (key G7), and the `sep` separator chrome, which never crosses a line ([row.rs#L616-L627](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/row.rs#L616-L627)); a separator in Tessera belongs inside a child.
- omp2 Tabs ([tabs.rs#L183-L199](https://github.com/can1357/oh-my-pi/blob/2f92f3b5aa2035d21c9f016f9ff6350795e5685a/crates/tui/src/components/tabs.rs#L183-L199)) wraps its chips with the same rule: when the next chip would pass the width and the row is not empty, a new row starts.
- CSS [flex-wrap](https://developer.mozilla.org/en-US/docs/Web/CSS/flex-wrap) is the web's wrapping row, and its `align-items` the cross-axis alignment. Flex keeps the wrap, grow by weight, and start, center, and end alignment, and leaves `justify-content` and `align-content` out.

## Anatomy

```wireframe 30x1
AAAA BBBBBBBBBBBBBBBBBBB CCCC
```

```text
Callouts (30x1, 0-based):
1. r0c0-3    first allocated child segment
2. r0c4      spacing cell
3. r0c5-23   weighted flexible child segment
4. r0c24     spacing cell
5. r0c25-28  capped child segment
6. r0c29     unused parent slack after all children reach a cap
```

The wireframe shows allocation regions, not glyphs emitted by Flex. Child views own every visible cell. Source order is placement and paint order.

The tags fixture wraps, at 16 columns:

```swift
Flex(.horizontal, spacing: 1, wrap: .wrap) {
  Text("swift"); Text("terminal"); Text("tui"); Text("layout")
}
```

```wireframe 16x2 id=tags
swift terminal
tui layout
```

```text
Callouts (16x2, 0-based):
1. r0 c0-c13  First line -- `swift`, one spacing cell, `terminal`: 14 cells. `tui` would
              make it 18, so `tui` starts the next line.
2. r0 c5      Spacing cell -- `spacing: 1`, only between adjacent children on one line.
3. r1 c0-c9   Second line -- `tui` and `layout`. A line starts at its leading edge with no
              spacing before its first child.
4. r0 c14-c15 Unused width -- the children carry no `.flex` value, so they keep their ideal
              widths; Flex reports its widest line, 14 cells.
```

Narrower, the children take more lines. At 10 columns `tui layout` fills a line exactly; at 8, the widest child, `terminal`, sets the width at which every child stays whole:

```wireframe 10x3 id=narrow
swift
terminal
tui layout
```

```wireframe 8x4 id=min
swift
terminal
tui
layout
```

Below that width a child wider than the line gets a line of its own, proposed the line width, and wraps by its own rules. Text breaks the word between grapheme clusters ([Text](text.md#wrapping)); nothing is clipped:

```wireframe 6x5 id=under-minimum
swift
termin
al
tui
layout
```

```text
Callouts (6x5, 0-based):
1. r1-r2 c0-c5 Over-wide child -- `terminal` (8 cells) alone on its line, proposed six
               cells; Text breaks it into `termin` and `al`.
2. r4 c0-c5   `layout` -- six cells, exactly the width.
```

## Public vocabulary

```swift
public enum FlexConstraint: Equatable, Sendable {
  case fill(Int)
  case length(Int)
  case max(Int)
  case min(Int)
  case percentage(Int)
  case ratio(Int, Int)
}

public enum FlexAlignment: Equatable, Sendable {
  case center
  case end
  case start
}

public enum FlexWrap: Equatable, Sendable {
  case noWrap
  case wrap(lineSpacing: Int)
  public static let wrap: FlexWrap // .wrap(lineSpacing: 0)
}

public struct Flex<Content: View>: View {
  public init(
    _ axis: Axis,
    spacing: Int = 0,
    alignment: FlexAlignment = .start,
    wrap: FlexWrap = .noWrap,
    @ViewBuilder content: () -> Content
  )
}

extension View {
  public func flex(_ constraint: FlexConstraint) -> some View
}
```

`spacing`, `lineSpacing`, and all cell extents must be nonnegative. Percentage must be in `0...100`. Ratio numerator must be nonnegative and its denominator positive; a ratio above one is legal and may overflow the parent. Fill weight must be nonnegative; `fill(0)` always receives zero main-axis cells and does not enter weighted distribution. Invalid values fail a precondition at construction. Overflowing intermediate integer arithmetic saturates at `Int.max`; it never wraps or creates a negative allocation.

| Input                                     | Valid range                     | Invalid behavior / overflow rule                                       |
| ----------------------------------------- | ------------------------------- | ---------------------------------------------------------------------- |
| `spacing`, `lineSpacing`                  | nonnegative whole cells         | negative construction fails a precondition                             |
| `length`, `min`, `max`                    | nonnegative whole cells         | negative construction fails a precondition                             |
| `percentage(p)`                           | `0...100`                       | out-of-range construction fails a precondition                         |
| `ratio(numerator, denominator)`           | numerator >= 0; denominator > 0 | invalid construction fails; ratios above one are legal over-constraint |
| `fill(weight)`                            | weight >= 0                     | negative construction fails; zero receives zero and is not weighted    |
| allocation multiplication, sum, placement | representable or overflowing    | full-width intermediate saturates at `Int.max`; never wraps negative   |

## Constraint resolution

For each child Flex measures the ideal with an unspecified main-axis proposal and the minimum with a zero main-axis proposal. The cross-axis proposal passes through unchanged. With a finite parent main-axis proposal, spacing is reserved before child allocation.

Every public constraint and SplitView's range adapter lowers to the same resolver item:

| Input                     | Floor                         | Initial allocation                    | Growth cap                | Growth weight | Compression phase |
| ------------------------- | ----------------------------- | ------------------------------------- | ------------------------- | ------------- | ----------------- |
| `length(n)`               | `n`                           | `n`                                   | `n`                       | 0             | fixed             |
| `percentage(p)`           | resolved percentage           | `floor(available * p / 100)`          | initial                   | 0             | fixed             |
| `ratio(n, d)`             | resolved ratio                | `floor(available * n / d)`            | initial                   | 0             | fixed             |
| `max(n)`                  | measured ideal clamped to `n` | measured ideal clamped to `n`         | initial                   | 0             | fixed             |
| `min(n)`                  | max(measured minimum, `n`)    | max(measured ideal, floor)            | nil                       | 1             | minimum           |
| `fill(weight)`            | 0                             | measured ideal, or 0 when weight is 0 | nil                       | `weight`      | fill              |
| no `.flex` value          | measured minimum              | max(measured ideal, measured minimum) | nil                       | 1             | minimum           |
| no `.flex` value, wrapped | initial                       | max(measured ideal, measured minimum) | initial                   | 0             | fixed             |
| SplitView range adapter   | controlled minimum            | controlled requested ideal            | controlled maximum or nil | 1             | minimum           |

`initial` is the allocation before parent remainder is applied. `floor` is the lower bound for the listed compression phase. `growth cap == nil` is unbounded. Fixed items have identical floor, initial, and cap. Priority is read from the child separately and never stored in the resolver item.

When the main-axis proposal is unspecified, Flex reports the sum of these initial allocations plus spacing. Percentage and ratio use the child ideal because no container extent exists; no weighted growth occurs. A finite proposal never forces Flex to report a smaller extent than the remaining fixed allocations and hard floors.

## Remainder and priority

`Subview.priority`, supplied only by `.layoutPriority(_:)`, participates in flexible allocation. Fixed `length`, percentage, ratio, and `max` allocations ignore priority, as does an unannotated child of a wrapped Flex.

| Condition                     | Resolution rule                                                                                                                                                                                                                                                                                                        |
| ----------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| positive remainder            | Visit priority tiers descending. Within the first tier that can grow, distribute by weight; quotient cells follow weights and leftover one-cell remainders go to earliest source children.                                                                                                                             |
| positive remainder after caps | Continue to the next lower priority tier only when every child in the higher tier has reached its upper bound; uncapped `min`, positive `fill`, default, and SplitView range items have no upper bound.                                                                                                                |
| negative remainder, `fill`    | Visit priority tiers ascending. A tier keeps what the remainder leaves it and shares those cells by weight, counted from zero; a child whose share would pass its current allocation keeps that allocation and the rest is shared again among the others; leftover one-cell remainders go to earliest source children. |
| negative remainder, minimum   | After fill compression, visit priority tiers ascending and reduce `min`, default, and SplitView range items toward their floors; later source children yield remainder cells first.                                                                                                                                    |
| unresolved negative remainder | Keep fixed allocations and hard floors, report their nonnegative total extent, and let the parent clip trailing children. No child receives a negative rectangle.                                                                                                                                                      |
| no children                   | Report `0x0`; spacing contributes no outer cells.                                                                                                                                                                                                                                                                      |
| one child                     | Resolve that child normally; spacing contributes zero.                                                                                                                                                                                                                                                                 |

The descending growth/ascending compression ordering means a higher-priority flexible child receives surplus first and resists compression longer. It is the same priority concept used by linear stacks, not a separate Flex priority API.

Sharing the kept cells by weight means fill weights keep their order when the children are larger than the space: a heavier fill never ends with fewer cells than a lighter one unless its own ideal caps it. One-row `fill` children in a horizontal Flex with no spacing:

| Children (ideal, weight)  | Width | Allocations | Rule                                                                                      |
| ------------------------- | ----- | ----------- | ----------------------------------------------------------------------------------------- |
| (30, 1), (30, 2)          | 40    | 14, 26      | 40 kept cells shared 1:2 is 13⅓ and 26⅔; the leftover cell goes to the first.             |
| (30, 2), (30, 1)          | 40    | 27, 13      | The same shares in the other order; the leftover cell goes to the heavier, first child.   |
| (30, 1), (30, 1)          | 41    | 21, 20      | Equal weights split 41 cells with the odd cell first.                                     |
| (20, 1), (20, 2), (20, 3) | 30    | 5, 10, 15   | 30 kept cells shared 1:2:3 exactly.                                                       |
| (5, 2), (30, 1)           | 20    | 5, 15       | The weight-2 share, 13, passes its ideal of 5, so it keeps 5 and the rest is the other's. |
| (60, 1), (60, 3)          | 80    | 20, 60      | 80 kept cells shared 1:3; the heavier fill keeps its full ideal.                          |

## Wrapping

`wrap: .wrap(lineSpacing:)` lets the children continue on more lines. This rule is normative. `sizeThatFits` and `placeSubviews` both run it with the proposal's main extent, so measurement and placement produce the same lines. For a proposal with main extent `W` and children in source order:

1. **Items.** Resolve every child to its resolver item ([Constraint resolution](#constraint-resolution)). An unannotated child is fixed at its ideal: on a wrapped line, children take surplus only when they ask for it with `fill` or `min`, as a word in running text does.
2. **Line extent.** A line of `n` children has `W` minus `(n - 1) * spacing` cells for them. A `percentage` or `ratio` child is resolved against the extent of the line it is on, so a line is measured and solved on one basis, and a line that fits behaves exactly as the same children without wrapping.
3. **Greedy lines.** The first child opens line 1. Each next child joins the current line when the initial allocations of the line's children, its own included, add up to at most the extent the line would have with it. Otherwise it opens a new line. A line always takes its first child, so a child wider than `W` sits alone on a line, and the next child starts another.
4. **Each line.** Resolve the line's children by [Remainder and priority](#remainder-and-priority) against the line's extent, each child's floor, allocation, and cap clamped to that extent. A line can grow `fill` and `min` children and compress them, never past what `W` holds.
5. **Line depth.** A line's cross extent is its deepest child, measured at its allocation.
6. **Result.** Flex reports its widest line, and the sum of the line depths plus `lineSpacing` between adjacent lines. With no growable child on a line it never reports `W` just to fill it.

An unspecified `W` does not wrap: all children share one line. A zero `W` gives each child with a nonzero allocation a line of its own, whatever the spacing; children with no extent share a line only when `spacing` is 0.

The cross proposal passes through to every child, as an `HStack` passes its height to its children; it never changes where lines break. Flex is layout, not content, so it has no row budget of its own: when its lines need more rows than a finite cross proposal, it reports them all and its parent clips the trailing lines, as it clips a stack's trailing children ([stack algorithm](../../spec/phase-4/slice-02-layout-protocol-and-stacks.md#the-stack-algorithm-normative)). A wrapped Flex whose every line must stay reachable goes in a [ScrollView](../kinds/scroll.md).

The lines are stable under their own extent for children whose constraint does not depend on the proposal. A parent that measures a wrapped Flex at one width and then re-proposes the width it reported gets the same lines: every line still fits, and every break was forced at the wider width too. `percentage` and `ratio` children are outside that guarantee: their extent follows the proposal, so a narrower re-proposal shrinks them and the rounding down of each can move a break.

Four `.percentage(25)` children, one spacing cell apart, at 80 columns: their line has 77 cells, a quarter of which is 19, so all four fit one line, `(0, 19) (20, 19) (40, 19) (60, 19)`, and the Flex reports 79x1, as without wrapping; re-proposed 79, the line keeps them. Two `.percentage(50)` children share a line at any width, as halves of the cells after their one spacing cell.

Five capped tags, 30, 20, 25, 10, and 40 cells, one spacing cell apart, each `.flex(.max(n))`:

| Width                | Lines                    | Result | Rule                                                                      |
| -------------------- | ------------------------ | ------ | ------------------------------------------------------------------------- |
| 80                   | 30 20 25 / 10 40         | 77x2   | 30 + 1 + 20 + 1 + 25 is 77, and the 10 would make 88, so it opens line 2. |
| 77                   | 30 20 25 / 10 40         | 77x2   | Re-proposed the width it reported, the lines stay.                        |
| 40                   | 30 / 20 / 25 10 / 40     | 40x4   | 25 + 1 + 10 is 36; the 40 fills the last line exactly.                    |
| 40, `lineSpacing: 1` | lines at rows 0, 2, 4, 6 | 40x7   | One blank row between lines and none after the last.                      |
| nil                  | one line                 | 129x1  | An unspecified width does not wrap.                                       |
| 0                    | five lines               | 0x5    | Each child alone in a zero slot.                                          |

Each line is solved on its own. Children `fill(1)` ideal 10, `length(12)`, `fill(2)` ideal 10, `max(6)` ideal 9, and `min(8)` ideal 3, one spacing cell apart:

| Width | Line frames (column, width)                | Rule                                                                                                                                                          |
| ----- | ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 80    | (0, 18) (19, 12) (32, 25) (58, 6) (65, 15) | Slots 10, 12, 10, 6, and 8 fit one line; its 30 spare cells go 1:2:1 to the fills and the `min` child, the odd cell to the first.                             |
| 40    | (0, 12) (13, 12) (26, 14) / (0, 6) (7, 33) | The `max(6)` child would make line 1 41 cells, so it opens line 2. Line 1 shares 6 spare cells 1:2 between the fills; on line 2 the `min` child takes all 25. |

A wide grapheme never straddles the end of a line. Every child measures itself in display cells, so a two-cell cluster (CJK, emoji presentation) counts two, as in [Text](text.md#sizing), and Flex breaks only between children: a child whose allocation would pass the line moves whole to the next line. A child wider than the line sits alone on it and is offered the line's width; Text wraps there between grapheme clusters, so a wide grapheme never splits. At eight columns each name below takes its own line at 4 cells, and the Flex reports 4x3; under three columns each name wraps to two rows of one grapheme, and the Flex reports 3x6.

```swift
Flex(.horizontal, spacing: 1, wrap: .wrap) { Text("東京"); Text("大阪"); Text("札幌") }
```

```wireframe 9x2 id=wide
東京 大阪
札幌
```

```text
Callouts (9x2, 0-based):
1. r0 c0-c3   `東京` -- two two-cell graphemes.
2. r0 c4      Spacing cell.
3. r0 c5-c8   `大阪` -- ends exactly at the ninth cell.
4. r1 c0-c3   `札幌` -- would need 14 cells on the first line.
```

## Placement and alignment

- Lines go from the bounds' cross-axis start, with `lineSpacing` cells between them. Without wrapping, the one line spans the bounds' cross extent; a wrapped line is as deep as its deepest child.
- Children in a line go from the bounds' main-axis start, one allocation each, with `spacing` cells between them. Each is placed with the proposal it was measured with and clipped to its segment.
- A child smaller than its line's cross extent is offset by `alignment`: `.start` 0, `.center` half the slack rounded down, `.end` all of it. Children keep their measured cross size (key G7). For a horizontal Flex `.start` is the top edge; for a vertical Flex it is the leading edge.
- Paint order is source order.

A horizontal Flex in a 10x3 proposal places a one-row child beside a three-row child, one spacing cell apart; a vertical Flex in an 8x5 proposal places a one-column child below an eight-column child:

| Alignment | Horizontal: one-row child | Vertical: one-column child | Rule                                   |
| --------- | ------------------------- | -------------------------- | -------------------------------------- |
| `.start`  | `(2,0) 1x1`               | `(0,2) 1x1`                | The cross-axis start.                  |
| `.center` | `(2,1) 1x1`               | `(3,2) 1x1`                | Half the slack, 2 and 7, rounded down. |
| `.end`    | `(2,2) 1x1`               | `(7,2) 1x1`                | All of the slack.                      |

Wrapped, each child aligns within its own line: `Flex(.horizontal, spacing: 1, alignment: .end, wrap: .wrap) { Text("a\nb"); Text("c") }` under an unspecified proposal places `c` at `(2,1)`, on the line's bottom row, and reports `3x2`.

## Sizing

The examples use horizontal Flex, one-cell spacing, and one-row children. The primary fixture is `[length(4), fill(1), max(4)]`, where the fill child's measured ideal is 6 and the capped child's measured ideal is 8. The capped-only over-maximum fixture is `[max(4), max(6)]`.

| Proposal  | Result | Rule                                                                                    |
| --------- | ------ | --------------------------------------------------------------------------------------- |
| nil x nil | 16x1   | Initial ideals `4 + 6 + 4` plus two spacing cells define the unconstrained ideal.       |
| 16x1      | 16x1   | The exact proposal matches initial allocations and spacing, so no remainder is present. |
| 8x1       | 10x1   | Fill compresses from 6 to 0; fixed children and spacing retain 10 cells and trail-clip. |
| 30x1      | 11x1   | Two capped children retain `4 + 6` plus one spacing cell and leave parent slack unused. |

Cross-axis size is the maximum measured cross-axis child extent, or with wrapping the sum of the line depths and line spacing. Child output larger than its allocated segment is clipped by that segment before later siblings render.

The wrapped tags fixture from [Anatomy](#anatomy), Text children of 5, 8, 3, and 6 cells:

| Proposal  | Result | Rule                                                                                                              |
| --------- | ------ | ----------------------------------------------------------------------------------------------------------------- |
| nil x nil | 25x1   | An unspecified width does not wrap: one line of ideal widths and three spacing cells.                             |
| 25x1      | 25x1   | Tight: every child fits one line exactly.                                                                         |
| 16 x nil  | 14x2   | `tui` would make the first line 18, so it starts line 2; Flex reports its widest line, 14.                        |
| 10 x nil  | 10x3   | `swift`, `terminal`, then `tui layout` at exactly 10.                                                             |
| 8 x nil   | 8x4    | The widest child, `terminal`, stays whole; every child takes its own line.                                        |
| 6 x nil   | 6x5    | Under the widest child every child takes its own line; `terminal`, offered 6 cells, wraps to `termin` and `al`.   |
| 0 x nil   | 0x4    | Each child takes its own line at width zero; the line is reported at the width proposed, so all four are clipped. |
| 80x24     | 25x1   | One line fits; no child asks for the spare width, and the height proposal adds no rows.                           |
| 16x1      | 14x2   | A finite height never changes where lines break: Flex reports both lines, and its parent clips the second.        |

## In stacks

To an enclosing `HStack`, `VStack`, or Flex, a wrapped Flex is one child. Its ideal (an unspecified width) is one line. Its minimum (a zero width) is the widest child's size at width zero, since each child takes its own line; with Text children that is 0, so the wrapped Flex is flexible. The parent allocates by its own rules, and the Flex wraps within its allocation. `.layoutPriority(_:)` on the Flex is read by that parent like any child's.

The radio-group pattern, a cursor gutter beside wrapped chips:

```swift
HStack(spacing: 1) {
  Text(">")
  Flex(.horizontal, spacing: 1, wrap: .wrap) {
    Text("sol"); Text("terra"); Text("kimi"); Text("fable")
  }
}
```

| Stack proposal and children | Child frames                         | Rule                                                                                                                                                                                                                     |
| --------------------------- | ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `14 x nil`                  | `>`: `(0,0) 1x1`; Flex: `(2,0) 10x2` | After one spacing cell, 13 cells remain: `>` is offered 7 and takes 1, and the Flex is offered 12. `kimi` would make the first line 14, so it wraps; the Flex reports 10x2 and is re-measured at 10 with the same lines. |
| `nil x nil`                 | `>`: `(0,0) 1x1`; Flex: `(2,0) 20x1` | An unspecified width is one line: 3 + 1 + 5 + 1 + 4 + 1 + 5 = 20.                                                                                                                                                        |

```wireframe 14x2 id=in-stack
> sol terra
  kimi fable
```

```text
Callouts (14x2, 0-based):
1. r0 c0      Gutter -- `>`; in Picker's radio group, the focus cursor.
2. r0-r1 c2-c11 Wrapped Flex -- allocated 10 cells; the second line starts at c2, under the
              first child.
3. r0-r1 c12-c13 Unused width -- the stack reports 12 cells.
```

## Identity and focus

Every child is a structural child of the Flex with its own identity ([identity model](../../spec/phase-4/identity-model.md)). A reflow changes frames only: no node is created or destroyed when children move between lines, so every child's `NodeState` survives a resize. The focus order is the depth-first source order ([focus model](../../spec/phase-4/slice-04-focus-and-key-routing.md#focus-model)), and Flex places children in source order, line by line, so focus order and reading order agree.

## Environment

Flex consumes no style or glyph token.

| Value                  | Source                               | Default | Effect                                                                  |
| ---------------------- | ------------------------------------ | ------- | ----------------------------------------------------------------------- |
| `Subview.priority`     | existing `.layoutPriority(_:)` value | 0       | selects descending growth and ascending compression tiers               |
| descendant `stackAxis` | Flex's public axis                   | —       | gives Divider and Spacer the same cross-axis semantics as linear stacks |

A wrapped horizontal Flex publishes `.horizontal`, because each line runs horizontally, so a `Divider` child is a one-column vertical rule.

## Consumers

- [Picker radio group](../widgets/picker.md#radio-group), and [MultiPicker's](../widgets/multi-picker.md): a cursor gutter beside wrapped chips, as in [In stacks](#in-stacks). Wrapped lines start under the first chip; a chip wider than the line is proposed the line width and tail-truncates by its own one-row rule; an unspecified width keeps every chip on one line.
- [TabView](../kinds/tabs.md): the bar wraps its chips onto more rows (key G6); no chip wraps internally.

## Requirements

- `flex resolves fixed relative capped minimum and fill constraints in normative order` (constraint resolution: every row)
- `flex defaults an unconstrained child to its measured minimum compression floor` (constraint resolution: no `.flex` value)
- `flex gives positive weighted remainder cells to earlier children first` (remainder and priority: positive remainder)
- `flex allocates higher priority growth before lower priority growth` (remainder and priority: positive remainder after caps)
- `flex compresses lower priority fill before minimum constrained children` (remainder and priority: negative remainder rows)
- `flex keeps fill weight order when children overflow` (remainder and priority: oversized weights table)
- `flex compresses an unannotated child toward its measured minimum before clipping` (constraint resolution: no `.flex` value; remainder and priority: negative minimum)
- `flex clips trailing fixed children when hard floors exceed the proposal` (remainder and priority: unresolved negative remainder; sizing: 8x1)
- `flex keeps every allocated frame nonnegative under a zero proposal` (remainder and priority: unresolved negative remainder)
- `flex reports the sum of initial allocations when its main axis is unspecified` (sizing: nil x nil)
- `flex leaves slack after every child reaches a cap` (sizing: 30x1)
- `flex handles empty and single child content without outer spacing` (remainder and priority: no children and one child)
- `flex places a child smaller than the cross extent by its alignment` (placement and alignment: alignment table)
- `flex rejects negative extents invalid percentages ratios and fill weights` (validation: extent, percentage, ratio, and fill rows)
- `flex rejects negative spacing and line spacing` (validation: spacing row)
- `flex saturates overflowing arithmetic without wrapping negative` (validation: allocation multiplication row)
- `flex publishes its axis to descendant Divider and Spacer views` (environment: descendant stackAxis row)
- `flex paints children in source order` (placement and alignment)
- `wrapped flex starts a new line when the next child would pass the width` (wrapping: steps 2 and 3; capped tags table: 80 and 40)
- `wrapped flex puts spacing only between children on the same line` (anatomy: tags)
- `wrapped flex puts line spacing only between lines` (capped tags table: `lineSpacing: 1`)
- `wrapped flex solves each line by the fill minimum and maximum rules` (wrapping: step 4; per-line table)
- `wrapped flex keeps unannotated children at their ideal widths` (wrapping: step 1; sizing: 16 x nil and 80x24)
- `wrapped flex reports its widest line` (wrapping: step 6; sizing: 16 x nil)
- `wrapped flex gives a child wider than the line a line of its own at its width` (wrapping: step 3; sizing: 6 x nil; anatomy: under-minimum)
- `wrapped flex keeps one line when unbounded and one child a line at zero` (capped tags table: nil and 0; sizing: nil x nil and 0 x nil)
- `wrapped flex aligns each child within its own line's cross extent` (placement and alignment: wrapped example)
- `wrapped flex never splits a child at a wide grapheme` (wrapping: wide graphemes)
- `wrapped flex ignores a finite height when it breaks lines` (sizing: 16x1)
- `wrapped flex keeps its lines when re-proposed its reported width` (capped tags table: 77; in stacks: `14 x nil`)
- `wrapped flex wraps within its allocation in a stack` (in stacks: `14 x nil`; anatomy: in-stack)

### Focus

- `flex child node state survives a reflow` (identity and focus; sizing: 16 x nil and 10 x nil)
- `flex focus order follows source order and agrees with reading order` (identity and focus)

### Pointer

- `flex takes no focus and handles no key or pointer input` (Overview)

### Scroll

- `flex never scrolls` (Overview; wrapping)

## Degradation

Flex emits no cells and has no capability-dependent state. Unicode width, glyph, color, and ASCII degradation remain each child's responsibility. Children measure themselves at the active rung of the [degradation ladder](../tokens.md#degradation-ladder), so a fallback glyph of a different width can move a line break; Picker keeps its chip widths equal at every rung for that reason. Allocation, line breaking, clipping, and source order are otherwise identical at every capability tier.

## Decisions

- Flex has one weighted surplus policy. HStack/VStack remain the concise intrinsic-layout API; callers choose Flex only when explicit constraints or wrapping are part of the contract.
- `.layoutPriority(_:)` is the only priority API. Flex does not add priority to `FlexConstraint` or child configuration.
- Percentage and ratio are relative only when the main-axis proposal is finite; child ideal is the deterministic unconstrained fallback (key G8).
- An unannotated child mirrors stack behavior: its measured ideal is the initial allocation, its measured minimum is the compression floor, and it participates with weight 1. On a wrapped line it keeps its ideal instead, so a row of words or chips does not spread to fill each line; a child that should take a line's spare cells says so with `fill` or `min`.
- Fill compression shares the cells a tier keeps by weight, so a heavier fill never ends below a lighter one.
- Wrapping is an option of Flex, not a second container. The wrapping row needs the same per-child constraints, and one layout keeps one set of rules for what a line holds and how its surplus is shared.
- `FlexAlignment` places children on the cross axis only, with `.start`, `.center`, and `.end`. Flex distributes the main axis by weight and has no `justify` modes, so wrapped lines start at the main-axis start.
- No line cap and no separators. Collections and stacks take no cap (key B8); a wrapped Flex that must stay reachable scrolls. omp2's `sep` chrome is not carried over; a separator belongs inside a child.
- [Grid](grid.md) and Table consume this constraint vocabulary and solver in plan 032 step 14.4; they do not own separate allocators (key G9).

This contract was reviewed against the [Phase 4 theses](../../spec/phase-4.md): views remain values, allocation and line breaking are deterministic integer geometry and a pure function of the proposal and the children's measured sizes, child state is not retained, and clipping remains explicit in the graph.

## Inspiration

- SplitView side panes capped at an ideal width while a middle pane absorbs surplus.
- Ratatui constraint tables for dashboards whose dimensions must remain inspectable.
- Tag lists, filter chips, and key hints in a status area, which want "as many per line as fit, in order, never cut off".
- CSS flex-grow/flex-shrink vocabulary as contrast; Tessera uses integer priorities and one deterministic remainder policy rather than floating-point factors.
