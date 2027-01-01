---
kind: view
status: implemented
wire: json
swift: JSON
page: Data
group: documents
milestone: 5
cells: drawn
described: true
props:
- open
- value
---

# JSON

A JSON value as rows that fold. It answers what is in the data and where, so a folded value still shows what it holds and an unfolded one lines its keys up. It is a [tree](tree.md) whose rows come from the value, and it moves, folds and scrolls as a tree does.

The program owns the value. `JSON` keeps which rows are unfolded and where its cursor is, and sends no events: a program that wants to act on a row draws a `Tree`.

TSP reference: `elements/data.md#json`.

## API direction

```swift
JSON(text: reply).expanded(depth: 1)

JSON(harbours).expanded(depth: 1)  // a `JSONValue`, for a host (`@_spi(Kinds)`)
```

| Prop      | Value                       | Meaning                                                                                                        |
| --------- | --------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `value`   | JSON text, or a `JSONValue` | What to show.                                                                                                  |
| `open`    | `Int`                       | How many levels of objects and lists start unfolded: 0, the default, folds every entry of the outermost value. |
| `partial` | `Bool`                      | Whether more of the text is coming.                                                                            |

The two ways to give the value draw the same rows, in another order:

- **`JSON(text:)`** reads a text such as a server's reply or a file. Its keys stand in the order they were written, a key that an object has twice has both of its rows, and a number is spelled as it was: `1.50` stays `1.50`.
- **`JSON(_:)`** takes a `JSONValue` the program built. That value has no order, so the keys of each object stand in alphabetical order, capitals before small letters, and a number is spelled as Swift prints it.

## Anatomy

