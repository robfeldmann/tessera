---
type: research
observed: 2026-12-29
status: resolved
description: 'Whether one layout can serve `HStack`, `VStack`, `Row` and `Col`: which rule wins where they differ, the declarations it leads to, the tests and drawings it changes, and what it costs.'
---

# One layout for every stack

## Question

`HStack` and `VStack` shared their length by `layoutPriority`, as SwiftUI's do. The package also had two hidden views, `Row` and `Col`, which shared it by `grow`, `shrink` and `basis`, spread their children by `justify`, and wrapped, as CSS flex does. Can one layout answer both, does `Flex` still have a job beside it, and what changes on screen and in cost?

## Findings

The four views are now two, `HStack` and `VStack`, and `Row` and `Col` are gone. This page is about the prototype before that, so "today" on it is the code of the date above, with all four. The prototype is one layout, `Sources/TesseraLayout/StackLayout.swift`, under all four. `HStack` and `VStack` take the hidden options in `Sources/TesseraWidgets/Layout/StackOptions.swift`, and `Row` and `Col` are those two stacks with the options set. No caller of `Row` or `Col` moved.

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

1. **Spare length.** Children with `grow` share it by weight. When none has it, spacers and children that fill share it by `layoutPriority`, then flexibility. `shrink(0)` keeps a child at its own length, neither less nor more. In a column, so does a child that cannot get shorter: a row with a `Divider` in it stays one row tall and does not take the spare rows.
2. **Overflow.** Children are offered the length there is by `layoutPriority`, then flexibility, never less than their least length and never more than their own. In a row, a child that fills, needs no width and holds no words, such as a bar or an indicator, is offered what the others of its priority leave, so a label does not break beside it. A scrolled text counts as such a child while it is shorter than the row; a longer one shares the row with its siblings. A spacer is left with its least length, and takes what the text beside it leaves by wrapping, so a button after it stays at the edge. A child with `grow` takes those cells before a spacer does. `shrink(0)` and `basis(.content)` keep a child whole. Other values of `shrink` lay out alike; the repository uses only 0 and 1. The value is still described.
3. **Words.** Offered no width, a `Text` that may take several rows answers with its longest word, as CSS's `min-content` does. A row shrinks no text below that while the longest words of all its children fit. When they do not fit, words break, down to one cell for each child, also for one that shows a single line and could shrink to nothing. A row with fewer cells than that keeps its first children: `Save Open Quit Help`, one cell apart, starts with `Sa O Q` in 6 columns. A child that cannot be cut, such as a button, stands before those: a text beside `Save` leaves a row of 7 columns, and the button is whole. A row in a row stands for its children that cannot be cut, so a text beside a row of two buttons leaves both whole. When not all that cannot be cut fit, the first that do stay whole and the edge cuts what follows.
4. **Hidden children.** A child of no size takes no gap. SwiftUI skips `EmptyView` too, but its `hidden()` keeps the room. Tessera's `hidden(_:)` removes the view, as `display: none` does.
5. **Fractions.** A `frame` bound that is a fraction is of the stack's length. The stack offers the child a length in which the fraction comes to its share, so `maxHeight: .fraction(0.5)` in a `VStack` is applied once. A least bound that is a fraction gives way to its siblings: a view as tall as its column fills what they leave. They keep their own lengths, and their least lengths when their `layoutPriority` is lower or their own least bound is a fraction.
6. **Columns.** `grow` and `justify` act in a column only when it is given a height, which the next section defines. A column short of rows takes them from the children that can give them, as a `VStack` does. Offered no width, a column answers with the widest word of its children, so it keeps its words beside a text that wraps. A column aligned to the center or the end is as wide as its widest child, as a `VStack` is.
7. **Edges.** An offer of 0 asks a view for its least length. Padding, a border and a box pass it on only when they were offered 0 themselves; otherwise their content is offered at least one cell. A border answers with at least three columns, also to an offer of 0, so a row keeps one cell for what is inside while it has the room. A box answers an offer of 0 the same way, and never measures past an offer above 0.

### When a column is given a height

Four things give a column a height: `.frame(height:)`, a least height (`.frame(minHeight:)`), a row that stretches it, and a split whose pane it is. The height reaches the column through padding, a border, a box, a `ZStack` and other frames. Being offered a height, as every child of a taller column is, does not count.

In a given height a column shares its rows as a row shares its columns: `grow` takes the spare rows before a `Spacer` does, and `justify` spreads the children. In five rows:

| Column                                         | Rows of its children |
| ---------------------------------------------- | -------------------- |
| `VStack { a.grow(); b }.frame(height: 5)`      | `a` 1, `b` 5         |
| `VStack { a.grow(); Spacer(); b }`, same frame | `a` 1, `b` 5         |
| `justify(.between)` on `a` and `b`, same frame | `a` 1, `b` 5         |

`minHeight: .lines(5)` gives the same rows. A column that neither grows nor is justified is as tall as its children, and stands where the frame aligns it.

### What a program sees at the border

