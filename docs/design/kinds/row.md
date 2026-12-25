---
kind: view
status: implemented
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

Lays its children out side by side, sharing the width among them by the flex rules.

TSP reference: `elements/layout.md#row`.

## Layout

`Row` draws through `KindStack` (`Sources/TesseraWidgets/Layout/KindStack.swift`), a layout of its own that `Col` shares, and not through `HStack` or `Flex`. The reference's flex row sizes its children by `grow`, `shrink` and `basis`, spreads the free space on a line by `justify`, and flows onto more lines with `wrap`. `HStack` and `Flex` size their children by their own weights and segments, not by those props, and `Flex` has no justification, so a row built from them could not draw what the reference draws. `KindStack` sizes a line by the three props itself and adds the justification and the lines.

## States

The catalogue's states, drawn at 80 and at 40 columns, at their natural height, on the [spacing scale](../tokens.md#spacing-scale). A row has no colour of its own, so every wireframe is the same with colour off. Where a cell position depends on how a shrinking row divides its width, the wireframe is approximate and the goldens hold the exact cells. Icons draw the glyphs of the [icon catalog](../tokens.md#icon-catalog); the preview's icon is the lightbulb `☀`.

### flex-sizing

A row that grows, shrinks and pushes; one of bases; one of least sizes; one of greatest sizes; and a hidden line that takes no room before its sibling. The rows are `md` apart in a column, on the [spacing scale](../tokens.md#spacing-scale).

```wireframe 80x20 id=flex-sizing-80
grow 1, shrink 0                 shrink 1                  pushed to the far end

basis 0.5                                 basis content  basis 0.25

                                          min h 10lines



min w 40ch                                               min w 0.25






max w 20ch, long      clipped line one    max w 0.5
text                  clipped line two
                      clipped line thre…

the sibling after a hidden node
```

```text
Callouts (80x20, 0-based):
1. r0                Grow and push -- the 29 spare columns go half to `grow 1, shrink 0` (its frame ends at c30) and half to the empty growing row, which pushes the last text to the edge
2. r2                Bases -- `0.5` takes 40 columns, `content` its 13, `0.25` 20; 3 columns are left at the end
3. r4-r13            Least sizes -- `min h 10lines` makes the row 10 rows tall; the other two are centred down it, on r8 ((10 - 1) / 2 rounds down)
4. r15-r17           Greatest sizes -- `max w 20ch` wraps its text in 20 columns; the column of five lines is cut after three, and `…` takes the last cell of `clipped line three`, which fills the column
5. r19               Hidden line -- takes no row and no gap; its sibling follows one blank row after the row above
```

At 40 columns the row of least sizes runs past the edge: `min w 40ch` takes the whole width and its siblings are cut off, as the reference's CSS cuts them. Everything else shrinks by its basis, and words wider than their share break between letters.

```wireframe 40x22 id=flex-sizing-40
grow 1, shrink 0  shrin    pushed to the
                  k 1      far end

basis 0.5        basis content  basis
                                0.25





min w 40ch






max w 20ch,      clipped line    max w
long text        one             0.5
                 clipped lin…

the sibling after a hidden node
```

```text
Callouts (40x22, 0-based):
1. r0-r1             Grow and push -- `grow 1, shrink 0` keeps its 16 columns; `shrink 1` and the pushed text give up the rest; approximate
2. r3-r4             Bases -- `basis content` keeps its 13 columns; the fractions shrink; approximate
3. r6-r15            Least sizes -- only `min w 40ch` shows; its siblings lie past c39
4. r17-r19           Greatest sizes -- three children shrunk into 36 columns; the clipped column still shows three rows, and `…` takes the last cell of its third
```

A column in a row that a height cap cuts short marks the cut, where the reference fades its last two lines, which a stack cannot do. The mark is `…` (`~` in ASCII, as `text` marks a truncation), right after the text of the last row the column shows that has text, in that text's style; a blank gap row at the cut is passed over, so the mark never stands alone. When that text already fills the column's width, the mark takes the place of its last character, and a wide character there gives up both its cells to it. The mark reads the cells the column drew, so glyphs drawn behind the column count as its text, and a cut column inside another cut column draws its own mark as well as the outer one's. A column that fits, or one that is not in a row, has no mark.

### preview

A row pushed apart by a growing empty row, one spread out, one that wraps, and a long text beside an icon. The four rows stack with no gap.

```wireframe 80x7 id=preview-80
api                                                            pushed to the end
between                                spread                                out
wrapping item 1  wrapping item 2  wrapping item 3  wrapping item 4

wrapping item 5  wrapping item 6  wrapping item 7  wrapping item 8
☀  A long text beside a kind with no view yet wraps in the room the box leaves
   it.
```

```text
Callouts (80x7, 0-based):
1. r0                Pushed -- `api` bold, the empty growing row between, `pushed to the end` at the edge
2. r1                Spread -- `justify(.between)` shares 64 spare columns: `spread` at c39, `out` at c77
3. r2-r4             Wrapping -- four items a line, `sm` apart: 2 columns across, 1 row between lines
4. r5-r6 c0, c3      Icon and text -- the icon, then `sm` (`row(gap: .sm)`) before a text that wraps in the 77 columns left
```

```wireframe 40x12 id=preview-40
api                    pushed to the end
between            spread            out
wrapping item 1  wrapping item 2

wrapping item 3  wrapping item 4

wrapping item 5  wrapping item 6

wrapping item 7  wrapping item 8
☀  A long text beside a kind with no
   view yet wraps in the room the box
   leaves it.
```

```text
Callouts (40x12, 0-based):
1. r2-r8             Wrapping -- two items a line, four lines one row apart
2. r9-r11            Icon and text -- the text wraps in 37 columns; the icon stays on the first row (`alignment: .start`)
```
