---
kind: view
status: implemented
wire: ansi
swift: ANSIText
page: Text
group: documents
milestone: 5
cells: drawn
described: true
props:
- cols
- follow
- preview
- text
---

# ANSIText

What a program printed, with the colours it printed it in. The text is another program's, so `ANSIText` changes nothing in it: it reads the escape sequences, breaks lines where a terminal would, and adds no frame or fill that could be taken for output.

The program that shows it owns the text and sends it again as it grows. `ANSIText` takes no focus, unless a key has something to do in it: a [preview](#preview) to open or fold, or a height with [output out of sight](#in-a-height), which it scrolls by the keys of a [ScrollView](scroll.md). It is not a terminal to type in.

TSP reference: `elements/text.md#ansi`.

## API direction

```swift
ANSIText(run.output)
  .follow()
  .preview(lines: 4)
```

| Prop      | Value              | Meaning                                                                                                                                                                                                     |
| --------- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `text`    | `String`           | The output with its escape sequences. Text added at the end is read from there, not from the top.                                                                                                           |
| `cols`    | `Int`              | The widest a line may be, for output made for a certain width. The width given still counts.                                                                                                                |
| `preview` | `lines: N`, `open` | Only N lines of the output until the reader or the program opens the rest, as in [Code](code.md#overflow-footer); `onPreview` reports a press. Both `open` and `onPreview` are [proposed](#open-questions). |
| `follow`  | `Bool`             | The end is what matters: a preview shows the last lines, and a bounded height stays at the end.                                                                                                             |

A `max` height makes the output scroll inside it, as on any kind.

## Anatomy

- **Output.** The program's characters, in `primary` where it set no colour. Its 16 colours are the terminal's own, so green is the same green as in the shell; other colours are drawn at the [depth](../tokens.md#degradation-ladder) the terminal has. Bold, italic, underline and the other attributes are kept.
- **Links.** An OSC 8 link is passed on, and the terminal opens it.
- **One line written over.** After a carriage return the line is written again from its start, and a backspace goes back one cell, so a progress line is one row that changes. Erasing in the line is kept too: `CSI K` and `CSI 0 K` clear from there to the line's end, `CSI 1 K` from its start up to there, and `CSI 2 K` all of it, so a shorter line leaves nothing of a longer one behind. `CSI J` clears to the line's end too, since nothing is below the line being written, and `CSI n X` blanks the next n cells.
- **Moves along the line.** `CSI n G` goes to column n, `CSI n C` goes n cells right and `CSI n D` n cells left. A move to the right ends at column 500, so that a few characters of output cannot ask for a line of a million cells.
- **Concealed text** is drawn as blanks, one for each cell it has, so what follows it stays in its column.
- **Left out.** Sequences that move the cursor to another line, clear the screen or set a title are dropped: there is no screen here. Two of these show in 1.0. Several progress bars that a program redraws by going up with `CSI n A` stand under each other once for each redraw. A background that a program extends to the edge of the terminal with `CSI K` ends with the text.
- **Tabs** go to the next multiple of eight cells, whatever the app's tab width for code.
- **Breaks.** A line longer than the width goes on in the next row at the very next cell, with no indent and no mark.
- **More row.** With `preview`, `▸` and the number of lines that are hidden, in `secondary`, `▸ 1 more line` for one: under the output, or above it with `follow`, where the hidden lines are. A press on the row shows them, as do Enter and Space, and it is described as a `codePreview`, as the row of [Code](code.md) is. It counts lines as the program ended them, not rows, so a preview of N can be taller than N in a narrow place.
- **Scroll mark, pill.** With a `max` height, those of the [scroll view](scroll.md).

> Wrap exception (rule 1): lines break between characters, not at words. Columns in program output were lined up by its author for a terminal, and a terminal breaks there too.

## States

### a run that failed

What `draw.py` printed: three harbours, then the one that has no lamp.

```wireframe 80x7 id=run-80
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subscriptable
Stopped after 3 of 5 pictures
```

```text
── chars ──
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subscriptable
Stopped after 3 of 5 pictures
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAABBBBBAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAACCCAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
CAAAAAAAAAAAAA
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
DDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
A  fg=primary
B  fg=indexed(2) -- the program's green
C  fg=indexed(1) -- the program's red
D  fg=primary bold
```

```text
Callouts (80x7, 0-based):
1. r0                 Output without a colour -- `primary`
2. r1 c0, r1 c15-c19  Green -- the terminal's green
3. r5                 Red -- the terminal's red
4. r6                 Bold -- as the program set it
```

```wireframe 40x8 id=run-40
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subs
criptable
Stopped after 3 of 5 pictures
```

```text
── chars ──
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subs
criptable
Stopped after 3 of 5 pictures
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAABBBBBAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAACCCAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
CAAAAAAAAAAAAA
CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCC
DDDDDDDDDDDDDDDDDDDDDDDDDDDDD
── legend ──
A  fg=primary
B  fg=indexed(2) -- the program's green
C  fg=indexed(1) -- the program's red
D  fg=primary bold
```

```text
Callouts (40x8, 0-based):
1. r5-r6  Long line -- 49 cells, broken after the fortieth
```

In the ASCII set only the more row changes: `+` and `-` for the chevrons. The marks `✓` and `✗` below are the program's own characters and stay.

```wireframe 40x5 id=run-ascii-40
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
+ 3 more lines
```

```text
Callouts (40x5, 0-based):
1. r4  ASCII more row -- `+`
```

Under `NO_COLOR` the program's colours go and its attributes stay.

```wireframe 40x8 id=run-mono-40
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subs
criptable
Stopped after 3 of 5 pictures
```

```text
── chars ──
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subs
criptable
Stopped after 3 of 5 pictures
── style ──







AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
── legend ──
A  bold
```

### preview

The first four lines, then with `follow` the last four. The row opens the rest where it is and then says `▾ Show less`. A preview that would hide nothing has no such row.

A preview that hides lines gives `ANSIText` a Tab stop, open or folded. The row is its one part, so the cursor is on it while the view has focus and the row is in view: `selection.fill` over the whole row, which is reverse video without colour. Enter and Space then do what a press does, and the key legend says `show`, or `hide` for an open preview. A row that has gone out of sight, in a height or in a `ScrollView` around the output, is reached by scrolling to it, and Enter and Space are left to the program meanwhile. At its full height in a `ScrollView`, the row is brought into sight when the focus arrives and when the preview folds. Opening keeps the reader where the row stood, at the first line it adds, and output that arrives moves nothing. Without focus the row is drawn as below.

```wireframe 80x5 id=preview-80
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
▸ 3 more lines
```

```text
── chars ──
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
▸ 3 more lines
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAABBBBBAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAACCCAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDD
── legend ──
A  fg=primary
B  fg=indexed(2)
C  fg=indexed(1)
D  fg=secondary
```

```text
Callouts (80x5, 0-based):
1. r4  More row -- under the lines that are shown
```

With the focus the row is filled from edge to edge, here of an output 49 cells wide.

```wireframe 49x5 id=preview-focused-49
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
▸ 3 more lines
```

```text
── chars ──
Reading harbours.json: 5 harbours
✓ Gull Quay    green lamp  tide 3.1 m
✓ Old Mole     red lamp    tide 2.4 m
✓ Fennick      white lamp  tide 0.9 m
▸ 3 more lines
── style ──
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAABBBBBAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAACCCAAAAAAAAAAAAAAAAAAA
BAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
DDDDDDDDDDDDDDEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE
── legend ──
A  fg=primary
B  fg=indexed(2)
C  fg=indexed(1)
D  bg=selection.fill fg=secondary
E  bg=selection.fill
```

```wireframe 80x5 id=preview-follow-80
▸ 3 earlier lines
✓ Fennick      white lamp  tide 0.9 m
✗ Skerry Point
TypeError: 'NoneType' object is not subscriptable
Stopped after 3 of 5 pictures
```

```text
Callouts (80x5, 0-based):
1. r0  More row -- above them, since the hidden lines came first
```

### in a height

Four rows with `follow`. New lines keep the end in sight, until the reader goes back with the wheel or a key: then the rows stay, and the scroll view's [pill](scroll.md) counts what came since and has not been in view. Reaching the end again, with `End` or a press on the pill, follows again. A line that the pill covers counts as seen.

```wireframe 80x4 id=follow-80
✓ Fennick      white lamp  tide 0.9 m                                          │
✗ Skerry Point                                                                 │
TypeError: 'NoneType' object is not subscriptable                              █
Stopped after 3 of 5 pictures                                                  █
```

```text
── chars ──
✓ Fennick      white lamp  tide 0.9 m                                          │
✗ Skerry Point                                                                 │
TypeError: 'NoneType' object is not subscriptable                              █
Stopped after 3 of 5 pictures                                                  █
── style ──
ABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB..........................................C
DBBBBBBBBBBBBB.................................................................C
DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD..............................E
FFFFFFFFFFFFFFFFFFFFFFFFFFFFF..................................................E
── legend ──
.  default
A  fg=indexed(2)
B  fg=primary
C  fg=border
D  fg=indexed(1)
E  fg=accent
F  fg=primary bold
```

```wireframe 80x4 id=follow-up-80
✓ Gull Quay    green lamp  tide 3.1 m                                          █
✓ Old Mole     red lamp    tide 2.4 m                                          █
✓ Fennick      white lamp  tide 0.9 m                                          │
✗ Skerry Point                                                  ▐˅ 2 new lines▌│
```

```text
── chars ──
✓ Gull Quay    green lamp  tide 3.1 m                                          █
✓ Old Mole     red lamp    tide 2.4 m                                          █
✓ Fennick      white lamp  tide 0.9 m                                          │
✗ Skerry Point                                                  ▐˅ 2 new lines▌│
── style ──
ABBBBBBBBBBBBBBAAAAABBBBBBBBBBBBBBBBB..........................................E
ABBBBBBBBBBBBBBDDDBBBBBBBBBBBBBBBBBBB..........................................E
ABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB..........................................C
DBBBBBBBBBBBBB..................................................EFFFFFFFFFFFFFEC
── legend ──
.  default
A  fg=indexed(2)
B  fg=primary
C  fg=border
D  fg=indexed(1)
E  fg=accent
F  fg=contrast bg=accent bold
```

```text
Callouts (80x4, 0-based):
1. r3 c64-c78  Pill -- over the last row, for the two lines that came since
2. r0-r3 c79   Scroll mark -- a line past the first, two short of the end
```

With a height and rows out of sight there is something for a key to do, so `ANSIText` takes the focus; a press on any of its rows gives it the focus. The track turns heavy in `focus`, as in [Code](code.md#a-view-of-its-own).

```wireframe 80x4 id=focused-80
✓ Gull Quay    green lamp  tide 3.1 m                                          █
✓ Old Mole     red lamp    tide 2.4 m                                          █
✓ Fennick      white lamp  tide 0.9 m                                          ┃
✗ Skerry Point                                                  ▐˅ 2 new lines▌┃
```

```text
── chars ──
✓ Gull Quay    green lamp  tide 3.1 m                                          █
✓ Old Mole     red lamp    tide 2.4 m                                          █
✓ Fennick      white lamp  tide 0.9 m                                          ┃
✗ Skerry Point                                                  ▐˅ 2 new lines▌┃
── style ──
ABBBBBBBBBBBBBBAAAAABBBBBBBBBBBBBBBBB..........................................E
ABBBBBBBBBBBBBBDDDBBBBBBBBBBBBBBBBBBB..........................................E
ABBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB..........................................C
DBBBBBBBBBBBBB..................................................EFFFFFFFFFFFFFEC
── legend ──
.  default
A  fg=indexed(2)
B  fg=primary
C  fg=focus bold -- the track, with focus
D  fg=indexed(1)
E  fg=accent
F  fg=contrast bg=accent bold
```

### empty

Output of no characters has no rows, so nothing is drawn. A program that wants to say that nothing was printed shows an [Empty](empty.md) in its place.

## State model

| State          | Owner                 | Type            | Reset or clamp rule                                                                                |
| -------------- | --------------------- | --------------- | -------------------------------------------------------------------------------------------------- |
| text and props | Binding               | as listed       | owned by the program                                                                               |
| rows read      | NodeState             | rows and styles | go on while the new text starts with the old; any other text is read from the top                  |
| preview opened | Binding, or NodeState | `Bool`          | the program's `open` when it gives one, closed at first otherwise; kept when the text or N changes |
| row offset     | NodeState             | `Int`           | with a `max` height; held at the end with `follow` until the reader scrolls back                   |

## Key table

`ANSIText` takes focus with a preview that hides lines, or with a `max` height and rows out of sight. The keys that move rows are those of a [ScrollView](scroll.md#key-table), on the same terms. At its full height in a `ScrollView` it has no rows to move, and the scroll view has those keys, also while a preview gives `ANSIText` the focus; with a `max` height it has them there too.

| Key                | Precondition                                  | Effect                                                       | Consumed |
| ------------------ | --------------------------------------------- | ------------------------------------------------------------ | -------- |
| Enter, Space       | focused, the more row in view                 | shows the hidden lines, or takes them away, and reports it   | yes      |
| Up, Down, `k`, `j` | focused, a row further that way               | moves the rows one                                           | yes      |
| PgUp, PgDn         | focused, a row further that way               | moves the rows by the rows in view less one                  | yes      |
| Home, `g`          | focused, not at the first row                 | goes to the first row                                        | yes      |
| End, `G`           | focused, not at the last row or not following | goes to the newest line, and with `follow` stays there again | yes      |
| any of them        | focused, nothing further that way             | none; goes to the view around it                             | no       |

`k` and `j` are Up and Down, and `g` and `G` are Home and End, as on a scroll view.

The key legend names one key that scrolls, PgDn, or PgUp where no row is left below. While the pill shows it also says `End newest`. A program that wants the whole output on a key of its own binds it and sets the preview's `open`.

## Mouse table

| Event                | Region   | Precondition                           | Effect                                                           | Consumed |
| -------------------- | -------- | -------------------------------------- | ---------------------------------------------------------------- | -------- |
| press                | More row | always                                 | shows the hidden lines, or takes them away again, and reports it | yes      |
| press                | Output   | a `max` height, rows out of sight      | gives the view the focus                                         | yes      |
| click                | Pill     | always                                 | goes to the end and follows again                                | yes      |
| wheel-up, wheel-down | Output   | a `max` height, a row further that way | moves the rows one, as in a `ScrollView`                         | yes      |
| wheel-up, wheel-down | Output   | no row further that way                | none; goes to the view around it                                 | no       |
| move                 | More row | always                                 | underlines its words                                             | no       |

Text is selected and copied by the terminal.

## Sizing

As wide as its longest line, up to the width given and `cols`; as tall as its rows and its more row, or as its `max` height.

## Colour

| Part              | Role                                                            |
| ----------------- | --------------------------------------------------------------- |
| output            | what the program set, else `primary`                            |
| more row          | `secondary`                                                     |
| scroll mark, pill | as the [scroll view](scroll.md)'s; the track `focus` with focus |

## Degradation

- ASCII and `NO_COLOR`: drawn above.
- 16 colours: a colour outside the 16 is drawn as the nearest of them.

## Open questions

- **The preview's `open` and `onPreview`** (owner to weigh). The reference has neither. They are the same proposal as [Code](code.md#open-questions)'s, under "What a program needs to put a fold, the preview or a jump on a key", and the answer there holds here.
