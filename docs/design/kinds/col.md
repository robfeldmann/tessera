---
kind: view
status: sketch
wire: col
swift: Col
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- align
- gap
- hidden
- justify
- wrap
---

# Col

A vertical stack.

TSP reference: `elements/layout.md#col`.

## Layout

`Col` draws through `KindStack` (`Sources/TesseraWidgets/Layout/KindStack.swift`), the layout `Row` has, and not through `VStack` or `Flex`.
A reference column sizes its children by `grow`, `shrink` and `basis` as a row does, along its height, so it shares the row's layout.
It takes its content's height unless it is given one, by its least height, by its `grow` inside a column given a height, or by a row that stretches it; `justify` spreads only the height it has.
`wrap` is recorded and ignored, as the reference styles wrapping on rows only.
The alternative was a justification option on `Flex` in `TesseraLayout`.