Nothing switches. `justify`, `wrap`, `grow`, `shrink` and `basis` each add to the rules above. An `HStack` with a `Spacer` and a child with `grow` gives the spare length to the child with `grow`, and the spacer keeps its least length.

### What a reader sees in plain stacks

Programs that use only `HStack` and `VStack` draw differently too, mostly where room is short. Of 4,000 generated trees of public views, each at 8x4, 14x6, 24x8 and 40x12, 3,732 of the 16,000 drawings differ from today's. The trees are packed on purpose, so an ordinary screen changes far less often. Of those that differ, 1,238 show more whole words than today, 510 fewer and 1,984 as many. The causes:

- **A column is held to its height.** In 1,704 of them a stack was larger than the room it was offered. A column taller than its frame painted past it, over the padding and the views below; it is now cut there. `VStack(spacing: 2) { Text("Status"); Text("Other") }.frame(height: 3)` drew `Other` on row 4, outside the frame, and now shows only `Status`. 217 of the 510 drawings with fewer words are among these.
- **Words stay whole, and room is shared.** Most of the 2,028 others are rows whose words no longer break while there is room for all of them, or whose text is cut at its share instead of drawn over the next view; 768 show more whole words and 293 fewer. In some of the 293 the word is there but ends in the `…` that marks a cut column.
- **A hidden child leaves no gap.**

Three effects a program's author may notice:

- **A low priority keeps its longest word.** `HStack(spacing: 0) { Text("13 active days").layoutPriority(2); Text("Less") }` at 14 columns gave the first text the whole row and showed no `Less`. Now:

  ```text
  13 activeLess
  days
  ```

  A child that stays one row tall when it is cut, such as a badge or a text of one line, gives way instead: `Status` with a priority beside `Badge("new")` keeps all its letters in 8 columns. A badge with the higher priority keeps its label where the words of a sibling can break to make the room.

- **A bordered label keeps three columns,** also beside a text of higher priority. In a row exactly three rows tall, the label's one line is cut before an address beside it breaks.

- **A box too narrow for its content stays taller.** Offered four columns, a folded `Card` takes four rows, where it took two, because its content still counts one cell wide.

A row too narrow for all of its boxes can still leave one as a lone corner. 429 of the generated drawings have one, and 371 of today's.

**A column cut in a row shows it.** When the rows a `VStack` in an `HStack` has cannot hold the least heights of its children, `…` follows the last text it shows, as in a `Col`. A text or a scroll view that gives way marks itself, and the column adds nothing. A card or a border with no row left for its content counts as cut.

### What changes in `Row` and `Col`

`Row { Text("13 active days · longest streak 13 days"); Text("Less") }` at 24 columns, before and after:

```text
13 active days ·      Le
longest streak 13 daysss
```

```text
13 active days ·
longest streak 13Less
days
```

`Row` and `Col` now set the axis their children read, as `HStack` and `VStack` do:

- **`Divider`** runs across a `Row`: `Row { a; Divider(); b }` drew `a─b` and draws `a│b`.
- **`Spacer`** takes the spare length. In a `Row` 8 columns wide and in a `Col` offered 6 rows it took none; now `b` stands at the far edge of each.
- **`Image` and `Card`** fill a carousel's slide only when no stack is between them and the slide. A `Row` or a `Col` now counts as one. No test and no catalogue state has this.

A child that fills now does so in a row, where it kept its own width: `Row(spacing: .xs) { Text("a"); Meter(0.5) }` at 20 columns drew a bar of 8 cells and draws one of 18. `ProgressView` does the same, and in a justified row the bar takes the room that was spread between the children. `shrink(0)` keeps a bar at its own width. A segment of `StatusItem` keeps its width, as today.

A `Col` short of rows also changes: a text of five lines above `end`, in 4 rows, drew its first lines and lost `end`; it now draws `a`, `b1`, `b…` and `end`.

### Tests and drawings that change

No drawing has been recorded again; these 15 tests fail on the prototype until the callers move. The 118 tests of `TesseraTernTests` pass with the bytes they expect today.

