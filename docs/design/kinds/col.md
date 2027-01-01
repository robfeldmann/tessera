---
kind: view
status: implemented
wire: col
swift: VStack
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

# VStack

A vertical stack.

TSP reference: `elements/layout.md#col`.

## Layout

`VStack` is one of the [linear stacks](../primitives/stacks.md) and is sent as a `col`. It starts its children at the leading edge unless told otherwise. It sizes its children by `grow`, `shrink` and `basis` along its height. It takes its content's height unless it is given one, by a frame's height, by its least height, by its `grow` inside a column given a height, or by a row that stretches it. A column short of rows takes them from the children that can give them: a text of several lines shows fewer and marks the cut, and a scroll shows fewer rows and scrolls, inside a box, a row or another column too. Two scrolls in one column share the rows, and a short one keeps all of its own while there is room. A root `VStack` has no parent to give it a height, so a root that fills the screen writes `.frame(minHeight: .fraction(1))`; `justify` spreads only the height it has. `wrap` is recorded and ignored, as the reference styles wrapping on rows only.

A column with an `alignment` is as wide as its widest child, not as the width it is offered, so its children line up with each other and the column stands where its parent puts it. To centre it in a wider parent, a screen or a card, stand it between two spacers in a row; to put it at the far end, justify the row:

```swift
HStack {
  Spacer()
  VStack(alignment: .center) { … }
  Spacer()
}

HStack { VStack(alignment: .trailing) { … } }.justify(.end)
```

## States

The catalogue's states, drawn at 80 and at 40 columns, at their natural height. Gaps follow the [spacing scale](../tokens.md#spacing-scale), in cells: down a column `xs` is 0 rows, so a column `xs` apart draws as `none` does, as a terminal row cannot split the reference's 4 px. Nothing here has colour of its own: a column is space, so every wireframe is the same with colour off. Where a cell position depends on how a shrinking column divides its width, the wireframe is approximate and the goldens hold the exact cells.

### default

Every gap, both alignments, justification, and wrapping, in a column `md` apart. At 80 columns everything fits.

```wireframe 80x36 id=default-80
none            xs              sm              md              lg
another line    another line
                                another line    another line
                                                                another line

start   main.rs   2 files
        lib.rs

center   main.rs   2 files
         lib.rs

      main.rs
end   lib.rs    2 files

baseline   main.rs   2 files
           lib.rs

stretch   main.rs   2 files
          lib.rs

justify between: left                                                      right

                                                        justify end: left  right

justify start  next

                                                  col align end, justify between
                                                                    another line

row gap nonesecondrow gap xs second

col align    col align    col align end    col align    col stretch, justify end
start        center                wide    baseline     wide
wide           wide                        wide

one  two  three  four  five  six
```

```text
Callouts (80x36, 0-based):
1. r0-r3 c0-c75      Gaps down a column -- five columns of two lines, `none` to `lg`; `xs` is 0 rows, so it draws as `none` does
2. r5-r18            Row alignment -- `start`, `center`, `baseline` and `stretch` put a one-line child on the first row of a two-line neighbour; only `end` differs
3. r20, r22, r24     Justification -- `between` pushes `right` to the edge, `end` packs both to it, the default packs them at the start
4. r26-r27 c50-c79   Column alignment `end` -- the column is as wide as its longer line, and a row with `justify(.end)` stands it at the right edge; `justify(.between)` spreads nothing, since the column has no height to spare
5. r29               Nested rows -- `row gap none` runs its two texts together
6. r31-r33           Column alignment across five columns `lg` apart -- 86 columns of text shrink into 64: the last keeps its line and the others wrap between words
7. r35               Wrapping -- six words on one line; the outer column's `wrap` does nothing
```

At 40 columns the first row of columns and the row of aligned columns shrink below their words, and the words break between letters (wrap rule 1). This is what the layout does with the reference's sample; it is not a drawing to change, but it is why a screen gives narrow columns `wrap` or fewer children.

```wireframe 40x42 id=default-40
none     xs       sm       md       lg
anoth    anoth
er       er       anoth    anoth
line     line     er       er       anot
                  line     line     her
                                    line

start   main.rs   2 files
        lib.rs

center   main.rs   2 files
         lib.rs

      main.rs
end   lib.rs    2 files

baseline   main.rs   2 files
           lib.rs

stretch   main.rs   2 files
          lib.rs

justify between: left              right

                justify end: left  right

justify start  next

          col align end, justify between
                            another line

row gap nonesecondrow gap xs second

col      col      col      col      col
align    align    align    align    stre
start    cente    end      basel    tch,
wide     r         wide    ine      just
         wide              wide     ify
                                    end
                                    wide

one  two  three  four  five  six
```

```text
Callouts (40x42, 0-based):
1. r0-r5             Gaps down a column -- each column gets 5 columns (the last 4), so `another line` breaks into `anoth`, `er`, `line`
2. r34-r39           Column alignment -- 24 columns shared by five labels; every word longer than its column breaks
3. r7-r32, r41       Everything else is as at 80 columns, with `right` at c35 and the end-aligned column ending at c39
```

### preview

Stretched children, a centred column `xs` apart between two spacers, and a hidden column that takes no room and no gap.

```wireframe 80x6 id=preview-80
Rows here take the column's full width,

10 points apart with gap md.

                                A centered column
                                 2 points apart
```

```text
Callouts (80x6, 0-based):
1. r0, r2            Stretched lines -- `gap md` is one blank row, whatever the text says about points
2. r4-r5 c32-c48     Centred column -- as wide as its longer line, which the shorter is centred on; the spacers centre it in the full width; `xs` is 0 rows
3. none              Hidden column -- draws nothing and adds no gap; the drawing has no row for it
```

```wireframe 40x6 id=preview-40
Rows here take the column's full width,

10 points apart with gap md.

            A centered column
             2 points apart
```

```text
Callouts (40x6, 0-based):
1. r0 c0-c38         The first line fits 40 columns whole
2. r4-r5 c12-c28     Centred column -- centred in 40 columns
```
