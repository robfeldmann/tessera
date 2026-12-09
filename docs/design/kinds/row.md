---
kind: view
status: sketch
wire: row
swift: Row
page: Layout
group: layout
milestone: 1
cells: drawn
described: true
props:
- align
- gap
- justify
- wrap
---

# Row

A horizontal flex row.

TSP reference: `elements/layout.md#row`.

## Layout

`Row` draws through `KindStack` (`Sources/TesseraWidgets/Layout/KindStack.swift`), a layout of its own that `Col` shares, and not through `HStack` or `Flex`.
The reference's flex row sizes its children by `grow`, `shrink` and `basis`, spreads the free space on a line by `justify`, and flows onto more lines with `wrap`.
`HStack` and `Flex` size their children by their own weights and segments, not by those props, and `Flex` has no justification, so a row built from them could not draw what the reference draws.
`KindStack` sizes a line by the three props itself and adds the justification and the lines.
The alternative was a justification option on `Flex` in `TesseraLayout`.
