---
type: research
observed: 2026-12-28
status: resolved
description: 'Whether one layout can serve `HStack`, `VStack`, `Row` and `Col`: which rule wins where they differ, the declarations it leads to, the tests and drawings it changes, and what it costs.'
---

# One layout for every stack

## Question

`HStack` and `VStack` share their length by `layoutPriority`, as SwiftUI's do. `Row` and `Col` share it by `grow`, `shrink` and `basis`, spread their children by `justify`, and wrap, as CSS flex does. Can one layout answer both, does `Flex` still have a job beside it, and what changes on screen and in cost?

## Findings

The prototype is one layout, `Sources/TesseraLayout/StackLayout.swift`, under all four views. `HStack` and `VStack` take the hidden options in `Sources/TesseraWidgets/Layout/StackOptions.swift`; `Row` and `Col` still draw through `KindStack`, which now uses the same layout. No caller moved.

### One layout answers both

With a switch at each place the two differ, set as each view behaves today, one layout passed all 5,734 tests of the layout, widget, harness and TSP targets. Then each switch was set one way for all four views. The counts are of tests that failed:

| Where they differ      | `HStack` and `VStack`              | Failed | `Row` and `Col`              | Failed |
| ---------------------- | ---------------------------------- | ------ | ---------------------------- | ------ |
| Spare length           | children that fill share it        | 5      | only children with `grow` do | 104    |
| Overflow               | shared by offers                   | 5      | shared in proportion to size | 20     |
| A child of no size     | keeps its gap                      | 11     | takes no gap                 | 0      |
| A child past its share | is drawn over its neighbor         | 19     | is cut at its edge           | 1      |
| A column's height      | any height it is offered is shared | 2      | only a height it is given is | 59     |
| Overflow in a column   | a child gives rows back            | 1      | a child keeps all its rows   | 38     |
| An aligned column      | is as wide as its widest child     | 1      | is as wide as it is offered  | 0      |

Each row takes the answer that fails least, with two exceptions. In a column, spacers and children that fill share the height it is offered, and `grow` and `justify` act only on a height it is given, which keeps the tests of both. An aligned column takes the stacks' answer, as SwiftUI's does. No rule needs both answers. The rules of the one layout:

1. **Spare length.** Children with `grow` share it by weight. When none has it, spacers and children that fill share it by `layoutPriority`, then flexibility.
2. **Overflow.** Children are offered the length there is by `layoutPriority`, then flexibility, and never less than their least length. `shrink(0)` and `basis(.content)` keep a child whole. Other values of `shrink` lay out alike; the repository uses only 0 and 1. The value is still described.
3. **Words.** Offered no width, a `Text` that may take several rows answers with its longest word, as CSS's `min-content` does. A row shrinks no text below that while the longest words of all its children fit. When they do not fit, words break, so that no child is lost.
4. **Hidden children.** A child of no size takes no gap. SwiftUI skips `EmptyView` too, but its `hidden()` keeps the room. Tessera's `hidden(_:)` removes the view, as `display: none` does.
5. **Fractions.** A `frame` bound that is a fraction is of the stack's length. The stack offers the child a length in which the fraction comes to its share, so `maxHeight: .fraction(0.5)` in a `VStack` is applied once. A least bound that is a fraction gives way to what its siblings need.
6. **Columns.** `grow` and `justify` act in a column only when it is given a height. A column short of rows takes them from the children that can give them, as a `VStack` does. A column aligned to the center or the end is as wide as its widest child, as a `VStack` is.

`Row { Text("13 active days · longest streak 13 days"); Text("Less") }` at 24 columns now draws:

```text
13 active days · Less
longest streak 13
days
```

### What a program sees at the border

Nothing switches. `justify`, `wrap`, `grow`, `shrink` and `basis` each add to the rules above. An `HStack` with a `Spacer` and a child with `grow` gives the spare length to the child with `grow`, and the spacer keeps its least length.

### Tests and drawings that change

No expectation has been recorded again; these fail on the prototype until the callers move. The 113 tests of `TesseraTernTests` pass with the bytes they expect today.

