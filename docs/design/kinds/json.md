---
kind: view
status: wireframed
wire: json
swift: JSON
page: Data
group: documents
milestone: 5
cells: fallback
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
JSON(text: reply)
  .open(1)

JSON(harbours)
  .open(1)
```

| Prop    | Value                       | Meaning                                                                                                        |
| ------- | --------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `value` | JSON text, or a `JSONValue` | What to show.                                                                                                  |
| `open`  | `Int`                       | How many levels of objects and lists start unfolded: 0, the default, folds every entry of the outermost value. |

The two ways to give the value draw the same rows, in another order:

- **`JSON(text:)`** reads a text such as a server's reply or a file. Its keys stand in the order they were written, a key that an object has twice has both of its rows, and a number is spelled as it was: `1.50` stays `1.50`.
- **`JSON(_:)`** takes a `JSONValue` the program built. That value has no order, so the keys of each object stand in alphabetical order, capitals before small letters, and a number is spelled as Swift prints it.

## Anatomy

Each row, left to right: the gutter, a [guide](tree.md#anatomy) for each level above it, the chevron and a blank, the key, two blanks, and the value.

- **Rows.** The outermost value has no row of its own: its entries are the first level. A value that is not an object or a list is one row without a key. The entries of an object stand as they were written in a JSON text, and in alphabetical order for a `JSONValue`. Every entry has its row, also one whose key its object has already.
- **Key.** In `primary`, without quotes, as wide as the widest key beside it, up to 20 cells, so values line up. A key that needs its quotes, such as one with a blank or an empty one, keeps them. A longer key ends in `…` at the twentieth cell and its row has a chevron: unfolded, the whole key has the first row and the value stands under it. A list's entries have their index instead, from 0, in `secondary` and right-aligned.
- **Value.** A string in `syntax.string` with its quotes, and a number, `true`, `false` and `null` in `syntax.constant`. A `null` is written out like any other value: a missing one is often what the reader is looking for.
- **Whole value.** A value that, written out in full, fits in the room its row has stands there whole with no chevron, since unfolding it would show nothing new. An object or a list must also fit in 60 cells, as a longer one is hard to read on one line; a string has no such limit. Any other has a chevron, so nothing that is cut stays out of reach. A change of width can take a chevron away or bring it back; what was unfolded is remembered.
- **Folded value.** `▸`, then its start on one line, after the number of entries when it is a list: its first keys and values, with the objects and lists inside them as `{…}` and `[…]`. The `…` of a cut is always in the last cell, and a cut never splits a `{…}` or `[…]`: one that has no room left goes, and blanks stand in its place. How it looks is [open](#open-questions).
- **Unfolded value.** `▾`, then the number of entries in parentheses for a list, in `secondary`, and nothing for an object, whose keys are in sight. Its entries follow one level in.
- **Text.** A string too long for its row folds as well. Closed it shows its start; unfolded it stands whole under its key, one level in, wrapped at words and without quotes. A string with line breaks does the same, with the number of its lines in `secondary` before its start, and its breaks kept.
- **Cursor, scrolling.** As on the [tree](tree.md#anatomy)'s page: `▌` and a fill on the row the keys act on, and a scroll mark at the end edge when a height holds fewer rows than there are. The keys go from value to value, not from row to row: an unfolded string is one stop, and the cursor marks its first row, the one with the key.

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
4. r5-r9 c6-c12  Keys -- as wide as `weather`, so the values start at c15
5. r7            Cursor -- `▌` in `accent`, then `selection.fill`; the value is `null`
6. r9 c15-c34    Whole value -- fits its row, so it has no chevron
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
..A...........AAA
..A.A.A..A....A............A........AA
..A.A.A..A....A...........A........A.A
..A.A.A..A....A..........A........A..A
..A.A.A
..A.A.A
..A.A.A
.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
..A.A.A
..A.A.A..........A........A.........A..A
── legend ──
.  default
A  dim
B  reverse
```

### without focus

The cursor stays where it was, in `secondary` on `selection.inactive`. Everything else is the same.

```wireframe 40x5 id=unfocused-40
  │ ▾ 3
  │ │   name     "Skerry Point"
  │ │   weather  "clear"
▌ │ │   lamp     null
  │ │   tide     1.7
```

