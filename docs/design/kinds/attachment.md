---
kind: view
status: implemented
wire: attachment
swift: Attachment
page: Data
group: images-and-stand-ins
milestone: 5
cells: drawn
described: true
props:
- actions
- blob
- error
- ext
- meta
- mime
- name
- path
- progress
- removable
- size
- state
- variant
---

# Attachment

A file that goes with something else: work a student hands in, a picture beside a note, or a document waiting to be sent. It names the file, says how large it is, and follows it on its way from the disk to its place.

TSP reference: `elements/data.md#attachment`.

## Prior art

- **HIG.** A [progress indicator](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) counts where the amount is known, and says in words what went wrong. Copy both: the bar for a known part, a sentence for a failure.
- **Mail and Messages** show an attached file as one object with its name and size, and a photograph as the photograph. Copy the split: `chip` names a file, `tile` shows it.
- **[lazygit](https://github.com/jesseduffield/lazygit)** and other terminal file lists keep one file to one row. Copy that where the width allows it.

## Anatomy

```wireframe 80x4 id=anatomy
 PY    draw.py  1.2 kB
 MD    report.md  ✔ Checked
 PNG   harbour.png  Uploading · 62%  ███████░░░░░  ×
 CSV   harbours.csv  ✘ The file is over 10 MB  ▐Retry▌  ×
```

```text
Callouts (80x4, 0-based):
1. r0 c0-c3 Type -- the extension in capitals, one blank cell each side, `primary` on `surface`
2. r0 c7-c13 Name -- `name`, `primary`; content, wraps
3. r0 c16-c21 Meta -- the size, or the text the program gives as `meta`, `secondary`
4. r1 c7-c15 Name with an address -- `href`: an OSC 8 link, `accent` underlined; the terminal opens it
5. r1 c18-c26 Done -- the tick in `success`, then the meta
6. r2 c20-c34 Progress text -- what is happening and how far it is, `secondary`
7. r2 c37-c48 Bar -- 12 cells, 7 of them filled at 0.62: `accent` on a `border` track
8. r2 c51 Remove -- `removable`; stops the upload while there is one, `secondary`
9. r3 c21-c44 Error -- the mark and `error`, in `error`; content, wraps
10. r3 c47-c53 Action -- a small [Button](button.md); `Retry` is added to a file that failed
```

```text
── chars ──
 PY    draw.py  1.2 kB
 MD    report.md  ✔ Checked
 PNG   harbour.png  Uploading · 62%  ███████░░░░░  ×
 CSV   harbours.csv  ✘ The file is over 10 MB  ▐Retry▌  ×
── style ──
BBBB...ppppppp..sss.ss
BBBB...uuuuuuuuu..g.sssssss
BBBBB..ppppppppppp..sssssssss.s.sss..aaaaaaarrrrr..s
BBBBB..pppppppppppp..e.eee.eeee.ee.eeee.ee.ee..fFFFFFf..s
── legend ──
.  default
B  fg=primary bg=surface -- the type, or a button's label
p  fg=primary -- text
s  fg=secondary -- quiet text
u  fg=accent underline -- a name with an address
g  fg=success -- the tick
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
e  fg=error -- an error
f  fg=focus -- the caps of the focused button
F  fg=contrast bg=focus bold -- its label
```

- **Type.** The extension is the file's icon. It takes no colour from the kind of file, since in Tessera a hue says how something went.
- **Name.** It starts seven cells in, so a column of files lines up whatever their extensions; a type of four letters pushes its own name one cell on.
- **Meta.** The type already shows the extension, so the default meta is the size alone.
- **Width.** An attachment takes the width of its longest row, up to that of its place. When all its parts fit on one row they stand there, so a file takes a second row only in a place too narrow for it (owner decision, 2026-12-25). As soon as one part does not fit, everything after the name moves below it. The parts share that second row when they fit on it; else the bar or the error keeps it, and the actions go to a third. Before anything moves down or on, the bar of a file under way gives way: it shortens from 12 cells to as few as 4, the least a [progress bar](progress.md) keeps, wherever that leaves the `×` and the other buttons on its row. With nothing to press the bar keeps its 12 cells.
- **Narrow places.** Where the column under the name has no room for a button, under fourteen cells for `Retry`, everything under a chip's badge starts at the edge. A pill whose buttons would leave the name fewer than four cells puts them under its reason. A chip's or a pill's reason and buttons are whole down to seven cells, the width of `Retry`; a narrower place, or a longer word, cuts the title between the button's caps with `…`. A tile keeps its 16 columns (owner to weigh), so its button shows 14 cells of a title.
- **Opening.** The kind opens no file. With `href` the name is a link, which the terminal opens. With `path` alone it is plain text, since the terminal may run on another machine than the program; a program that can open it offers an action of its own.

## Shape

| Style            | Looks like                                 | For                                       |
| ---------------- | ------------------------------------------ | ----------------------------------------- |
| `chip` (default) | one row: type, name, meta, bar, actions    | files listed in a message, a card, a page |
| `tile`           | a picture or a page with the name under it | pictures side by side                     |
| `pill`           | the name and its actions in a capsule      | files waiting to be sent, above an editor |

- **Style.** The three looks are styles, set with `attachmentStyle(_:)` on an attachment or on anything that holds one; `.automatic` draws `chip`.
- **Type.** `ext` when given, else the ending of `name`, else what `mime` says. More than four letters are cut to four.
- **Actions.** Those of the program come first, in its order, then `Retry`, then `×`. A tile keeps the `×` on its name row and puts the other buttons under its state. `×` sends `remove` and `Retry` sends `retry`. `retry` and `remove` are reserved: an action of the program takes another name.
- **Picture.** `blob` is a picture as [Image](image.md) takes it. Where that cannot be drawn, for want of pixels or of colour, the tile shows a page with the type on it. A chip and a pill show the type or the name only.
- **Name.** It wraps in a chip. In a tile and a pill it takes one row, so there it is cut in the middle and keeps its extension.

`Attachment` is public:

```swift
Attachment("harbour-map.pdf", size: 2_400_000)
  .state(.uploading(sent))
  .actions { Button("Open") { open() }.keyboardShortcut("o") }
  .onRetry { send() }
  .onRemove { cancel() }
```

`state` is one value, so a share or a reason cannot contradict it: `.idle`, `.uploading` with or without a share, `.processing`, `.failed` with or without a reason, and `.done`. The buttons of `actions` are `Button`s, with their role, key, help, and reason for being disabled; `onRemove` and `onRetry` give the `×` and `Retry` what they do. Every key on an attachment acts once however long it is held, since the file after a removed one takes its place.

## State model

| State          | Owner     | Type                                               | Reset or clamp rule                                                                                                                                                                                  |
| -------------- | --------- | -------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `state`        | program   | `idle`, `uploading`, `processing`, `error`, `done` | `idle` when it is missing                                                                                                                                                                            |
| `progress`     | program   | `Double?`                                          | held between 0 and 1; read only while the file is under way                                                                                                                                          |
| `blob`         | program   | a picture, by its name; see [Image](image.md)      | the type stands in while there is none                                                                                                                                                               |
| pressed action | NodeState | action name                                        | dropped when the press ends; acts when let go on the same button                                                                                                                                     |
| cursor         | NodeState | the name, or the act of a button                   | where it was moved or clicked; a press of `×`, or the going of its button, as of `Retry` when it sends the file again, puts it on the name; it starts afresh each time the attachment gets the focus |

The chip of the cursor covers the cells of the button, or of the name, and shows only while the attachment is focused, so nothing moves. Without colour it is reversed and bold, and where brackets stand for the caps it takes them in.

Removing does not hide the attachment by itself: it stays until the program takes it out, so a file that could not be removed never seems gone.

## States

### Under way at 80 and 40 columns

```wireframe 80x3 id=busy-80
 PNG   harbour.png  Uploading · 62%  ███████░░░░░  ×
 PNG   gull-quay.png  ⠋ Uploading  ×
 MD    report.md  ⠋ Checking the spelling
```

```text
Callouts (80x3, 0-based):
1. r1 c22-c32 No `progress` -- a [spinner](spinner.md) in place of the bar
2. r2 c18-c40 `processing` -- the spinner and `meta`; `Processing` without one. With `progress` the percentage and the bar follow, as for an upload
```

```text
── chars ──
 PNG   harbour.png  Uploading · 62%  ███████░░░░░  ×
 PNG   gull-quay.png  ⠋ Uploading  ×
 MD    report.md  ⠋ Checking the spelling
── style ──
BBBBB..ppppppppppp..sssssssss.s.sss..aaaaaaarrrrr..s
BBBBB..ppppppppppppp..a.sssssssss..s
BBBB...ppppppppp..a.ssssssss.sss.ssssssss
── legend ──
.  default
B  fg=primary bg=surface -- the type
p  fg=primary -- text
s  fg=secondary -- quiet text
a  fg=accent -- the filled part of the bar, or the spinner
r  fg=border -- a line or an empty track
```

```wireframe 40x5 id=busy-40
 PNG   harbour.png
       Uploading · 62%  ███████░░░░░  ×
 PNG   gull-quay.png  ⠋ Uploading  ×
 MD    report.md
       ⠋ Checking the spelling
```

```text
Callouts (40x5, 0-based):
1. r1 c7-c38 Second row -- the parts that did not fit, below the name
```

### Failed at 40 columns

```wireframe 40x7 id=failed-40
 CSV   harbours.csv
       ✘ The file is over 10 MB
       ▐Retry▌  ×
 PY    draw.py
       ✘ The connection was lost before
         the last part arrived
       ▐Retry▌  ×
```

```text
Callouts (40x7, 0-based):
1. r1 c7-c30 Error -- `error`, below the name
2. r4-r5 c7-c38 Error -- wraps under its own first letter
```

```text
── chars ──
 CSV   harbours.csv
       ✘ The file is over 10 MB
       ▐Retry▌  ×
 PY    draw.py
       ✘ The connection was lost before
         the last part arrived
       ▐Retry▌  ×
── style ──
BBBBB..pppppppppppp
.......e.eee.eeee.ee.eeee.ee.ee
.......fFFFFFf..s
BBBB...ppppppp
.......e.eee.eeeeeeeeee.eee.eeee.eeeeee
.........eee.eeee.eeee.eeeeeee
.......cBBBBBc..s
── legend ──
.  default
B  fg=primary bg=surface -- the type, or a button's label
p  fg=primary -- text
e  fg=error -- an error
c  fg=surface -- the caps of a button
s  fg=secondary -- quiet text
f  fg=focus -- the caps of the focused button
F  fg=contrast bg=focus bold -- its label
```

Without a text of its own a failed file says `Upload failed`.

### Long name

```wireframe 40x4 id=long-40
 PDF   harbour_lights_marking_notes_spri
       ng_term_group_b.pdf
       212 kB
▐harbour_lig…group_b.pdf  ×▌
```

```text
Callouts (40x4, 0-based):
1. r0-r1 c7-c39 Name -- a chip wraps it; with no space to break at, it breaks where the row ends
2. r3 c0-c27 Pill -- the name is cut in the middle at 23 cells and keeps its extension
```

> Wrap exception (rule 1): the name in a pill and under a tile is one row, because pills and tiles stand side by side and their rows have to line up; the chip shows it whole.

### Tiles

At rest, uploading, failed and processing:

```wireframe 80x8 id=tiles-80
  █▄        ▄       ╭────┬──╮           ╭────┬──╮           ╭────┬──╮
  ██ ▄█▄ ▄▄ ██▄     │    ╰──┤           │    ╰──┤           │    ╰──┤
▄███▄██████▄▀██     │ CSV   │           │ PDF   │           │ MD    │
▀▀▀▀▀▀▀▀▀▀▀▄▄ ▄     ╰───────╯           ╰───────╯           ╰───────╯
harbour.png  ×      harbours.csv  ×     ✘ notes.pdf  ×      report.md  ×
                    ███████░░░░░ 62%    The file is over    ⠋ Checking the
                                        10 MB                 spelling
                                        ▐Retry▌
```

```text
Callouts (80x8, 0-based):
1. r0-r3 c0-c15 Picture -- the file's own picture as [Image](image.md) draws it, in its own colours
2. r0-r3 c20-c28 Type -- a file without a picture: a page 9 by 4 cells with its corner folded over, in `border`, and the extension on it, bold in `primary`
3. r4 c0-c10 Name -- one row, cut in the middle; 13 cells with `×` beside it, else 16
4. r5 c20-c35 Progress -- the bar of a chip and the percentage; a spinner and `Uploading` without `progress`
5. r5-r6 c40-c55 Error -- `error`, wraps at the width of the tile
6. r5-r6 c60-c73 `processing` -- the spinner and `meta`, which wraps under its own first letter
7. r7 c40-c46 Action -- under the reason
```

```wireframe 40x15 id=tiles-40
  █▄        ▄       ╭────┬──╮
  ██ ▄█▄ ▄▄ ██▄     │    ╰──┤
▄███▄██████▄▀██     │ PDF   │
▀▀▀▀▀▀▀▀▀▀▀▄▄ ▄     ╰───────╯
harbour.png  ×      ✘ notes.pdf  ×
                    The file is over
                    10 MB
                    ▐Retry▌


╭────┬──╮
│    ╰──┤
│ PY    │
╰───────╯
draw.py
```

```text
Callouts (40x15, 0-based):
1. r0-r7 c0-c35 Two tiles -- a tile keeps its 16 columns; a third goes to the next row, as an [HStack](row.md) wraps its children
```

### Pills

```wireframe 40x4 id=pills-40
▐draw.py  ×▌ ▐report.md  ×▌
▐⠋ harbour.png  ×▌
▐✘ harbours.csv  Retry  ×▌
 The file is over 10 MB
```

```text
Callouts (40x4, 0-based):
1. r1 c1 Under way -- the spinner before the name
2. r2 c1 Failed -- the mark before the name
3. r2 c17-c21 Action -- bold, before `×`; the program's own actions stand there too
4. r3 c1-c22 Reason -- `error`, under its own pill; content, wraps
```

```text
── chars ──
▐draw.py  ×▌ ▐report.md  ×▌
▐⠋ harbour.png  ×▌
▐✘ harbours.csv  Retry  ×▌
 The file is over 10 MB
── style ──
cBBBBBBBBBkc.cBBBBBBBBBBBkc
ctBBBBBBBBBBBBBBkc
chBBBBBBBBBBBBBBBFFFFFBBkc
.eee.eeee.ee.eeee.ee.ee
── legend ──
.  default
c  fg=surface -- the caps of the capsule
B  fg=primary bg=surface -- the name on the raised fill
k  fg=secondary bg=surface -- `×` in the capsule
t  fg=accent bg=surface -- the mark or the spinner on the raised fill
h  fg=error bg=surface -- the mark of a failure on the raised fill
e  fg=error -- an error
F  fg=contrast bg=focus bold -- the focused action
```

A pill that has failed is two rows or more, and the rows of pills below it make room. A file that has arrived has the tick before its name, in a pill and under a tile.

### Empty

An attachment without a name shows its type alone. With neither, it draws `File` as its type.

### The cursor

A file with nothing but the `×` to press takes focus on its name, and `->` moves it to the `×`. No cell moves. The marks under each row show the focus chip.

```text
 PY    draw.py  ×      Return goes on to the program
       ~~~~~~~
 PY    draw.py  ×      after ->, Return removes the file
                ~
```

## Key table

An attachment whose program runs acts and that has a button is one Tab stop; one with nothing to press, a file still on its way without the `×` for one, is none. A cursor stands on one of its buttons or on the name, and each time the attachment gets the focus it starts on `Retry` when the file failed, else on the first of the program's actions, else on the name. So Return never removes a file nobody aimed at: an arrow has to put the cursor on the `×`. The `×` of an upload under way stops it, so the rule holds there too. The keys below work while the attachment is focused, and the legend lists `Enter` only while the cursor is on a button, with the name of its action, as `retry` or `preview`, and `←→ action` for the arrows. On the `×` it says `remove`, which `Delete` says too, so the two keys share one entry.

| Key                  | Precondition                                                               | Effect                                                                                                     | Consumed |
| -------------------- | -------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- | -------- |
| `<-` `h`             | a button before the cursor, or the cursor on a `×` that is the only button | moves the cursor back one, from a lone `×` to the name                                                     | yes      |
| `->` `l`             | a button after the cursor, or the cursor on the name                       | moves the cursor on one, from the name to the first button                                                 | yes      |
| `Enter` `Space`      | the cursor on a button                                                     | what a click on that button does                                                                           | yes      |
| `Enter` `Space`      | the cursor on the name                                                     | goes on to the view around the attachment, so a form still submits                                         | no       |
| `Delete` `Backspace` | `removable`                                                                | sends `action` with `remove`, as the `×` does, and leaves the cursor, but moves it off the `×` to the name | yes      |
| `<-` `->` `h` `l`    | no place that way                                                          | goes on to the view around the attachment                                                                  | no       |

The program binds any other key on what holds the attachment: Backspace in an empty editor may drop the last pill, and a list opens the file its cursor is on.

**Acting once.** Enter, Space, Delete and Backspace press or remove once: their repeats do nothing more to the attachment that takes a removed one's place. A held Enter can still act twice: see [Held keys and double clicks](../guide.md#held-keys-and-double-clicks).

## Mouse table

Regions are the callouts of `anatomy`.

| Event | Region               | Precondition | Effect                                                                                 | Consumed |
| ----- | -------------------- | ------------ | -------------------------------------------------------------------------------------- | -------- |
| click | Name with an address | always       | nothing here: the terminal opens the link in its own way                               | no       |
| click | Name, Type, Meta     | always       | nothing                                                                                | no       |
| click | Action               | always       | sends `action` with its name as `act`, `retry` for `Retry`, and moves the cursor there | yes      |
| click | Remove               | `removable`  | sends `action` with `remove`, and puts the cursor on the name                          | yes      |

An action runs when the button is let go on the place where it was pressed.

## Colour

| Part                    | Role                                           |
| ----------------------- | ---------------------------------------------- |
| type, pill              | `primary` on `surface`                         |
| page of a tile          | `border`; the type on it `primary`, bold       |
| name                    | `primary`; `accent` underlined with an address |
| meta, `×`               | `secondary`                                    |
| bar                     | `accent` on a `border` track                   |
| spinner                 | `accent`                                       |
| failure, its mark       | `error`                                        |
| tick of a sent file     | `success`                                      |
| button under the cursor | `solid(focus)`, caps in its colour             |

## Degradation

Where `surface` paints nothing, brackets take the blank cell on each side of the type, and the caps of the pill; the page of a tile stays as it is. A picture needs colour, so its tile shows the type too. `NO_COLOR`:

```wireframe 40x10 id=mono-40
[PY]   draw.py  1.2 kB
[MD]   report.md  ✔ Checked
[PNG]  harbour.png
       Uploading · 62%  ███████░░░░░  ×
[CSV]  harbours.csv
       ✘ The file is over 10 MB
       [Retry]  ×
[report.md  ×]
[✘ harbours.csv  Retry  ×]
 The file is over 10 MB
```

```text
Callouts (40x10, 0-based):
1. r0 c0-c3 Type -- brackets in place of the fill, no cell moves
2. r5 c7-c30 Error -- the mark carries it
```

```wireframe 40x8 id=mono-tiles-40
╭────┬──╮           ╭────┬──╮
│    ╰──┤           │    ╰──┤
│ CSV   │           │ PDF   │
╰───────╯           ╰───────╯
harbours.csv  ×     ✘ notes.pdf  ×
███████░░░░░ 62%    The file is over
                    10 MB
                    [Retry]
```

```text
Callouts (40x8, 0-based):
1. r0-r3 c0-c8 Type -- the same page: it has no fill to lose
```

ASCII:

```wireframe 40x10 id=ascii-40
[PY]   draw.py  1.2 kB
[MD]   report.md  [ok] Checked
[PNG]  harbour.png
       Uploading, 62%  #######.....  x
[CSV]  harbours.csv
       [!!] The file is over 10 MB
       [Retry]  x
[report.md  x]
[[!!] harbours.csv  Retry  x]
 The file is over 10 MB
```

```text
Callouts (40x10, 0-based):
1. r1 c18-c21 Done -- the ASCII form of the tick
2. r3 c37 Remove -- `x`
```

```wireframe 40x8 id=ascii-tiles-40
+----+--+           +----+--+
|    +--|           |    +--|
| CSV   |           | PDF   |
+-------+           +-------+
harbours.csv  x     [!!] not~.pdf  x
#######..... 62%    The file is over
                    10 MB
                    [Retry]
```

```text
Callouts (40x8, 0-based):
1. r4 c20-c23 Failed -- the ASCII form of the mark
```
