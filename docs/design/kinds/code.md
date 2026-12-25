---
kind: view
status: wireframed
wire: code
swift: Code
page: Text
group: documents
milestone: 5
cells: fallback
described: true
props:
- folds
- lang
- marks
- numbers
- nums
- overview
- path
- preview
- start
- text
- wrap
---

# Code

Source text with its spacing kept: numbered, highlighted, and with the lines that matter marked. A line keeps its row, so columns stay under each other. [Md](md.md) draws its fenced code with it, and a [stack trace](stacktrace.md) its excerpts.

The program owns the text and everything it says about it. `Code` takes no focus and sends no events; the pointer opens its folds and its preview and moves long lines sideways.

TSP reference: `elements/text.md#code`.

## API direction

```swift
Code(source)
  .path("draw.py")
  .numbers()
  .marks([.init(line: 23, tone: .error)])
```

| Prop       | Value         | Meaning                                                                                                           |
| ---------- | ------------- | ----------------------------------------------------------------------------------------------------------------- |
| `text`     | `String`      | The source.                                                                                                       |
| `path`     | `String`      | The file: draws a [header](#an-excerpt) and names the language by its extension.                                  |
| `lang`     | `String`      | The language, over the one from `path`; it draws nothing itself.                                                  |
| `numbers`  | `Bool`        | The number gutter.                                                                                                |
| `start`    | `Int`         | The first line's number, 1 by default.                                                                            |
| `nums`     | `[Int]`       | A number for every line, rising, for an excerpt with lines left out.                                              |
| `marks`    | list of marks | Lines to mark, each with a tone and, if wanted, the words in it that count.                                       |
| `wrap`     | `Bool`        | Long lines go on below instead of leaving the edge.                                                               |
| `preview`  | `lines: N`    | Only the first N lines until the reader asks for the rest.                                                        |
| `folds`    | list of folds | Runs of lines, `from` one `to` another, each shown as a single row that opens, with a `label`, `note` and `tone`. |
| `overview` | `Bool`        | A column at the end edge that shows where in the file the marks are.                                              |

### Syntax highlighter hook

Tessera ships no grammar (owner decision, 2026-10-10). A program installs a highlighter on any view, and all code under it, in `Code`, [Diff](diff.md) and [Md](md.md), is coloured by it. The names are proposals.

```swift
protocol SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken]
}

struct SyntaxToken {
  var range: Range<Int>  // UTF-8 offsets into the source
  var role: SyntaxRole   // one of the syntax.* roles
}

ContentView()
  .syntaxHighlighter(myHighlighter)
```

Code with no language, or under no highlighter, is `syntax.plain` throughout.

### Tab width

A tab moves to the next multiple of 2 cells, counted from the line's start (owner decision, 2026-10-10). `.codeTabWidth(_:)` on any view sets another width, as a number or by language: `.codeTabWidth { $0 == "fish" ? 4 : 2 }`.

## Anatomy

- **Gutter.** The number in `secondary`, right-aligned to the widest one shown, a blank, `│` in `border`, a blank. Without `numbers` there is no gutter.
- **Line.** One row for each line of the source, in the `syntax.*` roles.
- **Mark.** On a marked line the gutter's `│` becomes `▌` in the mark's tone, and the number takes the tone too. Nothing moves when a mark comes or goes. The line keeps its colours and gets no fill: the guide colours [the word and not the row](../guide.md#colour-only-for-meaning). Words the mark names are underlined in its tone. Without `numbers`, a block with marks has a gutter of two cells that holds only the `▌`.
- **Cut.** A line longer than the block ends in `…` at the edge. The mark is [open](#open-questions).
- **Fold.** One row: `▸` in the number's place, then the label in `secondary`, or `lines 5 to 16` when there is none, and the note after it. Opened, the row stays, with `▾`, over its lines.
- **Very long line.** Past 4,096 bytes a line stops and says how much is left, as in `… 18,204 more characters`, in `secondary`.
- **Left out.** Marks carry a heat and a wash in the reference; cells draw neither, and the lines round an `accent` mark are not faded. A fold's hover card is not drawn.

> Wrap exception (rule 1): code lines do not word-wrap unless `wrap` is on, since wrapping breaks indentation and columns (owner decision, 2026-10-18).

## States

### failing line

`draw.py`, with the line that stopped the program marked in `error`.

```wireframe 80x9 id=failing-80
17 │ def main():
18 │     with open("harbours.json") as file:
19 │         harbours = json.load(file)["harbours"]
20 │     print("Reading harbours.json:", len(harbours), "harbours")
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as file:
19 │         harbours = json.load(file)["harbours"]
20 │     print("Reading harbours.json:", len(harbours), "harbours")
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
── style ──
AA.B.CCC.DDDDEEE
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CC.GGGGE
AA.B.........GGGGGGGG.E.GGGGEDDDDEGGGGEEFFFFFFFFFFE
AA.B.....DDDDDEFFFFFFFFFFFFFFFFFFFFFFFFE.DDDEGGGGGGGGEE.FFFFFFFFFFE
AA.B.....CCC.GGGGGGG.CC.GGGGGGGGE
AA.B.........DDDEGGGGGGGEFFFFFFFFFEE
HH.H.........DDDDEGGGGGGGEFFFFFFEEFFFFFFFFEE
AA.B.........DDDDDEGGGGGGGEFFFFFFEE
AA.B.........DDDDEGGGGGGGEFFFFFFEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.plain
H  fg=error -- the mark and its line's number
```

```text
Callouts (80x9, 0-based):
1. r0-r8 c0-c1  Numbers -- `secondary`, right-aligned; `start` is 17
2. r0-r8 c3     Separator -- `│` in `border`
3. r6 c0-c3     Mark -- the number and `▌` in `error`; the line itself is drawn like the others
```

```wireframe 40x9 id=failing-40
17 │ def main():
18 │     with open("harbours.json") as …
19 │         harbours = json.load(file)…
20 │     print("Reading harbours.json:"…
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as …
19 │         harbours = json.load(file)…
20 │     print("Reading harbours.json:"…
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
── style ──
AA.B.CCC.DDDDEEE
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CC.A
AA.B.........GGGGGGGG.E.GGGGEDDDDEGGGGEA
AA.B.....DDDDDEFFFFFFFFFFFFFFFFFFFFFFFFA
AA.B.....CCC.GGGGGGG.CC.GGGGGGGGE
AA.B.........DDDEGGGGGGGEFFFFFFFFFEE
HH.H.........DDDDEGGGGGGGEFFFFFFEEFFFFFA
AA.B.........DDDDDEGGGGGGGEFFFFFFEE
AA.B.........DDDDEGGGGGGGEFFFFFFEE
── legend ──
.  default
A  fg=secondary -- numbers, cut marks
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.plain
H  fg=error
```

```text
Callouts (40x9, 0-based):
1. r1-r3, r6 c39  Cut line -- `…` in `secondary` at the edge
```

```wireframe 40x9 id=failing-ascii-40
17 | def main():
18 |     with open("harbours.json") as ~
19 |         harbours = json.load(file)~
20 |     print("Reading harbours.json:"~
21 |     for harbour in harbours:
22 |         sky(harbour["weather"])
23 >         lamp(harbour["lamp"]["colo~
24 |         water(harbour["tide"])
25 |         save(harbour["name"])
```

```text
Callouts (40x9, 0-based):
1. r6 c3          ASCII mark -- `>` in the place of `|`
2. r1-r3, r6 c39  ASCII cut mark -- `~`
```

Without colour the numbers and the separator are dim, and the marked line's are not: its number and its `▌` are bold.

```wireframe 40x9 id=failing-mono-40
17 │ def main():
18 │     with open("harbours.json") as …
19 │         harbours = json.load(file)…
20 │     print("Reading harbours.json:"…
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as …
19 │         harbours = json.load(file)…
20 │     print("Reading harbours.json:"…
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
── style ──
AA.A.........AAA
AA.A..............A...............A....A
AA.A..................A.....A....A....AA
AA.A..........A........................A
AA.A............................A
AA.A............A.......A.........AA
BB.B.............A.......A......AA.....A
AA.A..............A.......A......AA
AA.A.............A.......A......AA
── legend ──
.  default
A  dim
B  bold
```

### moved sideways

A wheel turned sideways moves the lines, a column a notch, as it does a [scroll view](scroll.md#mouse-table), and the gutter stays. All lines move together. A line cut at its start shows no mark there, since every line is.

```wireframe 40x9 id=sideways-40
17 │
18 │ n("harbours.json") as file:
19 │ ours = json.load(file)["harbours"]
20 │ eading harbours.json:", len(harbou…
21 │ our in harbours:
22 │ harbour["weather"])
23 ▌ (harbour["lamp"]["colour"])
24 │ r(harbour["tide"])
25 │ (harbour["name"])
```

```text
Callouts (40x9, 0-based):
1. r0-r8 c5   Column 12 of the source -- the lines have moved 12 cells; those shorter than that are blank
2. r6 c5-c31  The end of line 23, now in sight
```

### wrapped

With `wrap` on, a long line breaks after a blank, a comma or a closing bracket, or anywhere when there is none, and goes on two cells in from its own start. The number is on its first row; a mark is on all of them.

```wireframe 40x10 id=wrapped-40
19 │         harbours = json.load(file)
   │           ["harbours"]
20 │     print("Reading harbours.json:",
   │       len(harbours), "harbours")
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]
   ▌           ["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
```

```text
── chars ──
19 │         harbours = json.load(file)
   │           ["harbours"]
20 │     print("Reading harbours.json:",
   │       len(harbours), "harbours")
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]
   ▌           ["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
── style ──
AABCB........DDDDDDDD.E.DDDDEFFFFEDDDDE
AABCB..........EGGGGGGGGGGE
AABCB....FFFFFEGGGGGGGGGGGGGGGGGGGGGGGGE
AABCB......FFFEDDDDDDDDEE.GGGGGGGGGGE
AABCB....HHH.DDDDDDD.HH.DDDDDDDDE
AABCB........FFFEDDDDDDDEGGGGGGGGGEE
IIBIB........FFFFEDDDDDDDEGGGGGGE
IIBIB..........EGGGGGGGGEE
AABCB........FFFFFEDDDDDDDEGGGGGGEE
AABCB........FFFFEDDDDDDDEGGGGGGEE
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
D  fg=syntax.plain
E  fg=syntax.punctuation
F  fg=syntax.function
G  fg=syntax.string
H  fg=syntax.keyword
I  fg=error
```

```text
Callouts (40x10, 0-based):
1. r1, r3, r7  Second rows -- no number, two cells in from the start of their line
```

### Overflow footer

`preview` shows N lines and counts the others, in the words a [card](card.md) uses. A press on the row shows them all, and `▾ Show less` takes them away again. A preview that would hide nothing has no such row.

```wireframe 80x4 id=preview-80
17 │ def main():
18 │     with open("harbours.json") as file:
19 │         harbours = json.load(file)["harbours"]
▸ 6 more lines
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as file:
19 │         harbours = json.load(file)["harbours"]
▸ 6 more lines
── style ──
AA.B.CCC.DDDDEEE
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CC.GGGGE
AA.B.........GGGGGGGG.E.GGGGEDDDDEGGGGEEFFFFFFFFFFE
AAAAAAAAAAAAAA
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.plain
```

```text
Callouts (80x4, 0-based):
1. r3 c0-c13  More row -- `▸` and the count in `secondary`; a press opens the rest
```

```wireframe 40x10 id=preview-open-40
17 │ def main():
18 │     with open("harbours.json") as …
19 │         harbours = json.load(file)…
20 │     print("Reading harbours.json:"…
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
▾ Show less
```

### an excerpt

A `path`, a fold, and `nums` that skip from 17 to 21. The header is the folder in `secondary` and the name in `primary`; a row of `…` stands where numbers jump.

```wireframe 80x9 id=excerpt-80
labs/noor/draw.py
 3 │ def lamp(colour):
 4 │     for step in range(5):
 ▸ │ lines 5 to 16
17 │ def main():
 … │
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
```

```text
── chars ──
labs/noor/draw.py
 3 │ def lamp(colour):
 4 │     for step in range(5):
 ▸ │ lines 5 to 16
17 │ def main():
 … │
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
── style ──
AAAAAAAAAABBBBBBB
AABCBDDD.EEEEFGGGGGGFF
AABCB....DDD.GGGG.DD.EEEEEFHFF
AABCBAAAAAAAAAAAAA
AA.C.DDD.EEEEFFF
AABC
AA.C.....DDD.GGGGGGG.DD.GGGGGGGGF
AA.C.........EEEFGGGGGGGFIIIIIIIIIFF
JJ.J.........EEEEFGGGGGGGFIIIIIIFFIIIIIIIIFF
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
D  fg=syntax.keyword
E  fg=syntax.function
F  fg=syntax.punctuation
G  fg=syntax.plain
H  fg=syntax.constant
I  fg=syntax.string
J  fg=error
```

```text
Callouts (80x9, 0-based):
1. r0     Header -- `path`; a path too long loses its start, never its name
2. r3     Fold -- `▸`, and what it holds; a press opens it
3. r5 c1  Jump -- the numbers before and after do not follow each other
```

### overview

`overview` gives the last column to the whole file: a track in `border`, and `┃` in a mark's tone at the height its line has in the file. A press there on a mark goes to its line, when a [Scroll](scroll.md) holds the code. Here 8 rows of a file of 31 lines are shown.

```wireframe 40x8 id=overview-40
17 │ def main():                       │
18 │     with open("harbours.json") a… │
19 │         harbours = json.load(fil… │
20 │     print("Reading harbours.json… │
21 │     for harbour in harbours:      │
22 │         sky(harbour["weather"])   ┃
23 ▌         lamp(harbour["lamp"]["co… │
24 │         water(harbour["tide"])    │
```

```text
── chars ──
17 │ def main():                       │
18 │     with open("harbours.json") a… │
19 │         harbours = json.load(fil… │
20 │     print("Reading harbours.json… │
21 │     for harbour in harbours:      │
22 │         sky(harbour["weather"])   ┃
23 ▌         lamp(harbour["lamp"]["co… │
24 │         water(harbour["tide"])    │
── style ──
AA.B.CCC.DDDDEEE.......................B
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CA.B
AA.B.........GGGGGGGG.E.GGGGEDDDDEGGGA.B
AA.B.....DDDDDEFFFFFFFFFFFFFFFFFFFFFFA.B
AA.B.....CCC.GGGGGGG.CC.GGGGGGGGE......B
AA.B.........DDDEGGGGGGGEFFFFFFFFFEE...H
HH.H.........DDDDEGGGGGGGEFFFFFFEEFFFA.B
AA.B.........DDDDDEGGGGGGGEFFFFFFEE....B
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.plain
H  fg=error -- the marked line and its place in the file
```

```text
Callouts (40x8, 0-based):
1. r0-r7 c39  Overview -- the track; one cell stands for four lines
2. r5 c39     Mark -- line 23 of 31
```

### Minimum

Eight columns by three rows (owner decision, 2026-10-10): the gutter of a one-digit file and four cells of source. Below that the block is cut at the size it is given.

```wireframe 8x3 id=minimum-8
1 │ imp…
2 │
3 │ def…
```

### empty

An empty source has no rows. With `numbers` it is one row, the gutter of its first line, as an editor shows an empty file.

```wireframe 40x1 id=empty-40
1 │
```

## State model

| State            | Owner       | Type                  | Reset or clamp rule                                                          |
| ---------------- | ----------- | --------------------- | ---------------------------------------------------------------------------- |
| source and props | Binding     | as listed             | owned by the program                                                         |
| highlighter      | Environment | `SyntaxHighlighter?`  | none draws plain                                                             |
| tab width        | Environment | cells, or by language | 2 by default                                                                 |
| preview opened   | NodeState   | `Bool`                | starts closed; kept while the source changes                                 |
| folds opened     | NodeState   | set of first lines    | starts from each fold's `open`; a fold the program removes is forgotten      |
| sideways offset  | NodeState   | cells                 | 0 to the longest line less the width; clamped on every layout; 0 with `wrap` |

## Key table

None: `Code` takes no focus, so a page with twenty snippets does not have twenty stops. A program that wants folds or `wrap` on a key binds it and states the prop.

## Mouse table

| Event                   | Region         | Precondition                          | Effect                                           | Consumed |
| ----------------------- | -------------- | ------------------------------------- | ------------------------------------------------ | -------- |
| click                   | More row       | always                                | shows the hidden lines, or takes them away again | yes      |
| click                   | Fold           | always                                | opens or closes it                               | yes      |
| click                   | Overview       | on a mark, inside a `Scroll`          | scrolls to the marked line                       | yes      |
| wheel-left, wheel-right | Line           | `wrap` off, a column further that way | moves the lines one column                       | yes      |
| wheel-left, wheel-right | Line           | no column further that way            | none; goes to the view around it                 | no       |
| move                    | More row, Fold | always                                | underlines its words                             | no       |

## Sizing

As wide as the gutter and the longest line, and as tall as its rows; wider than that, the rest is blank. Narrower, lines are cut, or wrap with `wrap`. A height that is too small cuts the last rows, so put a long file in a [Scroll](scroll.md) or give it a `preview`.

## Colour

| Part                                     | Role                                          |
| ---------------------------------------- | --------------------------------------------- |
| source                                   | the [syntax roles](../tokens.md#syntax-roles) |
| numbers, cut marks, jump, fold, more row | `secondary`                                   |
| separator, overview track                | `border`                                      |
| mark, its number, its words' underline   | the mark's tone, `accent` by default          |
| header                                   | folder `secondary`, name `primary`            |

## Degradation

- ASCII: the separator is `|`, a mark `>`, a cut `~`, folds `+` and `-`, and the overview's marks `#`. The source is not changed.
- `NO_COLOR`: drawn above. Comments are italic and dim, punctuation dim, all other source plain.
- 16 colours: a syntax hue that falls under 3:1 on a known background is drawn as `syntax.plain`.

## Open questions

- **What a cut line looks like** (owner to weigh). At 40 columns the line that fails is 39 cells and has room for 35. The decision of 2026-10-18 cuts lines with no mark; now that the lines can be moved sideways, a sign that there is more to see would help.

A, recommended and drawn on this page: `…` in the last cell of each cut line. It costs one cell, and only on lines that are cut.

```wireframe 40x4 id=question-dots-40
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
```

```text
── chars ──
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colo…
24 │         water(harbour["tide"])
── style ──
AA.B.....CCC.DDDDDDD.CC.DDDDDDDDE
AA.B.........FFFEDDDDDDDEGGGGGGGGGEE
HH.H.........FFFFEDDDDDDDEGGGGGGEEGGGGGA
AA.B.........FFFFFEDDDDDDDEGGGGGGEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=syntax.punctuation
F  fg=syntax.function
G  fg=syntax.string
H  fg=error
```

B: no mark, as decided before. The last cell shows source, but a cut line reads as a whole one: here, as a call with its bracket missing.

```wireframe 40x4 id=question-none-40
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
```

```text
── chars ──
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
── style ──
AA.B.....CCC.DDDDDDD.CC.DDDDDDDDE
AA.B.........FFFEDDDDDDDEGGGGGGGGGEE
HH.H.........FFFFEDDDDDDDEGGGGGGEEGGGGGG
AA.B.........FFFFFEDDDDDDDEGGGGGGEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=syntax.punctuation
F  fg=syntax.function
G  fg=syntax.string
H  fg=error
```

C: a sideways scroll mark under the lines, as a [scroll view](scroll.md#horizontal-only) has. It shows how far the lines go, but takes a row from every block with one long line and does not say which lines are cut.

```wireframe 40x5 id=question-bar-40
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────
```

```text
── chars ──
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────
── style ──
AA.B.....CCC.DDDDDDD.CC.DDDDDDDDE
AA.B.........FFFEDDDDDDDEGGGGGGGGGEE
HH.H.........FFFFEDDDDDDDEGGGGGGEEGGGGGG
AA.B.........FFFFFEDDDDDDDEGGGGGGEE
.....IIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIBBBB
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=syntax.punctuation
F  fg=syntax.function
G  fg=syntax.string
H  fg=error
I  fg=accent
```