```text
── chars ──
  │ ▾ 3
  │ │   name     "Skerry Point"
  │ │   weather  "clear"
▌ │ │   lamp     null
  │ │   tide     1.7
── style ──
..A.B.B
..A.A.B.CCCCCCC..DDDDDDDDDDDDDD
..A.A.B.CCCCCCC..DDDDDDD
BEFEFEGEHHHHHHHEEIIIIEEEEEEEEEEEEEEEEEEE
..A.A.B.CCCCCCC..JJJ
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
..A.BBBBBBBB..AAAAAAAAAAACCCCCCCCCCCCCCA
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

## State model

| State       | Owner     | Type          | Reset or clamp rule                                                                                    |
| ----------- | --------- | ------------- | ------------------------------------------------------------------------------------------------------ |
| value, open | Binding   | JSON, `Int`   | owned by the program                                                                                   |
| unfolded    | NodeState | set of values | starts from `open`; a new value keeps those it still has, and a changed `open` starts over             |
| cursor      | NodeState | value         | starts on the first row; goes to the nearest row above that still shows when its own is folded or gone |
| row offset  | NodeState | `Int`         | as the [tree](tree.md#scrolling)'s                                                                     |

- A value that a new value adds starts as `open` says. A list or object that is emptied and filled again stays as it was, and one that was empty from the start fills unfolded where `open` reaches it. (owner to weigh)
- ↑ and PgUp arrive at a value with more rows than the view by its last row, to be read upward with no row skipped; ↓, PgDn, Home and End arrive by its first. Coming from below, its first row, which carries the cursor mark, comes into view only as it is read. (owner to weigh)
- The wheel can leave the cursor out of view, and a value that fits the view counts as out of view once part of it is out of sight. A new height or a new value leaves the rows there; a key, a click or a fold ends that. (owner to weigh)
- A new width that makes an unfolded value stand whole keeps it remembered as unfolded, and a cursor that was inside one goes to it. (owner to weigh)

While the value stays the same, an unfolded value and the one with the cursor are known by their place in the list of all values, not by their path: two entries with the same key have the same path, and the cursor could not get past the first. A path only carries the state over to a new value, where a key that is there twice means its first entry.

## Key table

As on the [tree](tree.md#key-table), with `JSON` as one focus stop. No key sends an event.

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
| →                                               | the cursor on a folded value                                                                            | unfolds it                                                                          | yes      |
| →                                               | the cursor on an unfolded object or list                                                                | goes to its first entry                                                             | yes      |
| →                                               | the cursor on an unfolded string, or a value with no chevron                                            | none                                                                                | no       |
| ←                                               | the cursor on an unfolded value                                                                         | folds it                                                                            | yes      |
| ←                                               | on any other row below the top                                                                          | goes to the value that holds it                                                     | yes      |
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

## Sizing

As wide as it is offered, and as tall as its rows, or as the height it is given.

## Colour

| Part                             | Role                                                                            |
| -------------------------------- | ------------------------------------------------------------------------------- |
| keys                             | `primary`                                                                       |
| strings                          | `syntax.string`                                                                 |
| numbers, `true`, `false`, `null` | `syntax.constant`                                                               |
| braces, brackets, commas, colons | `syntax.punctuation`                                                            |
| chevrons, indices, counts, `…`   | `secondary`                                                                     |
| guides                           | `border`                                                                        |
| cursor                           | `accent` on `selection.fill`; without focus `secondary` on `selection.inactive` |

## Degradation

- ASCII and `NO_COLOR`: drawn above. Text inside the value is not changed by the ASCII set.
- 16 colours: the syntax roles follow [their own rule](../tokens.md#syntax-roles).

## Open questions

- **What a folded value shows** (owner to weigh). Drawn on the five harbours, which differ by name and by lamp.

A, recommended and drawn on this page: the start of the value. It works for any data, needs no rule for which key matters, and at 80 columns shows which harbour has `null` for a lamp without unfolding one.

```wireframe 80x6 id=question-start-80
  ▾ harbours  (5)
  │ ▸ 0  {name: "Gull Quay", weather: "cloudy", lamp: {…}, tide: 3.1, boats:   …
  │ ▸ 1  {name: "Old Mole", weather: "clear", lamp: {…}, tide: 2.4, boats: […]}
  │ ▸ 2  {name: "Fennick", weather: "rain", lamp: {…}, tide: 0.9, boats: []}
  │ ▸ 3  {name: "Skerry Point", weather: "clear", lamp: null, tide: 1.7, boats:…
  │ ▸ 4  {name: "Tarn Landing", weather: "cloudy", lamp: {…}, tide: 2.0, boats:…
```

```text
── chars ──
  ▾ harbours  (5)
  │ ▸ 0  {name: "Gull Quay", weather: "cloudy", lamp: {…}, tide: 3.1, boats:   …
  │ ▸ 1  {name: "Old Mole", weather: "clear", lamp: {…}, tide: 2.4, boats: […]}
  │ ▸ 2  {name: "Fennick", weather: "rain", lamp: {…}, tide: 0.9, boats: []}
  │ ▸ 3  {name: "Skerry Point", weather: "clear", lamp: null, tide: 1.7, boats:…
  │ ▸ 4  {name: "Tarn Landing", weather: "cloudy", lamp: {…}, tide: 2.0, boats:…
── style ──
..A.BBBBBBBB..AAA
..C.A.A..DBBBBD.EEEEEEEEEEED.BBBBBBBD.EEEEEEEED.BBBBD.DADD.BBBBD.FFFD.BBBBBD...A
..C.A.A..DBBBBD.EEEEEEEEEED.BBBBBBBD.EEEEEEED.BBBBD.DADD.BBBBD.FFFD.BBBBBD.DADD
..C.A.A..DBBBBD.EEEEEEEEED.BBBBBBBD.EEEEEED.BBBBD.DADD.BBBBD.FFFD.BBBBBD.DDD
..C.A.A..DBBBBD.EEEEEEEEEEEEEED.BBBBBBBD.EEEEEEED.BBBBD.FFFFD.BBBBD.FFFD.BBBBBDA
..C.A.A..DBBBBD.EEEEEEEEEEEEEED.BBBBBBBD.EEEEEEEED.BBBBD.DADD.BBBBD.FFFD.BBBBBDA
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
D  fg=syntax.punctuation
E  fg=syntax.string
F  fg=syntax.constant
```

At 40 columns the row ends before `lamp`, so there it shows the name only, and the reader has to unfold to find the `null`.

```wireframe 40x6 id=question-start-40
  ▾ harbours  (5)
  │ ▸ 0  {name: "Gull Quay", weather: "…
  │ ▸ 1  {name: "Old Mole", weather: "c…
  │ ▸ 2  {name: "Fennick", weather: "ra…
  │ ▸ 3  {name: "Skerry Point", weather…
  │ ▸ 4  {name: "Tarn Landing", weather…
```

B: a count only. The calmest, and the same at every width, but the reader must unfold each harbour to learn which it is.

```wireframe 80x6 id=question-count-80
  ▾ harbours  (5)
  │ ▸ 0  5 keys
  │ ▸ 1  5 keys
  │ ▸ 2  5 keys
  │ ▸ 3  5 keys
  │ ▸ 4  5 keys
```

```text
── chars ──
  ▾ harbours  (5)
  │ ▸ 0  5 keys
  │ ▸ 1  5 keys
  │ ▸ 2  5 keys
  │ ▸ 3  5 keys
  │ ▸ 4  5 keys
── style ──
..A.BBBBBBBB..AAA
..C.A.A..AAAAAA
..C.A.A..AAAAAA
..C.A.A..AAAAAA
..C.A.A..AAAAAA
..C.A.A..AAAAAA
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
```

C: the value of its `name`, `title` or `id`, as the demo's picture draws it, and a count where there is none. The easiest to read for lists of named things. It is a guess at what the data means, though: a value whose `name` is not a name would be shown by it, and the row no longer says that the text is one key's value.

```wireframe 80x6 id=question-name-80
  ▾ harbours  (5)
  │ ▸ 0  Gull Quay
  │ ▸ 1  Old Mole
  │ ▸ 2  Fennick
  │ ▸ 3  Skerry Point
  │ ▸ 4  Tarn Landing
```

```text
── chars ──
  ▾ harbours  (5)
  │ ▸ 0  Gull Quay
  │ ▸ 1  Old Mole
  │ ▸ 2  Fennick
  │ ▸ 3  Skerry Point
  │ ▸ 4  Tarn Landing
── style ──
..A.BBBBBBBB..AAA
..C.A.A..BBBBBBBBB
..C.A.A..BBBBBBBB
..C.A.A..BBBBBBB
..C.A.A..BBBBBBBBBBBB
..C.A.A..BBBBBBBBBBBB
── legend ──
.  default
A  fg=secondary
B  fg=primary
C  fg=border
```

- **A text that is not JSON.** Reading says where it stopped being JSON, by line and column, and whether the text only ended too early, as a reply does that is still coming in. What `JSON` draws then is not decided.
