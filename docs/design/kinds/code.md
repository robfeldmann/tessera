---
kind: view
status: implemented
wire: code
swift: Code
page: Text
group: documents
milestone: 5
cells: drawn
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

Source text with its spacing kept: numbered, highlighted, and with the lines that matter marked. A line keeps its row, so columns stay under each other. [MarkdownView](md.md) draws its fenced code with it, and a [stack trace](stacktrace.md) its excerpts.

The program owns the text and everything it says about it. `Code` takes the focus while a key can do something in it: move lines [too wide for it](#moved-sideways) or [taller than it](#a-view-of-its-own), [open a fold or the preview](#the-cursor), or [copy](#a-copy-button). What the pointer does there the keys do too, and the program can open a fold or the preview itself.

What a reader may do with a long line, and with the text, is the program's to say: scroll it sideways, the default; see it wrapped, with `longLines(.wrap)`, or cut, with `longLines(.cut)`; copy it, with `copyable()`.

It was adopted for 1.0 with syntax highlighting (owner decision, omp2 review, 2026-10).

TSP reference: `elements/text.md#code`.

## API direction

```swift
Code(source)
  .path("draw.py")
  .lineNumbers()
  .marks([.init(line: 23, tone: .error)])
  .folds([CodeFold(5...16).expanded(isLoopOpen)])
  .onFold { fold, open in isLoopOpen = open }
```

| Prop              | Value              | Meaning                                                                                                                   |
| ----------------- | ------------------ | ------------------------------------------------------------------------------------------------------------------------- |
| `text`            | `String`           | The source.                                                                                                               |
| `path`            | `String`           | The file: draws a [header](#an-excerpt) and names the language by its extension.                                          |
| `lang`            | `String`           | The language, over the one from `path`; it draws nothing itself.                                                          |
| `numbers`         | `Bool`             | The number gutter.                                                                                                        |
| `start`           | `Int`              | The first line's number, 1 by default.                                                                                    |
| `nums`            | `[Int]`            | A number for every line, rising, for an excerpt with lines left out.                                                      |
| `marks`           | list of marks      | Lines to mark, each with a tone and, if wanted, the words in it that count.                                               |
| `wrap`            | `Bool`             | Long lines go on below instead of leaving the edge.                                                                       |
| `scrollsSideways` | `Bool`             | Lines too long for the width scroll sideways, over a [bar](#moved-sideways); on by default. Off, they end at the edge.    |
| `copyable`        | `Bool`             | A [button](#a-copy-button) that puts the source on the clipboard; off by default.                                         |
| `top`             | `Int`, a binding   | The number of the first line in view, for a program that puts a jump on a key.                                            |
| `preview`         | `lines: N`, `open` | Only the first N lines of the source until the reader or the program opens the rest.                                      |
| `folds`           | list of folds      | Runs of lines, `from` one `to` another, each shown as a single row that opens, with a `label`, `note`, `tone` and `open`. |
| `overview`        | `Bool`             | The marks of the whole file, on the scroll mark of a `Code` with [less height than lines](#a-view-of-its-own).            |

The program has the last word on what is open: a changed `open`, on a fold or on `preview`, is followed at any time, and a press changes it: a fold reports it with `onFold`, and a preview writes the binding given to `preview(lines:isExpanded:)`. `open`, `top`, `scrollsSideways` and `copyable` are not in the reference; the first three are [offered below](#open-questions).

### Syntax highlighter hook

Tessera ships no grammar (owner decision, 2026-10-10). A program installs a highlighter on any view, and all code under it, in `Code`, [Diff](diff.md) and [MarkdownView](md.md), is coloured by it. The names are proposals.

```swift
protocol SyntaxHighlighter: Equatable, Sendable {
  func tokens(for source: String, language: String) -> [SyntaxToken]
}

struct SyntaxToken {
  var range: Range<Int>  // UTF-8 offsets into the source
  var role: SyntaxRole   // one of the syntax.* roles
}

ContentView()
  .syntaxHighlighter(myHighlighter)
```

Code with no language, or under no highlighter, is `syntax.plain` throughout. The language is `lang`, or else the extension of `path`. A highlighter is asked again only when it, the source or the language changes, which is why two of them can be compared. [Highlighting code](../../../Sources/TesseraWidgets/TesseraWidgets.docc/HighlightingCode.md) builds one on Tree-sitter.

### Tab width

A tab moves to the next multiple of 2 cells, counted from the line's start (owner decision, 2026-10-10). `.codeTabWidth(_:)` on any view sets another width, as a number or by language: `.codeTabWidth { $0 == "fish" ? 4 : 2 }`.

## Anatomy

- **Gutter.** The number in `secondary`, right-aligned to the widest one shown, a blank, `│` in `border`, a blank. Without `numbers` there is no gutter.
- **Line.** One row for each line of the source, in the `syntax.*` roles. A line longer than the block ends at the edge and nothing in it marks the cut (owner decision, 2026-10-18).
- **Bar.** Under the rows of a block with a line too long for it, a [scroll mark](../primitives/scroll-indicator.md) as wide as the source says how far the lines go and how far they have [moved](#moved-sideways) (owner decision, 2026-12-25). It has no row while every line fits, with `longLines(.wrap)`, or with `longLines(.cut)`.
- **Mark.** On a marked line the gutter's `│` becomes `▌` in the mark's tone, and the number takes the tone too. Nothing moves when a mark comes or goes. The line keeps its colours and gets no fill: the guide colours [the word and not the row](../guide.md#colour-only-for-meaning). Words the mark names take its tone and an underline. Without `numbers`, a block with marks has a gutter of two cells that holds only the `▌`.
- **Fold.** One row: `▸` in the number's place, then the label in `secondary`, or `lines 5 to 16` when there is none, and the note after it. Opened, the row stays, with `▾`, over its lines. Its `tone` colours the `▸` and the label. A mark on a line inside a closed fold puts its `▌` on the fold's row. Without `numbers` the `▸` stands before the label. A fold that reaches past the source ends with it, and of two that overlap the one that starts first is drawn, or the longer when both start on one line.
- **Very long line.** Past 4,096 bytes a line stops and says how much is left, as in `… 18,204 more characters`, in `secondary`.
- **Header.** The `path`, its folders in `secondary` and its name in `primary`. With `copyable` a [button](button.md) `Copy` stands at the right end of the same row, or alone in it without a `path`, and the block takes the whole width it is offered (owner decision, 2026-12-25).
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

```wireframe 40x10 id=failing-40
17 │ def main():
18 │     with open("harbours.json") as f
19 │         harbours = json.load(file)[
20 │     print("Reading harbours.json:",
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as f
19 │         harbours = json.load(file)[
20 │     print("Reading harbours.json:",
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
── style ──
AA.B.CCC.DDDDEEE
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CC.G
AA.B.........GGGGGGGG.E.GGGGEDDDDEGGGGEE
AA.B.....DDDDDEFFFFFFFFFFFFFFFFFFFFFFFFE
AA.B.....CCC.GGGGGGG.CC.GGGGGGGGE
AA.B.........DDDEGGGGGGGEFFFFFFFFFEE
HH.H.........DDDDEGGGGGGGEFFFFFFEEFFFFFF
AA.B.........DDDDDEGGGGGGGEFFFFFFEE
AA.B.........DDDDEGGGGGGGEFFFFFFEE
.....IIIIIIIIIIIIIIIIIIIBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=secondary -- numbers
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.plain
H  fg=error
I  fg=accent -- the bar's thumb
```

```text
Callouts (40x10, 0-based):
1. r1-r3, r6 c39  Cut line -- ends at the edge; nothing in it marks the cut
2. r9 c5-c39      Bar -- 35 of 62 cells in view, from the first
```

```wireframe 40x10 id=failing-ascii-40
17 | def main():
18 |     with open("harbours.json") as f
19 |         harbours = json.load(file)[
20 |     print("Reading harbours.json:",
21 |     for harbour in harbours:
22 |         sky(harbour["weather"])
23 >         lamp(harbour["lamp"]["colou
24 |         water(harbour["tide"])
25 |         save(harbour["name"])
     ###################----------------
```

```text
Callouts (40x10, 0-based):
1. r6 c3      ASCII mark -- `>` in the place of `|`
2. r9 c5-c39  ASCII bar -- `#` on `-`
```

Without colour the numbers and the separator are dim, and the marked line's are not: its number and its `▌` are bold. So is the bar's thumb, on a dim track. A column with `overview` marks has a dim thumb, and `▐` marks that differ from it by shape.

```wireframe 40x10 id=failing-mono-40
17 │ def main():
18 │     with open("harbours.json") as f
19 │         harbours = json.load(file)[
20 │     print("Reading harbours.json:",
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
```

```text
── chars ──
17 │ def main():
18 │     with open("harbours.json") as f
19 │         harbours = json.load(file)[
20 │     print("Reading harbours.json:",
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
── style ──
AA.A.........AAA
AA.A..............A...............A
AA.A..................A.....A....A....AA
AA.A..........A........................A
AA.A............................A
AA.A............A.......A.........AA
BB.B.............A.......A......AA
AA.A..............A.......A......AA
AA.A.............A.......A......AA
.....BBBBBBBBBBBBBBBBBBBAAAAAAAAAAAAAAAA
── legend ──
.  default
A  dim
B  bold
```

### moved sideways

Left and Right, or `h` and `l`, move the lines a column, and so does a wheel turned sideways, a column a notch, as it does a [scroll view](scroll.md#mouse-table) (owner decision, 2026-12-25). All lines move together; the gutter stays. The bar's thumb moves with them. A block with a line too long for it takes the focus for this, at its full height too; one whose lines all fit does not.

```wireframe 40x10 id=sideways-40
17 │
18 │ n("harbours.json") as file:
19 │ ours = json.load(file)["harbours"]
20 │ eading harbours.json:", len(harbour
21 │ our in harbours:
22 │ harbour["weather"])
23 ▌ (harbour["lamp"]["colour"])
24 │ r(harbour["tide"])
25 │ (harbour["name"])
     ───────🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋─────────
```

```text
Callouts (40x10, 0-based):
1. r0-r8 c5   Column 12 of the source -- the lines have moved 12 cells; those shorter than that are blank
2. r6 c5-c31  The end of line 23, now in sight
3. r9 c12-c30 The thumb, 7 cells along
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

`preview` shows N lines and counts the rest, in the words a [card](card.md) uses, `▸ 1 more line` for one. It counts lines of the source, not rows, so the words are true at every width; with `wrap` the lines can take more rows than N. A press on the row shows them all, and `▾ Show less` takes them away again. A preview that would hide nothing has no such row.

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

```wireframe 40x11 id=preview-open-40
17 │ def main():
18 │     with open("harbours.json") as f
19 │         harbours = json.load(file)[
20 │     print("Reading harbours.json:",
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
▾ Show less
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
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

### a copy button

With `copyable` a reader can take the whole source, exactly as the program gave it: without numbers, with its tabs, and with the lines that a fold, the preview or the edge hides. It is off unless the program asks for it (owner decision, 2026-12-25). `Copy` is a small [button](button.md) with its key, `c`, and answers a press or the key wherever the focus is. After a copy it reads `▐✔ Copied  c▌` for two seconds, which says that the text was sent to the terminal, not that the clipboard holds it, as [Button](button.md) says. Where the row has no room for the word without cutting the path, the button shows the check mark alone, as wide as it was, so at rest the longer word costs nothing. Should the source change before the two seconds are up, the button reads `Copy` again. While it does, a key legend that lists `c` reads `c copied`; in a row without the two cells that takes, `copied` stands where `c copy` did, so that no other entry moves, and a row that does not list `c` stays as it is. The word ends with the button's, also while the block is scrolled out of sight. The copy key is `c` and a program cannot change it; while the code has the focus, a `c` the program binds itself does not reach it.

```wireframe 80x4 id=copy-80
labs/noor/draw.py                                                      ▐Copy  c▌
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
```

```text
── chars ──
labs/noor/draw.py                                                      ▐Copy  c▌
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
── style ──
AAAAAAAAAABBBBBBB......................................................CDDDDEEEC
AA.F.....HHH.GGGGGGG.HH.GGGGGGGGI
AA.F.........JJJIGGGGGGGIKKKKKKKKKII
LL.L.........JJJJIGGGGGGGIKKKKKKIIKKKKKKKKII
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=surface -- the button's ends
D  fg=primary bg=surface
E  fg=secondary bg=surface
F  fg=border
G  fg=syntax.plain
H  fg=syntax.keyword
I  fg=syntax.punctuation
J  fg=syntax.function
K  fg=syntax.string
L  fg=error
```

```text
Callouts (80x4, 0-based):
1. r0 c0-c16   Path -- in what the button leaves; a path too long loses its start
2. r0 c70-c79  Copy -- a click or `c` puts the source on the clipboard
```

```wireframe 40x5 id=copy-40
labs/noor/draw.py              ▐Copy  c▌
21 │     for harbour in harbours:
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colou
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────
```

### an opened fold

The lines the loop draws with, folded together as `what is drawn`. Opened, they stand under their row. The mark on line 23 names the words that failed, `["colour"]`, and those take its tone and an underline.

```wireframe 80x6 id=fold-open-80
21 │     for harbour in harbours:
 ▾ │ what is drawn  3 lines
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
```

```text
── chars ──
21 │     for harbour in harbours:
 ▾ │ what is drawn  3 lines
22 │         sky(harbour["weather"])
23 ▌         lamp(harbour["lamp"]["colour"])
24 │         water(harbour["tide"])
25 │         save(harbour["name"])
── style ──
AABCB....DDD.EEEEEEE.DD.EEEEEEEEF
AABCBAAAAAAAAAAAAABBAAAAAAA
AA.C.........GGGFEEEEEEEFHHHHHHHHHFF
II.I.........GGGGFEEEEEEEFHHHHHHFJJJJJJJJJJF
AA.C.........GGGGGFEEEEEEEFHHHHHHFF
AA.C.........GGGGFEEEEEEEFHHHHHHFF
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
D  fg=syntax.keyword
E  fg=syntax.plain
F  fg=syntax.punctuation
G  fg=syntax.function
H  fg=syntax.string
I  fg=error -- the mark and its line's number
J  fg=error underline -- the words the mark names
```

```text
Callouts (80x6, 0-based):
1. r1 c1       Opened fold -- `▾`; a press closes it
2. r1 c5-c26   Label and note -- `secondary`; the fold has no `tone`
3. r3 c23-c32  Words of the mark -- `error`, underlined
```

Closed, the row carries the mark, so a fold never hides that something in it is wrong.

```wireframe 40x3 id=fold-mark-40
21 │     for harbour in harbours:
 ▸ ▌ what is drawn  3 lines
25 │         save(harbour["name"])
```

```text
── chars ──
21 │     for harbour in harbours:
 ▸ ▌ what is drawn  3 lines
25 │         save(harbour["name"])
── style ──
AA.B.....CCC.DDDDDDD.CC.DDDDDDDDE
AAFGFAAAAAAAAAAAAAFFAAAAAAA
AA.B.........HHHHEDDDDDDDEIIIIIIEE
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.plain
E  fg=syntax.punctuation
F  fg=primary
G  fg=error -- the mark of line 23, inside the fold
H  fg=syntax.function
I  fg=syntax.string
```

### The cursor

A block with a fold or a preview takes the focus, and the focus puts a cursor on a row
that opens: a fill under the whole row, the one a [list](list.md) has under its current
row. Without colour the row is in reverse, so it shows in ASCII too. A block without the
focus draws no cursor.

A row is in sight when the block shows it and so does every scroll view around the block.
Up and Down move the cursor to the next row in sight that opens. Where there is none that
way, they scroll: the block its own lines, or the scroll view around it, so no line is
skipped. A cursor whose row is out of sight goes to the nearest row in sight, and takes its
row back when that returns.

Enter and Space open the row under the cursor, or close it again, as a press does, and
report it with `onFold` or the preview's binding. A fold that opens in a scroll view brings its first
line into view; an opened preview leaves the view where it stood, on the first of the lines
it showed; closing either keeps its row in view. A block that scrolls its own lines keeps
its place, so the row that closes a long preview is out of sight until a key or the wheel
brings it back.

A block whose only key is `c` shows the focus on its button, and there Enter and Space
press the button, unless a default button beside the block or a key of the program's takes
them; on a fold or preview row they are the block's own. Where no row in sight can show the focus, because the button and the bar
are scrolled away and no row or scroll mark stands for it, the first column of the rows in
sight takes the cursor's fill, and the legend lists `c`.

### a view of its own

`Code` is as tall as its rows, and a long file goes in a [ScrollView](scroll.md), which then moves it and has the keys. Given less height than it has rows, as by `.frame(height: 9)`, `Code` scrolls its lines itself. The header and the bar stay, and the last two columns are a blank and the [scroll mark](../primitives/scroll-indicator.md). Here 8 rows of a file of 31 lines are in view, from line 17.

`overview` adds the file's marks to that column, which is a map of the whole file, so a mark does not line up with its line in view: it is meant for files much longer than the view. It draws `▐` in a mark's tone at the height its line has in the file, over the track and the thumb alike. While marks stand there the thumb is `secondary` and not `accent`, so that a mark does not read as a second thumb. Where the scroll mark's style draws its thumb as `▐`, the marks are `▌`. The column keeps still while the lines move, since `Code` moves only the lines. A press on a mark brings its line into view. At its full height, in a `ScrollView` or not, every line is in place already and `overview` draws nothing: in a `ScrollView` the column would leave with the code.

```wireframe 40x9 id=overview-40
17 │ def main():                       │
18 │     with open("harbours.json") as ▐
19 │         harbours = json.load(file │
20 │     print("Reading harbours.json: │
21 │     for harbour in harbours:      █
22 │         sky(harbour["weather"])   ▐
23 ▌         lamp(harbour["lamp"]["col │
24 │         water(harbour["tide"])    │
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
```

```text
── chars ──
17 │ def main():                       │
18 │     with open("harbours.json") as ▐
19 │         harbours = json.load(file │
20 │     print("Reading harbours.json: │
21 │     for harbour in harbours:      █
22 │         sky(harbour["weather"])   ▐
23 ▌         lamp(harbour["lamp"]["col │
24 │         water(harbour["tide"])    │
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
── style ──
AA.B.CCC.DDDDEEE.......................B
AA.B.....CCCC.DDDDEFFFFFFFFFFFFFFFE.CC.G
AA.B.........HHHHHHHH.E.HHHHEDDDDEHHHH.B
AA.B.....DDDDDEFFFFFFFFFFFFFFFFFFFFFFF.B
AA.B.....CCC.HHHHHHH.CC.HHHHHHHHE......A
AA.B.........DDDEHHHHHHHEFFFFFFFFFEE...J
JJ.J.........DDDDEHHHHHHHEFFFFFFEEFFFF.B
AA.B.........DDDDDEHHHHHHHEFFFFFFEE....B
.....IIIIIIIIIIIIIIIIIBBBBBBBBBBBBBBBB
── legend ──
.  default
A  fg=secondary -- the numbers, and the column's thumb beside the marks
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=warning -- line 5, out of sight
H  fg=syntax.plain
I  fg=accent -- the bar's thumb
J  fg=error -- line 23, and its place in the file
```

```text
Callouts (40x9, 0-based):
1. r4-r5 c39  Thumb -- the 8 rows in view, 4 rows down the column
2. r5 c39     Mark on the thumb -- line 23 of 31, in sight
3. r1 c39     Mark on the track -- line 5, further up; a press goes there
4. r8 c5-c37  Bar -- under the source alone, and it keeps its row while the lines scroll
```

With the focus the track turns heavy in `focus`, as a [split's divider](split.md) does, and a box round it shows its ring too. The bar's track turns bold in `focus`, and is all that shows it on a block that only scrolls sideways.

```wireframe 40x9 id=focused-40
17 │ def main():                       ┃
18 │     with open("harbours.json") as ┃
19 │         harbours = json.load(file ┃
20 │     print("Reading harbours.json: ┃
21 │     for harbour in harbours:      █
22 │         sky(harbour["weather"])   █
23 ▌         lamp(harbour["lamp"]["col ┃
24 │         water(harbour["tide"])    ┃
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
```

```text
── chars ──
17 │ def main():                       ┃
18 │     with open("harbours.json") as ┃
19 │         harbours = json.load(file ┃
20 │     print("Reading harbours.json: ┃
21 │     for harbour in harbours:      █
22 │         sky(harbour["weather"])   █
23 ▌         lamp(harbour["lamp"]["col ┃
24 │         water(harbour["tide"])    ┃
     🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋🬋────────────────
── style ──
AA.B.CCC.DDDDEEE.......................F
AA.B.....CCCC.DDDDEGGGGGGGGGGGGGGGE.CC.F
AA.B.........HHHHHHHH.E.HHHHEDDDDEHHHH.F
AA.B.....DDDDDEGGGGGGGGGGGGGGGGGGGGGGG.F
AA.B.....CCC.HHHHHHH.CC.HHHHHHHHE......I
AA.B.........DDDEHHHHHHHEGGGGGGGGGEE...I
JJ.J.........DDDDEHHHHHHHEGGGGGGEEGGGG.F
AA.B.........DDDDDEHHHHHHHEGGGGGGEE....F
.....IIIIIIIIIIIIIIIIIFFFFFFFFFFFFFFFF
── legend ──
.  default
A  fg=secondary
B  fg=border
C  fg=syntax.keyword
D  fg=syntax.function
E  fg=syntax.punctuation
F  fg=focus bold -- the tracks, with focus
G  fg=syntax.string
H  fg=syntax.plain
I  fg=accent -- the thumbs
J  fg=error
```

### Minimum

Eight columns by three rows (owner decision, 2026-10-10): the gutter of a one-digit file and four cells of source. The bar of a line longer than that takes a fourth. Below that the block is cut at the size it is given.

```wireframe 8x4 id=minimum-8
1 │ impo
2 │
3 │ def
    🬋───
```

### empty

An empty source has no rows. With `numbers` it is one row, the gutter of its first line, as an editor shows an empty file.

```wireframe 40x1 id=empty-40
1 │
```

## State model

| State              | Owner                 | Type                  | Reset or clamp rule                                                                                  |
| ------------------ | --------------------- | --------------------- | ---------------------------------------------------------------------------------------------------- |
| source and props   | Binding               | as listed             | owned by the program                                                                                 |
| highlighter        | Environment           | `SyntaxHighlighter?`  | none draws plain                                                                                     |
| tab width          | Environment           | cells, or by language | 2 by default                                                                                         |
| preview opened     | Binding, or NodeState | `Bool`                | the program's `open` when it gives one, closed at first otherwise; kept when the source or N changes |
| folds opened       | Binding, or NodeState | `Bool` for each fold  | as for the preview; a fold the program removes is forgotten                                          |
| first line in view | Binding, or NodeState | row                   | with less height than rows; clamped to the last full view on every layout                            |
| cursor             | NodeState             | a fold or preview     | the row last pressed or moved to; while it is out of view, the nearest in view that opens            |
| sideways offset    | NodeState             | cells                 | 0 to the longest line less the width; clamped on every layout; 0 with wrapped or cut lines           |

- A fold is known by its `from`. When the source changes, it is the same fold while its first line and every line before it are as they were, or else while all its lines and every line after them are, and then it moves with them. Any other starts as the program says. So a fold stays open while the lines in it change or grow. Lines added just above a fold that begin as it does are taken for its own. (owner to weigh)
- A press is held against an earlier `open` sent back late only while the program gives one. Once a frame shows the program holding the latest choice, nothing is waited for, and an earlier choice that still arrives is followed: a slow program can open and shut a fold once more before it settles, but a fold never stays against it. (owner to weigh)
- A new layout of the same source, by `wrap`, a new width or a fold opened above, keeps the first line in view and the row within it. A new source keeps the row, unless the line numbered `top` was the first in view, which then stays first. A press on a fold or the preview that brings another line first gives the program that line. A block with no height for a row keeps its place. A `top` that cannot be the first line in view yet, since the block has rows enough for all the lines after it, is followed once it can, unless a person has moved the lines or opened a fold. (owner to weigh) Where several marks share a cell, the first one shows.
- The preview has no row when a closed fold holds every line past it, since the row would show nothing. (owner to weigh)

## Key table

`Code` takes the focus only while a key can do something in it, so a page of snippets that fit, with nothing to open or copy, has no stop for any of them. The keys that scroll are those of a [ScrollView](scroll.md#key-table), on the same terms: one that cannot move goes on to the view around it.

| Key                   | Precondition                                            | Effect                                       | Consumed |
| --------------------- | ------------------------------------------------------- | -------------------------------------------- | -------- |
| Up, Down, `k`, `j`    | focused, a row that opens further that way, in sight    | moves the cursor to it                       | yes      |
| Up, Down, `k`, `j`    | focused, none in sight that way, a row further that way | moves the lines one row                      | yes      |
| PgUp, PgDn            | focused, a row further that way                         | moves the lines by the rows in view less one | yes      |
| Home, End, `g`, `G`   | focused, not there yet                                  | goes to the first line, or the last          | yes      |
| Left, Right, `h`, `l` | focused, a line too long, a column further              | moves the lines one column                   | yes      |
| Enter, Space          | focused, the cursor on a fold or preview row in sight   | opens or closes it and reports it            | yes      |
| Enter, Space          | focused, `copyable`, the focus drawn on its button      | puts the source on the clipboard             | yes      |
| `c`                   | `copyable`, on the page or focused                      | puts the source on the clipboard             | yes      |
| any that moves        | focused, nothing further that way                       | none; goes to the view around it             | no       |

`c` is the shortcut its button shows, so it needs no focus. Of several `copyable` blocks the one with the focus answers it, or the first when none has it. (owner to weigh)

The legend names the arrows `move` in a block that only has rows to open, and `scroll` in one that scrolls; Enter says whether it opens or closes the row under the cursor. A block that scrolls its lines both ways names both keys in one entry, `⇟/→ scroll`, where the row has room for Right, which gives way before any other key.

`Code` claims no key for `wrap` or a jump to a mark. The program binds one and sets `wrap` or `top`.

## Mouse table

| Event                   | Region         | Precondition                                  | Effect                                                           | Consumed |
| ----------------------- | -------------- | --------------------------------------------- | ---------------------------------------------------------------- | -------- |
| click                   | More row       | always                                        | shows the hidden lines, or takes them away again, and reports it | yes      |
| click                   | Fold           | always                                        | opens or closes it and reports it                                | yes      |
| click                   | Overview       | on a mark                                     | brings the marked line into view                                 | yes      |
| click                   | Copy button    | `copyable`                                    | puts the source on the clipboard                                 | yes      |
| click                   | anywhere else  | takes the focus                               | focuses the block                                                | yes      |
| wheel-up, wheel-down    | Line           | less height than rows, a row further that way | moves the lines one row                                          | yes      |
| wheel-left, wheel-right | Line, bar      | a line too long, a column further that way    | moves the lines one column                                       | yes      |
| wheel-left, wheel-right | Line, bar      | no column further that way                    | none; goes to the view around it                                 | no       |
| move                    | More row, Fold | always                                        | underlines its words                                             | no       |

## Sizing

As wide as the gutter and the longest line, and as tall as its rows up to `preview` (owner decision, 2026-10-10); wider than that, the rest is blank. Narrower, lines are cut and the bar takes one row more, or they wrap with `wrap`. A `path` or `copyable` adds the header's row, and `copyable` takes the whole width offered. With less height than rows it [scrolls](#a-view-of-its-own).

## Colour

| Part                        | Role                                          |
| --------------------------- | --------------------------------------------- |
| source                      | the [syntax roles](../tokens.md#syntax-roles) |
| numbers, jump, more row     | `secondary`                                   |
| fold                        | its `tone`, or `secondary`                    |
| separator, tracks           | `border`; the tracks `focus` with focus       |
| thumbs                      | `accent`; `secondary` beside overview marks   |
| mark, its number, its words | the mark's tone, `accent` by default          |
| header                      | folder `secondary`, name `primary`            |

## Degradation

- ASCII: the separator is `|`, a mark `>`, folds `+` and `-`, and the overview's marks `<`, beside a `#` thumb. The track with focus is a bold `|`. The bar is `#` on `-`. The source is not changed.
- `NO_COLOR`: drawn above. Comments are italic and dim, punctuation dim, all other source plain.
- 16 colours: a syntax hue that falls under 3:1 on a known background is drawn as `syntax.plain`.

## Open questions

- **What a program needs to put a fold, the preview or a jump on a key** (owner to weigh). The reference has `folds` with an `open` that counts only at the start, and no event, so a program could not do what the pointer does.

Recommended and written on this page: `open` is followed at any time, on a fold and on `preview`; `onFold` and the preview's binding report a press; and `top` is the first line in view. On a described page the two reports are events, and `top` is a prop with an event of its own.
