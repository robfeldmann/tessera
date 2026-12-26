---
kind: view
status: wireframed
wire: md
swift: Md
page: Text
group: documents
milestone: 5
cells: fallback
described: true
props:
- marks
- stream
- text
---

# Md

A Markdown source drawn as text to read: headings, paragraphs, lists, quotes, callouts, tables and code. It is for reading only. The program owns the source and `Md` keeps nothing but its layout, so it takes no focus, no keys and no pointer, and sends no events.

Markdown was adopted for 1.0 as omp draws it (owner decision, 2026-10), without mathematics ([discussion #31](https://github.com/robfeldmann/tessera/discussions/31)). `Md` is also what [Doc](doc.md) draws its body with and what a [message](message.md) draws its text with.

TSP reference: `elements/text.md#md`.

## API direction

```swift
Md(report)
  .marks([.text("My program works for every harbour in the file.").underline()])
```

| Prop    | Value    | Meaning                                                             |
| ------- | -------- | ------------------------------------------------------------------- |
| `text`  | `String` | The Markdown source. A changed source is laid out again whole.      |
| `marks` | `[Span]` | Styled spans, each drawn wherever its own words stand in the prose. |

A mark looks for its words in paragraphs, headings, items and quotes, never in code. Where two marks could start, the one further to the left is drawn, and of two that start together the longer.

## Anatomy

- **Prose.** Paragraphs, headings, items and quotes wrap at words, at 72 cells or the width given, whichever is less: the [readable width](../primitives/readable-width.md) (owner decision, 2026-10-18). A line break in the source is a line break on screen.
- **Blocks.** One blank row between two blocks, none between the items of a list. Every block starts at the leading edge.
- **Heading.** Its `#` marks in `secondary`, then its text in `accent` bold. A wrapped heading goes on under its text. How a heading shows its level is [open](#open-questions).
- **Runs.** Strong is bold, emphasis italic, struck text struck through, and inline code `warning` on `surface`.
- **Link.** Its text in `accent` underlined, then its address in parentheses in `secondary`, unless the text is the address. The terminal opens it: `Md` writes an OSC 8 link and handles no click (owner decision, 2026-10-18; [discussion #40](https://github.com/robfeldmann/tessera/discussions/40) holds links the keyboard can reach).
- **List.** Numbers and dashes in `info`. A wrapped item goes on under its text (owner decision, 2026-10-18), and a nested list starts there too.
- **Task.** `[✓]` in `accent` with its text struck through in `secondary`, or `[ ]` in `secondary` with its text as written, as a checkbox draws them (owner decision, 2026-12-25). The text starts at column 4 of the item. Nothing here ticks a box: the source does.
- **Quote.** A `border` [rail](../primitives/leading-rail.md) for each level, on every row it wraps to (owner decision, 2026-10-18), with the text in `secondary` italic.
- **Callout.** A quote that opens with `[!NOTE]`, `[!TIP]` or `[!IMPORTANT]` is a [callout](../widgets/callout.md) in `info`; `[!WARNING]` and `[!CAUTION]` are in `warning`.
- **Table.** Boxed, in the column order and alignment of the source, at its natural width. The readable width does not hold it (owner decision, 2026-10-18). Cells follow [Table](table.md)'s single-line default (owner decision of 2026-10-18, under that title). A table too wide for its space follows Table's narrow rule with it: the rightmost column hides whole until the rest fit or one is left, since Markdown gives no column a priority, and the one left is cut with `…`. Whether columns should shrink before one hides is [open](#open-questions). A cell that says only `high`, `medium` or `low` is a [badge](badge.md) in `error`, `warning` or `secondary`.
- **Code.** The two fence rows in `border`, and between them the lines two cells in, drawn as [Code](code.md) draws them. The readable width does not hold code either (owner decision, 2026-10-18).
- **Image.** An [Image](image.md) on rows of its own. One that cannot be drawn leaves `[img]` and its description, in `secondary`.
- **Left out.** A formula and a diagram stay as their source, a formula as inline code and a diagram as a fenced block. The reference's copy and run buttons on a fence, and its swatch beside a colour code, are not drawn. `stream` draws nothing either: 1.0 has no streaming output (owner decision, 2026-10-10). [Text that grows](#growing) is drawn as it stands.

## States

### report

Noor's report. The program marks one sentence, the one the teacher has a question about, with an underline. At 80 columns the prose stops at 72.

```wireframe 80x14 id=report-80
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file. The tide
sets how high the water is.

## What was hard

Making the light fade. I draw it in five steps, and each step is a bit
darker. The code is in draw.py.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night: sky, lamp,
then water. My program works for every harbour in the file. The tide
sets how high the water is.

## What was hard

Making the light fade. I draw it in five steps, and each step is a bit
darker. The code is in draw.py.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCEEEEEEEEEECCCCCCCCCCCCCCCCCCCFFFFF
FFFFFFCCCCCCCCCCCCCCCCCGGGGGGGC
── legend ──
A  fg=secondary -- heading marks
B  fg=accent bold -- heading text
C  fg=primary
D  fg=primary underline -- the marked sentence
E  fg=primary bold
F  fg=primary italic
G  fg=warning bg=surface -- inline code
```

```text
Callouts (80x14, 0-based):
1. r0 c0-c1, r4, r10  Heading marks -- `secondary`; one `#` for each level
2. r0 c2-c15          Heading -- `accent` bold
3. r7 c12-c58         Mark -- the sentence the program named, underlined
4. r12 c36-c45        Strong -- bold
5. r12                Emphasis -- italic
6. r13 c23-c29        Inline code -- `warning` on `surface`
7. r1, r3, r5, r9     One blank row between blocks
```

```wireframe 40x18 id=report-40
# Harbour Lights

Gull Quay at high tide, drawn by my
program.

## What it does

It reads the list of harbours and paints
each one at night: sky, lamp, then
water. My program works for every
harbour in the file. The tide sets how
high the water is.

## What was hard

Making the light fade. I draw it in five
steps, and each step is a bit darker.
The code is in draw.py.
```

```text
Callouts (40x18, 0-based):
1. r0-r17  Narrow -- the same blocks wrapped at 40; no word is cut
2. r8-r9   Mark -- goes on over the wrap
```

### blocks

What else a source can hold, in one page: the exercise as the teacher wrote it. The nested item starts under its parent's text, and the table keeps its own width.

```wireframe 80x19 id=blocks-80
1. Read the harbours from the file.
2. Paint the sky, the lamp and the water.
   - The water follows the tide.

[✓] Five pictures
[ ] A harbour with no lamp is drawn too, with a dark sky.

│ One harbour has no lamp. Your program should still draw it.

ℹ Tip
│ Run it on one harbour first.

┌──────────────┬───────┬──────┐
│ Harbour      │  Lamp │ Tide │
├──────────────┼───────┼──────┤
│ Gull Quay    │ green │  3.1 │
├──────────────┼───────┼──────┤
│ Skerry Point │  none │  1.7 │
└──────────────┴───────┴──────┘
```

```text
── chars ──
1. Read the harbours from the file.
2. Paint the sky, the lamp and the water.
   - The water follows the tide.

[✓] Five pictures
[ ] A harbour with no lamp is drawn too, with a dark sky.

│ One harbour has no lamp. Your program should still draw it.

ℹ Tip
│ Run it on one harbour first.

┌──────────────┬───────┬──────┐
│ Harbour      │  Lamp │ Tide │
├──────────────┼───────┼──────┤
│ Gull Quay    │ green │  3.1 │
├──────────────┼───────┼──────┤
│ Skerry Point │  none │  1.7 │
└──────────────┴───────┴──────┘
── style ──
AA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
AA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
...A.BBBBBBBBBBBBBBBBBBBBBBBBBBB

CCC.DDDDDDDDDDDDD
EEE.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB

FBGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGG

ABHHH
ABBBBBBBBBBBBBBBBBBBBBBBBBBBBB

FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FBIIIIIIIIIIIIBFBIIIIIBFBIIIIBF
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FBBBBBBBBBBBBBBFBBBBBBBFBBBBBBF
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
FBBBBBBBBBBBBBBFBBBBBBBFBBBBBBF
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
── legend ──
.  default
A  fg=info -- list markers and the callout
B  fg=primary
C  fg=accent
D  fg=secondary strikethrough
E  fg=secondary
F  fg=border -- quote rail and table lines
G  fg=secondary italic
H  fg=info bold
I  fg=primary bold
```

```text
Callouts (80x19, 0-based):
1. r0-r2           List -- numbers and dash in `info`; the nested dash stands under the text above it
2. r4 c0           Done task -- `[✓]` in `accent`, its text struck through in `secondary`
3. r5 c0           Task to do -- `[ ]` in `secondary`; the text starts at column 4
4. r7              Quote -- rail in `border`, text in `secondary` italic
5. r9-r10          Callout -- mark, title and rail in `info`; the body in `primary`
6. r12-r18 c0-c30  Table -- lines in `border`, header bold; `Lamp` is centred and `Tide` ends at the right, as the source asks
```

```wireframe 40x22 id=blocks-40
1. Read the harbours from the file.
2. Paint the sky, the lamp and the
   water.
   - The water follows the tide.

[✓] Five pictures
[ ] A harbour with no lamp is drawn too,
    with a dark sky.

│ One harbour has no lamp. Your program
│ should still draw it.

ℹ Tip
│ Run it on one harbour first.

┌──────────────┬───────┬──────┐
│ Harbour      │  Lamp │ Tide │
├──────────────┼───────┼──────┤
│ Gull Quay    │ green │  3.1 │
├──────────────┼───────┼──────┤
│ Skerry Point │  none │  1.7 │
└──────────────┴───────┴──────┘
```

```text
Callouts (40x22, 0-based):
1. r6-r7   Wrapped task -- goes on under its text
2. r9-r10  Wrapped quote -- the rail is on every row
```

```wireframe 40x22 id=blocks-ascii-40
1. Read the harbours from the file.
2. Paint the sky, the lamp and the
   water.
   - The water follows the tide.

[x] Five pictures
[ ] A harbour with no lamp is drawn too,
    with a dark sky.

| One harbour has no lamp. Your program
| should still draw it.

(i) Tip
| Run it on one harbour first.

+--------------+-------+------+
| Harbour      |  Lamp | Tide |
+--------------+-------+------+
| Gull Quay    | green |  3.1 |
+--------------+-------+------+
| Skerry Point |  none |  1.7 |
+--------------+-------+------+
```

```text
Callouts (40x22, 0-based):
1. r5-r7       ASCII tasks -- `[x]` and `[ ]`; the text starts at column 4
2. r12         ASCII callout mark -- `(i)`
3. every rail  ASCII rail -- `|`
4. r15-r21     ASCII table -- `+`, `-` and `|`
```

Without colour every block keeps its shape. Headings, table headers and the callout's title are bold, quotes are dim and italic beside a rail that keeps its `│`, and a done task is dim and struck through.

```wireframe 40x22 id=blocks-mono-40
1. Read the harbours from the file.
2. Paint the sky, the lamp and the
   water.
   - The water follows the tide.

[✓] Five pictures
[ ] A harbour with no lamp is drawn too,
    with a dark sky.

│ One harbour has no lamp. Your program
│ should still draw it.

ℹ Tip
│ Run it on one harbour first.

┌──────────────┬───────┬──────┐
│ Harbour      │  Lamp │ Tide │
├──────────────┼───────┼──────┤
│ Gull Quay    │ green │  3.1 │
├──────────────┼───────┼──────┤
│ Skerry Point │  none │  1.7 │
└──────────────┴───────┴──────┘
```

```text
── chars ──
1. Read the harbours from the file.
2. Paint the sky, the lamp and the
   water.
   - The water follows the tide.

[✓] Five pictures
[ ] A harbour with no lamp is drawn too,
    with a dark sky.

│ One harbour has no lamp. Your program
│ should still draw it.

ℹ Tip
│ Run it on one harbour first.

┌──────────────┬───────┬──────┐
│ Harbour      │  Lamp │ Tide │
├──────────────┼───────┼──────┤
│ Gull Quay    │ green │  3.1 │
├──────────────┼───────┼──────┤
│ Skerry Point │  none │  1.7 │
└──────────────┴───────┴──────┘
── style ──





....AAAAAAAAAAAAA
BBB


B.CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
B.CCCCCCCCCCCCCCCCCCCCC

..DDD


BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
B.DDDDDDDDDDDD.B.DDDDD.B.DDDD.B
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
B..............B.......B......B
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
B..............B.......B......B
BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
.  default
A  dim strikethrough
B  dim
C  dim italic
D  bold
```

### fence

A fenced block. The fences stay on screen, since a box round every snippet would weigh more than the text between them. The program's [highlighter](code.md#syntax-highlighter-hook) colours the lines.

> Wrap exception (rule 1): code lines do not word-wrap. They are cut at the edge, as [Code](code.md#anatomy) cuts them, because wrapping would break their alignment (owner decision, 2026-10-18).

````wireframe 80x8 id=fence-80
Each step is one pass of this loop:

```python
  def lamp(colour):
      for step in range(5):
          glow(colour, 5 - step)
          print(f"{colour} lamp, step {step} of 5")
```
````

````text
── chars ──
Each step is one pass of this loop:

```python
  def lamp(colour):
      for step in range(5):
          glow(colour, 5 - step)
          print(f"{colour} lamp, step {step} of 5")
```
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

BBBBBBBBB
AACCC.DDDDEFFFFFFEE
AA....CCC.FFFF.CC.DDDDDEGEE
AA........DDDDEFFFFFFE.G.E.FFFFE
AA........DDDDDEFHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHE
BBB
── legend ──
.  default
A  fg=primary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
G  fg=syntax.constant
H  fg=syntax.string
````

```text
Callouts (80x8, 0-based):
1. r2, r7    Fence rows -- `border`, as written, with the language
2. r3-r6 c2  Code -- two cells in, no box, in the `syntax.*` roles
```

````wireframe 40x8 id=fence-40
Each step is one pass of this loop:

```python
  def lamp(colour):
      for step in range(5):
          glow(colour, 5 - step)
          print(f"{colour} lamp, step {s
```
````

```text
Callouts (40x8, 0-based):
1. r6 c39  Cut line -- ends at the edge with no mark, as in [Code](code.md#anatomy)
```

### Growing

A program may hand over a source that is still being written, as an answer that comes in piece by piece. `Md` draws what is there, as it is, and nothing marks the end (owner decision, 2026-10-10: no streaming output in 1.0). A mark still open at the end, such as the two stars of a strong run, stands as text until its partner comes. A caret at the end is [an open question](#open-questions).

A fence that has not closed is code from its first row on, and has no closing row yet.

````wireframe 80x5 id=growing-80
Each step is one pass of this loop:

```python
  def lamp(colour):
      for step in range
````

````text
── chars ──
Each step is one pass of this loop:

```python
  def lamp(colour):
      for step in range
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

BBBBBBBBB
AACCC.DDDDEFFFFFFEE
AA....CCC.FFFF.CC.FFFFF
── legend ──
.  default
A  fg=primary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.plain
````

```text
Callouts (80x5, 0-based):
1. r2     Open fence -- `border`, as written
2. r3-r4  What has arrived -- coloured as code; the last line stops in the middle of a word
```

### Minimum

Prose has no least width (owner decision, 2026-10-10). A word longer than the row, most often an address, breaks between characters; nothing is cut.

```wireframe 24x5 id=minimum-24
The brief is at the
school page
(https://school.example/
labs/harbour-lights/brie
f).
```

```text
── chars ──
The brief is at the
school page
(https://school.example/
labs/harbour-lights/brie
f).
── style ──
AAAAAAAAAAAAAAAABBB
BBBBBBBBBBB
CCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCCCC
CCA
── legend ──
A  fg=primary
B  fg=accent underline
C  fg=secondary
```

```text
Callouts (24x5, 0-based):
1. r1     Link text -- `accent` underlined, an OSC 8 link
2. r2-r4  Address -- `secondary`; longer than the row, so it breaks between characters
```

### Empty

An empty source, or one of blank lines only, has no rows.

## State model

| State          | Owner       | Type                 | Reset or clamp rule                                            |
| -------------- | ----------- | -------------------- | -------------------------------------------------------------- |
| source         | Binding     | `String`             | owned by the program; a change lays the whole source out again |
| marks          | Binding     | `[Span]`             | a mark whose words are not in the prose draws nothing          |
| highlighter    | Environment | `SyntaxHighlighter?` | read by fenced code; none draws plain                          |
| readable width | Environment | cells                | 72 unless the program sets it; holds prose only                |
| layout         | derived     | blocks and rows      | worked out on each layout pass from the source and the width   |

## Key table

None: `Md` takes no focus. A [Scroll](scroll.md) round it moves a long text.

## Mouse table

None. A click on a link is the terminal's.

## Sizing

`Md` is as wide as its widest block and as tall as its rows. The 72-cell limit holds for prose; code and tables may use the whole width (owner decision, 2026-10-18).

| Proposal  | Result                           | Rule                                                                                        |
| --------- | -------------------------------- | ------------------------------------------------------------------------------------------- |
| nil x nil | widest row, at most 72 for prose | every row                                                                                   |
| 100 x nil | prose 72, code and tables to 100 | blocks start at the leading edge; the rest is blank                                         |
| 40 x nil  | 40                               | prose wraps, code is cut, table columns hide                                                |
| any x 3   | 3 rows                           | the third row ends in `…` when it is text and more was to come (owner decision, 2026-10-18) |

## Environment

- `readableWidth`: the most a prose row takes, 72 by default.
- `.syntaxHighlighter(_:)` and `.codeTabWidth(_:)`: read by fenced code, as [Code](code.md#api-direction) says.

## Colour

| Part                    | Role                                             |
| ----------------------- | ------------------------------------------------ |
| prose, table cells      | `primary`                                        |
| heading, its marks      | `accent` bold, `secondary`                       |
| inline code             | `warning` on `surface`                           |
| link, its address       | `accent` underlined, `secondary`                 |
| list markers            | `info`                                           |
| `[✓]` and its text      | `accent`, `secondary` struck through             |
| `[ ]`                   | `secondary`                                      |
| quote, its rail         | `secondary` italic, `border`                     |
| callout                 | `info` or `warning` for the mark, title and rail |
| table lines, fence rows | `border`                                         |
| code                    | the `syntax.*` roles                             |

## Degradation

- ASCII: drawn above. The cut mark is `~`.
- `NO_COLOR`: drawn above. A link keeps its underline and its address, inline code has no mark left but its words, and a quote is dim beside a rail that keeps its glyph (owner decision, 2026-10-10).
- 16 colours: `surface` has no fill on a light terminal, so inline code there is `warning` text alone (owner decision, 2026-10-19).
- A terminal without OSC 8 shows the address, so no link is lost.

## Open questions

- **How a heading shows its level** (owner to weigh). A terminal has one letter size, so the level needs another sign.

A, recommended and drawn on this page: the source's own `#` marks, kept quiet. Every level can be told apart, in colour and without, and nothing looks like a link. It costs two cells or more before each heading.

```wireframe 80x11 id=question-marks-80
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night.

### The lamp

It fades in five steps.
```

```text
── chars ──
# Harbour Lights

Gull Quay at high tide, drawn by my program.

## What it does

It reads the list of harbours and paints each one at night.

### The lamp

It fades in five steps.
── style ──
AABBBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAABBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC

AAAABBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCC
── legend ──
A  fg=secondary
B  fg=accent bold
C  fg=primary
```

B: no marks. Level 1 is bold and underlined, level 2 bold, level 3 and below plain `accent`. This is what this page drew before, after omp. It is cleaner, but an underlined heading looks like a link, levels 3 to 6 are one look, and without colour level 3 is plain text.

```wireframe 80x11 id=question-weight-80
Harbour Lights

Gull Quay at high tide, drawn by my program.

What it does

It reads the list of harbours and paints each one at night.

The lamp

It fades in five steps.
```

```text
── chars ──
Harbour Lights

Gull Quay at high tide, drawn by my program.

What it does

It reads the list of harbours and paints each one at night.

The lamp

It fades in five steps.
── style ──
AAAAAAAAAAAAAA

BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB

CCCCCCCCCCCC

BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB

DDDDDDDD

BBBBBBBBBBBBBBBBBBBBBBB
── legend ──
A  fg=accent bold underline
B  fg=primary
C  fg=accent bold
D  fg=accent
```

- **What a table gives up first** (owner to weigh; B leaves Table's narrow rule, which this page has followed since the decision of 2026-10-18 on its cells). The exercise's table is 31 cells wide. Here it has 28.

A, as before and drawn on this page: the rightmost column hides whole, as [Table](table.md) does with columns of equal priority. Every cell left can be read, but nothing says that a column of the text is missing.

```wireframe 28x7 id=question-table-hide-28
┌──────────────┬───────┐
│ Harbour      │  Lamp │
├──────────────┼───────┤
│ Gull Quay    │ green │
├──────────────┼───────┤
│ Skerry Point │  none │
└──────────────┴───────┘
```

B, recommended: the widest column shrinks first, a cell at a time and down to 8 cells of text, and only when every column is that narrow does the rightmost hide. In a data table the program knows which column matters least; in a text nobody has said so, and a word cut with `…` shows that there was more.

```wireframe 28x7 id=question-table-shrink-28
┌───────────┬───────┬──────┐
│ Harbour   │  Lamp │ Tide │
├───────────┼───────┼──────┤
│ Gull Quay │ green │  3.1 │
├───────────┼───────┼──────┤
│ Skerry P… │  none │  1.7 │
└───────────┴───────┴──────┘
```

- **Whether text that is still coming has a mark at its end** (owner to weigh; B changes the decision of 2026-10-10).

A, his decision, recommended for 1.0 and drawn on this page: no mark. The text just ends. The program can say beside it that more is coming, as a [message](message.md) can with its own status.

```wireframe 80x3 id=question-end-plain-80
## What was hard

Each step is one pass of this lo
```

B: with `stream` on, one cell in reverse `accent` after the last character, still and not blinking, gone when `stream` turns off. It tells a pause from the end without a word, but it is one more thing that moves, and it needs `stream` in 1.0.

```wireframe 80x3 id=question-end-caret-80
## What was hard

Each step is one pass of this lo
```

```text
── chars ──
## What was hard

Each step is one pass of this lo
── style ──
AAABBBBBBBBBBBBB

CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCD
── legend ──
A  fg=secondary
B  fg=accent bold
C  fg=primary
D  fg=accent reverse -- the caret
```