| Rule                       | Tests                                                                                                                                                                                                                                                                                                                                                                                                           | Catalogue drawings                                                                  |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| 1, spare length            | `a tree in a row takes the width of its widest row and leaves the rest`; `unsized, widens to hold its reason on one row`; `a nearer frame or hidden inside each item of a list wins as it does on one view`; three of `EmptyTests` (the unproposed state, the tone marks, the icon's role)                                                                                                                      | `image/small`: two images in a row spread, as `Image` takes the width it is offered |
| 2, overflow                | `shrinking children give up room by their size, rounding to the largest fractions`; `a justified row beside a shrinkable label shares the row's room with it`; the buttons' `the default state is the page's wireframe` at 40 columns                                                                                                                                                                           | `buttons/default`, `editor/default` and `row/flex-sizing` at 40 columns             |
| 3, words                   | `a child wider than the row is cut to it on its own line`; `a zero width draws nothing on one row per source line`; `a line limit above one wraps the rows before the last one` (its 0-column line)                                                                                                                                                                                                             | none beyond those of rule 2                                                         |
| 6, columns                 | `a column lines its children up across it by its alignment`                                                                                                                                                                                                                                                                                                                                                     | `col/preview` and `col/default`: a centered or end-aligned column hugs its content  |
| A child is cut at its edge | `a button the edge cuts is redrawn only where the mark shows whole`                                                                                                                                                                                                                                                                                                                                             | none                                                                                |
| Counts of measurements     | `a pass that asks one node more sizes than the bound measures each size once` (12,596, was 6,284); `a clean node beside a sibling that grows keeps a bounded number of measurements` (the row now asks at most 3 sizes, so the test needs another way to fill the store); `a shot only observes when no goldens are attached` and `a wrong row expectation reports expected actual and the screen` (65, was 77) | none                                                                                |

A `Col` short of rows also changes where no test looks: a text of five lines above `end`, in 4 rows, drew its first four lines and lost `end`; it now draws `a`, `b`, `c…` and `end`.

Also, `empty/default`, `image/default` and `split/default` fill the height a column offers, so these states have no natural height and need `rows:` in the catalogue. Four tests of the examples fail for these drawings and states: `a state matches its goldens in each cell of the matrix`, `a state keeps every invariant rule at each width`, `no English word is left once every word is replaced`, and `no demo keeps waking while its screen stays the same`.

### Cost

Release build, a first layout and three resizes, the least of four runs, before and after:

| Screen                                     | Measurements       | Time              |
| ------------------------------------------ | ------------------ | ----------------- |
| A list of 200 rows                         | 28,804 to 24,004   | 21.5 to 20.9 ms   |
| A page of mixed stacks                     | 2,269 to 2,071     | 4.42 to 4.30 ms   |
| All 390 catalogue states                   | 365,772 to 358,987 | 240.6 to 246.0 ms |
| The state that gains most, `split/default` | 5,317 to 3,785     | 4.5 to 3.8 ms     |
| The state that loses most, `col/default`   | 9,409 to 18,163    | 4.3 to 8.0 ms     |

Ordinary screens cost the same within 3 percent. Rows nested in rows that all overflow cost up to twice as many measurements, because each level is asked its least length as well as its own.

## Conclusion

Use one layout with one set of rules. The declarations, with `VStack` the same but for `HorizontalAlignment`, a `nil` alignment at the leading edge, and no `wrap`:

```swift
public struct HStack<Content: View>: View {
  /// `nil` centers the children, and leaves the alignment to a host that lays the row out.
  public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content)
  public init(
    alignment: VerticalAlignment? = nil, spacing: Int, @ViewBuilder content: () -> Content)
}

@_spi(Kinds)
extension HStack {
  @_disfavoredOverload
  public init(alignment: ItemAlignment, @ViewBuilder content: () -> Content)
  public init(
    alignment: ItemAlignment? = nil, spacing: Spacing, @ViewBuilder content: () -> Content)
  public func justify(_ justification: Justification) -> Self
  public func wrap(_ wrap: Bool = true) -> Self
}
```

The hidden names are those `Row` and `Col` have today. The prototype still spells `ItemAlignment` as `Alignment`, and still has today's `init(alignment: VerticalAlignment = .top, spacing: Int = 0, content:)`.

**Defaults.** The two public initializers change what `HStack {}` means. Today it aligns to the top and describes `start` and `none`; `Row {}` centers and describes neither. A `Row {}` therefore has no `HStack` spelling that sends the same bytes, and the 41 of them in the repository need one. With `nil` defaults, every use in the package and the examples still compiles, 42 more unit tests and 3 of the examples' tests change, and no test of `TesseraTernTests` does. SwiftUI centers too.

**`Flex`.** It has no job left as a public type. Only two demos, one snippet and its own tests use it, and `frame`, `grow`, `basis` and `wrap` say what its constraints do. Its resolver stays inside the package for `SplitView`. `FlexConstraint`, `FlexWrap`, `flex(_:)` and `FlexAlignment` would go with it.

**What the migration still needs.** The heights a column is given by a split, by a stretching row, or by its own frame, and the mark on a cut column, live in `KindStack` and must move into the stacks before `Row` and `Col` go. `Image` should answer with the width it draws, which keeps `image/small` as it is.

### Refused

- **Two layouts, chosen by the arguments.** Adding `justify` to a row would change how its labels shrink, and the table above shows that no rule needs it.
- **CSS's proportional shrink for all.** It breaks 20 tests of the stacks, ignores `layoutPriority`, and takes cells from every label where offers take them from one.
- **CSS's rule that only `grow` takes spare length.** It breaks 104 tests: a `Divider`, a bar, or a scroll view in an `HStack` would collapse.
- **Never breaking a word.** Four labels of four letters in 14 columns would push the last one off the edge.
- **`spacing: Int? = nil` in one initializer.** `spacing: .none` becomes ambiguous between `Optional.none` and `Spacing.none`.
- **Aligned columns that fill their width.** It keeps the `col` drawings, but a `VStack(alignment: .center)` would push its siblings away, which SwiftUI's does not. `frame(maxWidth: .infinity)` fills, though it is described.