Each row, left to right: the gutter, a [guide](tree.md#anatomy) for each level above it, the chevron and a blank, the key, two blanks, and the value.

- **Rows.** The outermost value has no row of its own: its entries are the first level. A value that is not an object or a list is one row without a key. The entries of an object stand as they were written in a JSON text, and in alphabetical order for a `JSONValue`. Every entry has its row, also one whose key its object has already.
- **Key.** In `primary`, without quotes, as wide as the widest key beside it, up to 20 cells, so values line up. A key that needs its quotes, such as one with a blank or an empty one, keeps them. A longer key ends in `…` at the twentieth cell and its row has a chevron: unfolded, the key has the first row and, where that row cannot hold it, is wrapped onto the rows under it, above the value. A list's entries have their index instead, from 0, in `secondary` and right-aligned.
- **Value.** A string in `syntax.string` with its quotes, and a number, `true`, `false` and `null` in `syntax.constant`. A `null` is written out like any other value: a missing one is often what the reader is looking for.
- **Whole value.** A value that, written out in full, fits in the room its row has stands there whole with no chevron, since unfolding it would show nothing new. An object or a list must also fit in 60 cells, as a longer one is hard to read on one line; a string has no such limit. Any other has a chevron, so what is cut can be unfolded, except where the levels above a value already fill the width: each indents it by 2 cells, and nothing scrolls sideways. A change of width can take a chevron away or bring it back; what was unfolded is remembered.
- **Folded value.** `▸`, then its start on one line, after the number of entries when it is a list: its first keys and values, with the objects and lists inside them as `{…}` and `[…]`. The `…` of a cut is always in the last cell, and a cut never splits a `{…}` or `[…]`: one that has no room left goes, and blanks stand in its place. The start shows for any data, with no rule for which key matters (owner decision, 2026-12-25). The address of a link may hold bidirectional controls, which are escaped only in what is drawn as a value. A Persian or Hebrew value that holds direction marks shows them as escapes.
- **Unfolded value.** `▾`, then the number of entries in parentheses for a list, in `secondary`, and nothing for an object, whose keys are in sight. Its entries follow one level in.
- **Text.** A string too long for its row folds as well. Closed it shows its start; unfolded it stands whole under its key, one level in, wrapped at words and without quotes, with every character a terminal obeys, a control, a bidirectional control, or U+2028 or U+2029, written as its escape, a tab and a line break apart. A string with line breaks does the same, with the number of its lines in `secondary` before its start, and its breaks kept.
- **Cursor, scrolling.** As on the [tree](tree.md#anatomy)'s page: `▌` and a fill on the row the keys act on, and a scroll mark at the end edge when a height holds fewer rows than there are. The keys go from value to value, not from row to row: an unfolded string is one stop, and the cursor marks its first row, the one with the key.
- **Not JSON.** A text that is not JSON has no tree. It draws what is wrong and where, then a blank row, then the text itself with its line numbers and the wrong line marked: see [not JSON](#not-json). A text of nothing but blanks draws nothing and takes no key, as nothing has been written yet, so nothing is wrong with it (owner to weigh).
- **Arriving.** `partial()` says that more of the text of `JSON(text:)` is coming, and `partial(false)`, or leaving it out, that it is complete. A text that is not JSON yet is shown with no word of a mistake: see [partial](#partial). On a `JSONValue` it does nothing. Copying a `JSON` made from a value gives indented JSON with its keys sorted, and one made from a text gives the text as written. The name is not `streaming`, which would promise more than the view does.

## States

### a lamp that is null

`harbours.json`, unfolded down to the harbour that stops the program. The tree has focus and its cursor is on `lamp`. Its height is ten rows and there are eleven, so the scroll mark shows that the last harbour is below.

```wireframe 80x10 id=harbours-80
  ▾ harbours  (5)                                                              █
  │ ▸ 0  {name: "Gull Quay", weather: "cloudy", lamp: {…}, tide: 3.1, boats: … █
  │ ▸ 1  {name: "Old Mole", weather: "clear", lamp: {…}, tide: 2.4, boats:   … █
  │ ▸ 2  {name: "Fennick", weather: "rain", lamp: {…}, tide: 0.9, boats: []}   █
  │ ▾ 3                                                                        █
  │ │   name     "Skerry Point"                                                █
  │ │   weather  "clear"                                                       █
▌ │ │   lamp     null                                                          █
  │ │   tide     1.7                                                           █
  │ │   boats    ["Petrel", "Fulmar"]                                          │
```

```text
── chars ──
  ▾ harbours  (5)                                                              █
  │ ▸ 0  {name: "Gull Quay", weather: "cloudy", lamp: {…}, tide: 3.1, boats: … █
  │ ▸ 1  {name: "Old Mole", weather: "clear", lamp: {…}, tide: 2.4, boats:   … █
  │ ▸ 2  {name: "Fennick", weather: "rain", lamp: {…}, tide: 0.9, boats: []}   █
  │ ▾ 3                                                                        █
  │ │   name     "Skerry Point"                                                █
  │ │   weather  "clear"                                                       █
▌ │ │   lamp     null                                                          █
  │ │   tide     1.7                                                           █
  │ │   boats    ["Petrel", "Fulmar"]                                          │
── style ──
..A.BBBBBBBB..AAA..............................................................C
..D.A.A..EBBBBE.FFFFFFFFFFFE.BBBBBBBE.FFFFFFFFE.BBBBE.EAEE.BBBBE.GGGE.BBBBBE.A.C
..D.A.A..EBBBBE.FFFFFFFFFFE.BBBBBBBE.FFFFFFFE.BBBBE.EAEE.BBBBE.GGGE.BBBBBE...A.C
..D.A.A..EBBBBE.FFFFFFFFFE.BBBBBBBE.FFFFFFE.BBBBE.EAEE.BBBBE.GGGE.BBBBBE.EEE...C
..D.A.A........................................................................C
..D.D.A.BBBBBBB..FFFFFFFFFFFFFF................................................C
..D.D.A.BBBBBBB..FFFFFFF.......................................................C
CHIHIHJHKKKKKKKHHLLLLHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHC
..D.D.A.BBBBBBB..GGG...........................................................C
..D.D.A.BBBBBBB..EFFFFFFFFE.FFFFFFFFE..........................................D
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=accent
D  fg=border
E  fg=syntax.punctuation
F  fg=syntax.string
G  fg=syntax.constant
H  bg=selection.fill -- the cursor's row
I  fg=border bg=selection.fill
J  fg=secondary bg=selection.fill
K  fg=primary bg=selection.fill
L  fg=syntax.constant bg=selection.fill
```

```text
Callouts (80x10, 0-based):
1. r0            Unfolded list -- `▾`, the key, and 5 entries
2. r1-r3         Folded values -- `▸`, the index, and the start of each harbour
3. r4            Unfolded object -- its keys are below it
4. r5-r9 c8-c14  Keys -- as wide as `weather`, so the values start at c17
5. r7            Cursor -- `▌` in `accent`, then `selection.fill`; the value is `null`
6. r9 c17-c36    Whole value -- fits its row, so it has no chevron
7. r0-r9 c79     Scroll mark -- `█` in `accent` on `│` in `border`
```

```wireframe 40x10 id=harbours-40
  ▾ harbours  (5)                      █
  │ ▸ 0  {name: "Gull Quay", weather:… █
  │ ▸ 1  {name: "Old Mole", weather: … █
  │ ▸ 2  {name: "Fennick", weather: "… █
  │ ▾ 3                                █
  │ │   name     "Skerry Point"        █
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   █
  │ │   boats    ["Petrel", "Fulmar"]  │
```

```text
── chars ──
  ▾ harbours  (5)                      █
  │ ▸ 0  {name: "Gull Quay", weather:… █
  │ ▸ 1  {name: "Old Mole", weather: … █
  │ ▸ 2  {name: "Fennick", weather: "… █
  │ ▾ 3                                █
  │ │   name     "Skerry Point"        █
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   █
  │ │   boats    ["Petrel", "Fulmar"]  │
── style ──
..A.BBBBBBBB..AAA......................C
..D.A.A..EBBBBE.FFFFFFFFFFFE.BBBBBBBEA.C
..D.A.A..EBBBBE.FFFFFFFFFFE.BBBBBBBE.A.C
..D.A.A..EBBBBE.FFFFFFFFFE.BBBBBBBE.FA.C
..D.A.A................................C
..D.D.A.BBBBBBB..FFFFFFFFFFFFFF........C
..D.D.A.BBBBBBB..FFFFFFF...............C
CGHGHGIGJJJJJJJGGKKKKGGGGGGGGGGGGGGGGGGC
..D.D.A.BBBBBBB..LLL...................C
..D.D.A.BBBBBBB..EFFFFFFFFE.FFFFFFFFE..D
── legend ──
.  default
A  fg=secondary -- chevrons, indices, counts, cut marks
B  fg=primary
C  fg=accent
D  fg=border
E  fg=syntax.punctuation
F  fg=syntax.string
G  bg=selection.fill
H  fg=border bg=selection.fill
I  fg=secondary bg=selection.fill
J  fg=primary bg=selection.fill
K  fg=syntax.constant bg=selection.fill
L  fg=syntax.constant
```

```text
Callouts (40x10, 0-based):
1. r1-r3 c37  Cut -- a folded value ends in `…` at the edge; unfolding it shows the rest
```

```wireframe 40x10 id=harbours-ascii-40
  - harbours  (5)                      #
  | + 0  {name: "Gull Quay", weather:~ #
  | + 1  {name: "Old Mole", weather: ~ #
  | + 2  {name: "Fennick", weather: "~ #
  | - 3                                #
  | |   name     "Skerry Point"        #
  | |   weather  "clear"               #
> | |   lamp     null                  #
  | |   tide     1.7                   #
  | |   boats    ["Petrel", "Fulmar"]  |
```

```text
Callouts (40x10, 0-based):
1. r0, r4 c2, c4  ASCII chevrons -- `-` unfolded, `+` folded
2. r7 c0          ASCII cursor -- `>`
3. r0-r9 c39      ASCII scroll mark -- `#` on `|`
```

Without colour the cursor's row is in reverse video after its bar.

```wireframe 40x10 id=harbours-mono-40
  ▾ harbours  (5)                      █
  │ ▸ 0  {name: "Gull Quay", weather:… █
  │ ▸ 1  {name: "Old Mole", weather: … █
  │ ▸ 2  {name: "Fennick", weather: "… █
  │ ▾ 3                                █
  │ │   name     "Skerry Point"        █
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   █
  │ │   boats    ["Petrel", "Fulmar"]  │
```

```text
── chars ──
  ▾ harbours  (5)                      █
  │ ▸ 0  {name: "Gull Quay", weather:… █
  │ ▸ 1  {name: "Old Mole", weather: … █
  │ ▸ 2  {name: "Fennick", weather: "… █
  │ ▾ 3                                █
  │ │   name     "Skerry Point"        █
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   █
  │ │   boats    ["Petrel", "Fulmar"]  │
── style ──
..A...........AAA......................B
..A.A.A..A....A............A........AA.B
..A.A.A..A....A...........A........A.A.B
..A.A.A..A....A..........A........A..A.B
..A.A.A................................B
..A.A.A................................B
..A.A.A................................B
BCDCDCDCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCB
..A.A.A................................B
..A.A.A..........A........A.........A..A
── legend ──
.  default
A  dim
B  bold -- the cursor's bar and the scroll thumb
C  reverse -- the cursor's row
D  dim reverse -- guides on the cursor's row
```

### without focus

The cursor stays where it was, in `secondary` on `selection.inactive`. Everything else is the same.

```wireframe 40x5 id=unfocused-40
  │ ▾ 3                                │
  │ │   name     "Skerry Point"        │
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   │
```

```text
── chars ──
  │ ▾ 3                                │
  │ │   name     "Skerry Point"        │
  │ │   weather  "clear"               █
▌ │ │   lamp     null                  █
  │ │   tide     1.7                   │
── style ──
..A.B.B................................A
..A.A.B.CCCCCCC..DDDDDDDDDDDDDD........A
..A.A.B.CCCCCCC..DDDDDDD...............K
BEFEFEGEHHHHHHHEEIIIIEEEEEEEEEEEEEEEEEEK
..A.A.B.CCCCCCC..JJJ...................A
── legend ──
.  default
A  fg=border
B  fg=secondary
C  fg=primary
D  fg=syntax.string
E  bg=selection.inactive -- the cursor's row
F  fg=border bg=selection.inactive
G  fg=secondary bg=selection.inactive
H  fg=primary bg=selection.inactive
I  fg=syntax.constant bg=selection.inactive
J  fg=syntax.constant
K  fg=accent
```

### folded

What `open` at 0 gives: only the entries of the outermost value.

```wireframe 80x3 id=folded-80
▌   exercise  "Harbour Lights"
  ▸ harbours  (5)  [{…}, {…}, {…}, {…}, {…}]
    due       "2026-11-20"
```

```text
Callouts (80x3, 0-based):
1. r1  Folded list -- the number of its entries, then its start
```

### long text

Two strings that do not fit at 40 columns. Folded, each shows its start.

```wireframe 40x3 id=text-40
    exercise  "Harbour Lights"
▌ ▸ brief     "One harbour has no lamp.…
  ▸ printed   (3 lines)  "Reading harbo…
```

```text
── chars ──
    exercise  "Harbour Lights"
▌ ▸ brief     "One harbour has no lamp.…
  ▸ printed   (3 lines)  "Reading harbo…
── style ──
..A.BBBBBBBB..CCCCCCCCCCCCCCCC
DEFEGGGGGGGGEEHHHHHHHHHHHHHHHHHHHHHHHHHF
..A.BBBBBBBB..AAAAAAAAA..CCCCCCCCCCCCCCA
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=syntax.string
D  fg=accent
E  bg=selection.fill -- the cursor's row
F  fg=secondary bg=selection.fill
G  fg=primary bg=selection.fill
H  fg=syntax.string bg=selection.fill
```

```text
Callouts (40x3, 0-based):
1. r1          Long string -- `▸`, and `…` in the last cell
2. r2 c14-c22  Lines -- how many the string has, before its start
```

Enter unfolds the one with the cursor; here both are open. Down goes from `brief` to `printed`, over the rows between.

```wireframe 40x8 id=text-open-40
    exercise  "Harbour Lights"
▌ ▾ brief
  │   One harbour has no lamp. Your
  │   program should still draw it.
  ▾ printed   (3 lines)
  │   Reading harbours.json: 5 harbours
  │   ✓ Gull Quay
  │   ✗ Skerry Point
```

```text
── chars ──
    exercise  "Harbour Lights"
▌ ▾ brief
  │   One harbour has no lamp. Your
  │   program should still draw it.
  ▾ printed   (3 lines)
  │   Reading harbours.json: 5 harbours
  │   ✓ Gull Quay
  │   ✗ Skerry Point
── style ──
..A.BBBBBBBB..CCCCCCCCCCCCCCCC
DEFEGGGGGGGGEEEEEEEEEEEEEEEEEEEEEEEEEEEE
..H...CCCCCCCCCCCCCCCCCCCCCCCCCCCCC
..H...CCCCCCCCCCCCCCCCCCCCCCCCCCCCC
..A.BBBBBBBB..AAAAAAAAA
..H...CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
..H...CCCCCCCCCCC
..H...CCCCCCCCCCCCCC
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=syntax.string
D  fg=accent
E  bg=selection.fill -- the cursor's row
F  fg=secondary bg=selection.fill
G  fg=primary bg=selection.fill
H  fg=border
```

```text
Callouts (40x8, 0-based):
1. r1     Cursor -- on the row with the key
2. r2-r3  Long string -- whole, wrapped at words, without quotes
3. r5-r7  String with line breaks -- a row for each of its lines
```

### empty

An object without keys is `{}` on one row, and a list without entries `[]`. The row takes the cursor. A `JSON` that was given no value draws `null`.

```wireframe 40x1 id=empty-40
▌   {}
```

```text
── chars ──
▌   {}
── style ──
ABCBDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
── legend ──
A  fg=accent
B  bg=selection.fill -- the cursor's row
C  fg=secondary bg=selection.fill
D  fg=syntax.punctuation bg=selection.fill
```

### not JSON

The text of one harbour, with a comma missing after its tide. The comma belongs after `1.8`, where a person types it, so line 3 is marked and column 14 named, though reading stopped at the next key: its number takes the error tone and `│` becomes `▌`, as a [mark](code.md#anatomy) does in `Code`. The sign before the message and the mark in the gutter say without colour what the colour says.

```wireframe 80x7 id=invalid-80
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
```

```text
── chars ──
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

B.C.D
B.C...DDDDDDD.DDDDDDD.DDDDDDD
A.A...DDDDDDD.DDD
B.C...DDDDDDD.DDDD
B.C.D
── legend ──
.  default
A  fg=error
B  fg=secondary
C  fg=border
D  fg=syntax.plain
```

```text
Callouts (80x7, 0-based):
1. r0     Message -- the error tone's sign, then the line, the column and the reason
2. r2-r6  The text, as `Code` draws a numbered `json` block
3. r4     Wrong line -- the number and `▌` in `error`
```

At 40 columns it is the same, cell for cell.

```wireframe 40x7 id=invalid-40
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
```

```text
── chars ──
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

B.C.D
B.C...DDDDDDD.DDDDDDD.DDDDDDD
A.A...DDDDDDD.DDD
B.C...DDDDDDD.DDDD
B.C.D
── legend ──
.  default
A  fg=error
B  fg=secondary
C  fg=border
D  fg=syntax.plain
```

The text scrolls as `Code` does where it has more lines than rows, and then takes the focus, with the keys of [`Code`'s table](code.md#key-table). Where it has less height than its lines, it starts with the wrong line in view, in the middle of its rows, and keeps it there as rows are added or taken away, until a person moves the lines or opens a fold. While a text only adds to its end, also between being partial and complete, a person who did so stays on the same rows; a text that differs otherwise brings its mistake into view. A text that was [seen arriving](#partial) keeps its rows while the wrong line is among them. In a view that gives the text all of its height, such as a `ScrollView`, it starts at its top. A column past the edge of a long line is brought into view sideways. `Code` draws only the first 4,096 bytes of a line, so a line whose mistake lies near that limit or past it is cut to the stretch around the mistake, between whole characters, with `…` (`...` in ASCII) at each end that is cut. The message keeps the column of the whole line, and copying gives the whole text.

```wireframe 40x5 id=invalid-short-40
✘ Line 3, column 14: a comma is missing

2 │   "name": "Skerry Point",          ┃
3 ▌   "tide": 1.8                      █
4 │   "lamp": null                     ┃
```

```text
── chars ──
✘ Line 3, column 14: a comma is missing

2 │   "name": "Skerry Point",          ┃
3 ▌   "tide": 1.8                      █
4 │   "lamp": null                     ┃
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA

B.C...DDDDDDD.DDDDDDD.DDDDDDD..........E
A.A...DDDDDDD.DDD......................F
B.C...DDDDDDD.DDDD.....................E
── legend ──
.  default
A  fg=error
B  fg=secondary
C  fg=border
D  fg=syntax.plain
E  fg=focus bold
F  fg=accent
```

```text
Callouts (40x5, 0-based):
1. r2-r4      Lines 2 to 4, the wrong one in the middle
2. r2-r4 c31  Scroll bar -- the lines above are out of sight
```

In ASCII the sign is `[!!]` and the mark `>`. A message too long for its row is wrapped beside the sign.

```wireframe 40x8 id=invalid-ascii-40
[!!] Line 3, column 14: a comma is
     missing

1 | {
2 |   "name": "Skerry Point",
3 >   "tide": 1.8
4 |   "lamp": null
5 | }
```

```text
── chars ──
[!!] Line 3, column 14: a comma is
     missing

1 | {
2 |   "name": "Skerry Point",
3 >   "tide": 1.8
4 |   "lamp": null
5 | }
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
.....AAAAAAA

B.C.D
B.C...DDDDDDD.DDDDDDD.DDDDDDD
A.A...DDDDDDD.DDD
B.C...DDDDDDD.DDDD
B.C.D
── legend ──
.  default
A  fg=error
B  fg=secondary
C  fg=border
D  fg=syntax.plain
```

Without colour the line number of the wrong line is bold and the others dim.

```wireframe 40x7 id=invalid-mono-40
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
```

```text
── chars ──
✘ Line 3, column 14: a comma is missing

1 │ {
2 │   "name": "Skerry Point",
3 ▌   "tide": 1.8
4 │   "lamp": null
5 │ }
── style ──


A.A
A.A
B.B
A.A
A.A
── legend ──
.  default
A  dim
B  bold
```

The column counts characters from 1. What is missing, a comma, a colon, a value or a closing bracket, is placed after the last character written before the place where reading stopped, which can be lines above it. So is a mistake that only the end of the text shows. A closing bracket that does not match is marked where it stands. The words are those of the program's [`Wording`](../guide.md#words-of-the-library), in `words.json`. The message is `mistake`, a function of the line, the column and the reason, and it reads `Line 3, column 14: a comma is missing`.

| Word              | English                  | The text has                                         |
| ----------------- | ------------------------ | ---------------------------------------------------- |
| `commaMissing`    | a comma is missing       | two values with nothing between them                 |
| `commaExtra`      | a comma too many         | a comma with no value after it, or two of them       |
| `colonMissing`    | a colon is missing       | a key with no colon after it                         |
| `quoteMissing`    | a quote is missing       | a string or a key without one of its quotes          |
| `valueMissing`    | a value is missing       | a colon with no value after it                       |
| `bracketMismatch` | a bracket does not match | a closing bracket that matches nothing               |
| `unclosed`        | a bracket is not closed  | an object or a list without its closing bracket      |
| `textAfterEnd`    | text after the end       | more after the outermost value                       |
| `notAValue`       | not a value              | what is no string, number, `true`, `false` or `null` |
| `tooDeep`         | nested too deeply        | more levels than are read                            |
| `unexpected`      | something unexpected     | anything else                                        |

### partial

The start of a reply about a harbour, with more of it coming. It is the text as [`Code`](code.md) draws it, numbered: nothing is marked, no message stands, and no row is kept empty for one. The mistake a text has may be one that more text cannot mend, and it waits all the same, as only the program knows that no more is coming. When the text parses, whether or not it is complete, its tree takes the place of the lines.

```wireframe 80x4 id=partial-80
1 │ {
2 │   "name": "Skerry Point",
3 │   "tide": 1.8,
4 │   "lamp": {"colour": "gre
```

At 40 columns it is the same, cell for cell.

```wireframe 40x4 id=partial-40
1 │ {
2 │   "name": "Skerry Point",
3 │   "tide": 1.8,
4 │   "lamp": {"colour": "gre
```

In ASCII only the rule by the numbers differs.

```wireframe 40x4 id=partial-ascii-40
1 | {
2 |   "name": "Skerry Point",
3 |   "tide": 1.8,
4 |   "lamp": {"colour": "gre
```

When the program says the text is complete and it still does not parse, the message comes under the lines, a blank row between, so that the words push no line down. The wrong line is marked. Where it is in the rows left over the message, no line moves up or down; where it is not, it is brought into view, unless a person has moved the lines. A column past the edge of that line is brought into view sideways, again unless a person has moved the lines. In a view too low for the lines, the blank row and the message, the blank row goes first and then the lines: a view one row high shows the message. In a view that gives the text all of its height, such as a `ScrollView`, the message stands under the last line and can be off the screen (owner to weigh). A text shown so, and one that goes on from it, keep the message under them; a text that differs otherwise, given whole, has it above, as [not JSON](#not-json) draws it. While a partial text only grows, a person who scrolled stays where they are.

## State model

| State         | Owner     | Type          | Reset or clamp rule                                                                                    |
| ------------- | --------- | ------------- | ------------------------------------------------------------------------------------------------------ |
| value, open   | Binding   | JSON, `Int`   | owned by the program                                                                                   |
| unfolded      | NodeState | set of values | starts from `open`; a new value keeps those it still has, and a changed `open` starts over             |
| cursor        | NodeState | value         | starts on the first row; goes to the nearest row above that still shows when its own is folded or gone |
| row offset    | NodeState | `Int`         | as the [tree](tree.md#scrolling)'s                                                                     |
| seen arriving | NodeState | `Bool`        | set by a partial text; kept while later texts go on from it                                            |

- A value that a new value adds starts as `open` says. A list or object that is emptied and filled again stays as it was, and one that was empty from the start fills unfolded where `open` reaches it. (owner to weigh)
- ↑ and PgUp arrive at a value with more rows than the view by its last row, to be read upward with no row skipped; ↓, PgDn, Home and End arrive by its first. Coming from below, its first row, which carries the cursor mark, comes into view only as it is read. (owner to weigh)
- The wheel can leave the cursor out of view, and a value that fits the view counts as out of view once part of it is out of sight. A new height or a new value leaves the rows there; a key, a click or a fold ends that. (owner to weigh)
- A new width that makes an unfolded value stand whole keeps it remembered as unfolded, and a cursor that was inside one goes to it. (owner to weigh)

A text that is not JSON has no rows of its own. The unfolded values and the cursor wait for the next text that is, so a reply that arrives in pieces keeps its folds. The text of a mistake is a `Code` with a state of its own.

While the value stays the same, an unfolded value and the one with the cursor are known by their place in the list of all values, not by their path: two entries with the same key have the same path, and the cursor could not get past the first. A path only carries the state over to a new value, where a key that is there twice means its first entry.

## Key table

As on the [tree](tree.md#key-table), with `JSON` as one focus stop. No key sends an event. A text that is not JSON takes the keys of [`Code`'s table](code.md#key-table) instead, and only where it scrolls. In a scroll view, the rows in view are those on screen. There PgDn and PgUp go to the scroll view where the view's own move would pass rows never shown: while the cursor's value has rows off screen that way, and on a PgUp to a value that starts more than a screen further up. `JSON` has no key to copy.

| Key                                             | Precondition                                                                                            | Effect                                                                              | Consumed |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- | -------- |
| ↓, ↑, `j`, `k`                                  | the cursor on a value with more rows than the view, some of them in view and some out of sight that way | moves the rows one; the cursor stays                                                | yes      |
| ↑, `k`                                          | the value above has more rows than the view                                                             | moves the cursor to it, its last row in view, to be read upward                     | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`             | a value that way                                                                                        | moves the cursor to it                                                              | yes      |
| Home, `g`                                       | the cursor on the first value, its first row out of sight                                               | the rows scroll to it                                                               | yes      |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`, PgDn, PgUp | no value that way, the cursor in view                                                                   | none; goes to the views around it                                                   | no       |
| ↓, ↑, `j`, `k`, Home, End, `g`, `G`, PgDn, PgUp | no value that way, the cursor out of view                                                               | the rows scroll back to the cursor                                                  | yes      |
| PgDn, PgUp                                      | the cursor on a value with more rows than the view, some of them in view and some out of sight that way | moves the rows, a view of rows less one at most; the cursor stays                   | yes      |
| PgDn, PgUp                                      | some row out of sight, a value that way                                                                 | moves the cursor a view of rows less one, and the rows as many while it was in view | yes      |
| PgUp                                            | the value it comes to has more rows than the view                                                       | its last row is in view, to be read upward                                          | yes      |
| →, `l`                                          | the cursor on a folded value                                                                            | unfolds it                                                                          | yes      |
| →, `l`                                          | the cursor on an unfolded object or list                                                                | goes to its first entry                                                             | yes      |
| →, `l`                                          | the cursor on an unfolded string, or a value with no chevron                                            | none                                                                                | no       |
| ←, `h`                                          | the cursor on an unfolded value                                                                         | folds it                                                                            | yes      |
| ←, `h`                                          | on any other row below the top                                                                          | goes to the value that holds it                                                     | yes      |
| Enter, Space                                    | the cursor on a row with a chevron                                                                      | folds or unfolds it                                                                 | yes      |
| Enter, Space                                    | the cursor on any other row                                                                             | none                                                                                | no       |

## Mouse table

| Event                | Region  | Precondition                 | Effect                                                    | Consumed |
| -------------------- | ------- | ---------------------------- | --------------------------------------------------------- | -------- |
| click                | Chevron | always                       | takes the focus, brings the cursor, then folds or unfolds | yes      |
| click                | Row     | always                       | takes the focus and brings the cursor                     | yes      |
| double-click         | Row     | the row has a chevron        | folds or unfolds                                          | yes      |
| wheel-down, wheel-up | Row     | a row out of sight that way  | moves the rows three; the cursor stays                    | yes      |
| wheel-down, wheel-up | Row     | no row out of sight that way | none; goes to the view around it                          | no       |
| move                 | Row     | always                       | the `hover` fill behind the row                           | no       |

A program that sets [`.firstPress`](../guide.md#activating-a-row) folds with one press on the row, as on a tree.

A key or a paste takes the hover away until the pointer next moves, presses, drags or turns its wheel ([Hover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#hover)), so the cursor row is then the only one filled.

## Sizing

As wide as it is offered, and as tall as its rows, or as the height it is given.

## Colour

| Part                                 | Role                                                                            |
| ------------------------------------ | ------------------------------------------------------------------------------- |
| keys                                 | `primary`                                                                       |
| strings                              | `syntax.string`                                                                 |
| numbers, `true`, `false`, `null`     | `syntax.constant`                                                               |
| braces, brackets, commas, colons     | `syntax.punctuation`                                                            |
| chevrons, indices, counts, `…`       | `secondary`                                                                     |
| guides                               | `border`                                                                        |
| cursor                               | `accent` on `selection.fill`; without focus `secondary` on `selection.inactive` |
| a mistake: sign, message, wrong line | `error`; the rest of the text as `Code` draws it                                |

## Degradation

A terminal that draws JSON itself is sent the parsed value, so the order of keys, repeated keys and the spelling of numbers are kept only where Tessera draws.

- ASCII and `NO_COLOR`: drawn above. Text inside the value is not changed by the ASCII set.
- 16 colours: the syntax roles follow [their own rule](../tokens.md#syntax-roles).

## Requirements

- `the first mistake has a reason, a line and a column` -- not JSON, words
- `the reader finds a mistake in exactly the texts that are not JSON` -- not JSON
- `a reply arriving in pieces shows no mistake and ends as its tree` -- partial, partial-80
- `a reply that ends broken names the mistake under text that does not move` -- partial
- `a text that ends broken brings the mistake into view` -- partial
- `a person who scrolled stays put while the text grows and when it ends` -- partial
- `no line moves at the end when the wrong line is in view` -- partial
- `a person who scrolled stays put when the mistake is far along a long line` -- partial
- `complete, partial and complete again keeps a reader's place` -- partial
- `a view too low for both shows the mistake` -- partial
- `a value in between forgets that the text was seen arriving` -- partial
- `a value is drawn the same whether partial or not` -- partial
- `the message stands over the text with the wrong line marked` -- not JSON, invalid-40
- `in ASCII the mark and the line still say where` -- Degradation, invalid-ascii-40
- `a long text starts with the wrong line in view and scrolls` -- not JSON, invalid-short-40
- `a mistake far along a long line is brought into view sideways` -- not JSON
- `a text turns valid and back while it is shown` -- not JSON
- `a mistake past the bytes a line shows is cut out of its line` -- not JSON
- `a mistake at the end of a long line is in view with the cut before it marked` -- not JSON
- `a long line is cut between whole characters` -- not JSON
- `the letter keys move the text as the arrows do` -- not JSON, key table
- `the wrong line stays in view as rows are taken away until a person scrolls` -- not JSON
- `a text of blanks draws nothing and takes no key` -- Anatomy, Not JSON
- `a text that is not JSON shows no rows and the next one keeps the folds` -- State model