| Rule                       | Tests                                                                                                                                                                                                                                                                                      | Catalogue drawings                                                                   |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------ |
| 1, spare length            | `a tree in a row takes the width of its widest row and leaves the rest`; `unsized, widens to hold its reason on one row`; `a nearer frame or hidden inside each item of a list wins as it does on one view`; three of `EmptyTests` (the unproposed state, the tone marks, the icon's role) | none: `image/small` keeps its drawing, as an `Image` takes only the columns it draws |
| 2, overflow                | `shrinking children give up room by their size, rounding to the largest fractions`; `a justified row beside a shrinkable label shares the row's room with it`; the buttons' `the default state is the page's wireframe` at 40 columns                                                      | `buttons/default`, `editor/default` and `row/flex-sizing` at 40 columns              |
| 3, words                   | `a child wider than the row is cut to it on its own line`; `a zero width draws nothing on one row per source line`; `a line limit above one wraps the rows before the last one` (its 0-column line)                                                                                        | none beyond those of rule 2                                                          |
| 6, columns                 | none                                                                                                                                                                                                                                                                                       | `col/preview` and `col/default`: a centered or end-aligned column hugs its content   |
| 7, edges                   | none: three tests of `Border` and `Box` now expect the sizes this rule gives, and the drawings they check are the same                                                                                                                                                                     | none                                                                                 |
| A child is cut at its edge | `a button the edge cuts is redrawn only where the mark shows whole`                                                                                                                                                                                                                        | none                                                                                 |
| Counts of measurements     | `a shot only observes when no goldens are attached` and `a wrong row expectation reports expected actual and the screen` (65, was 77)                                                                                                                                                      | none                                                                                 |

Also, `empty/default`, `image/default` and `split/default` fill the height a column offers, so these states have no natural height and need `rows:` in the catalogue. Four tests of the examples fail for these drawings and states: `a state matches its goldens in each cell of the matrix`, `a state keeps every invariant rule at each width`, `no English word is left once every word is replaced`, and `no demo keeps waking while its screen stays the same`.

### Cost

Release build, a first layout and three resizes, the least of four runs, before and after:

| Screen                                    | Measurements       | Time              |
| ----------------------------------------- | ------------------ | ----------------- |
| A list of 200 rows                        | 28,804 to 24,004   | 21.5 to 20.4 ms   |
| A page of mixed stacks                    | 2,269 to 1,887     | 4.42 to 3.85 ms   |
| All 390 catalogue states                  | 365,772 to 387,164 | 240.7 to 257.9 ms |
| `split/default`, which gains              | 5,317 to 3,869     | 4.5 to 3.9 ms     |
| `col/default`, a drawing of nested stacks | 9,409 to 16,899    | 4.2 to 7.5 ms     |

The list and the page cost less, the catalogue 6 percent more measurements and 7 percent more time. Of its states, 241 take as many measurements as today, 93 more and 56 fewer. Nine take over half as many again, `col/default` among them: rows nested in rows that overflow, where each level is asked its least length as well as its own. The cost does not double with each level.

The table leaves out two rules: a child of one line keeps a cell, and a cut card is marked. They add 4 percent to the measurements of the 16,000 generated drawings, which stay 3 percent below today's: 1,527,196, was 1,569,854. A list of 200 rows and a form of 20 fields take as many as before them. Rows and columns nested 8 deep, two in each, take 25,469 measurements at 40x10, was 79,691 today.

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

The hidden names are those `Row` and `Col` have today. The code still spells `ItemAlignment` as `Alignment`.

**Defaults.** A plain `HStack` centers its children, as SwiftUI's does (owner decision, 2026-12-29). It aligned them to the top. A stack describes an alignment or a spacing only when it is given one, so each call has one spelling:

| Call                          | Stack                            | Described     |
| ----------------------------- | -------------------------------- | ------------- |
| `Row { }`                     | `HStack { }`                     | nothing       |
| `Col { }`                     | `VStack { }`                     | nothing       |
| `Row(alignment: .center) { }` | `HStack(alignment: .center) { }` | the alignment |
| `HStack { }`, as it was       | `HStack(alignment: .top) { }`    | the alignment |

A host aligns the children of a stack that describes no alignment by its own default: Tern centers a row and stretches a column. A plain `VStack` used to send `align=start` and now sends none, as `Col {}` does; `VStack(alignment: .leading)` still sends it.

Views and tests that relied on the top say `alignment: .top`, so no drawing changes.

**`Flex`.** It has no job left as a public type. Only two demos, one snippet and its own tests use it, and `frame`, `grow`, `basis` and `wrap` say what its constraints do. Its resolver stays inside the package for `SplitView`. `FlexConstraint`, `FlexWrap` and `flex(_:)` would go with it. `FlexAlignment` would leave the public API but stay in the package, as the stacks' layout uses it.

**What the migration still needs.** A bar that should keep its own width in a row needs `shrink(0)`.

### Refused

- **Two layouts, chosen by the arguments.** Adding `justify` to a row would change how its labels shrink, and the table above shows that no rule needs it.
- **CSS's proportional shrink for all.** It breaks 20 tests of the stacks, ignores `layoutPriority`, and takes cells from every label where offers take them from one.
- **CSS's rule that only `grow` takes spare length.** It breaks 104 tests: a `Divider`, a bar, or a scroll view in an `HStack` would collapse.
- **Never breaking a word.** Four labels of four letters in 14 columns would push the last one off the edge.
- **Offering every child that fills its room last on overflow.** Rule 2 does so only for a child that holds no words. For all of them, a nested row with `grow` in it disappeared beside a long label, and the same row without `grow` did not.
- **`spacing: Int? = nil` in one initializer.** `spacing: .none` becomes ambiguous between `Optional.none` and `Spacing.none`.
- **Aligned columns that fill their width.** It keeps the `col` drawings, but a `VStack(alignment: .center)` would push its siblings away, which SwiftUI's does not. Two spacers around the column center it in the full width.
