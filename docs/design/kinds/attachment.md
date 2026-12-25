---
kind: view
status: wireframed
wire: attachment
swift: Attachment
page: Data
group: images-and-stand-ins
milestone: 5
cells: fallback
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
4. r1 c18-c26 Done -- the tick in `success`, then the meta
5. r2 c20-c34 Progress text -- what is happening and how far it is, `secondary`
6. r2 c37-c48 Bar -- 12 cells, 7 of them filled at 0.62: `accent` on a `border` track
7. r2 c51 Remove -- `removable`; stops the upload while there is one, `secondary`
8. r3 c21-c44 Error -- the mark and `error`, in `error`; content, wraps
9. r3 c47-c53 Action -- a small [Button](button.md); `Retry` is added to a file that failed
```

```text
── chars ──
 PY    draw.py  1.2 kB
 MD    report.md  ✔ Checked
 PNG   harbour.png  Uploading · 62%  ███████░░░░░  ×
 CSV   harbours.csv  ✘ The file is over 10 MB  ▐Retry▌  ×
── style ──
BBBB...ppppppp..sss.ss
BBBB...ppppppppp..g.sssssss
BBBBB..ppppppppppp..sssssssss.s.sss..aaaaaaarrrrr..s
BBBBB..pppppppppppp..e.eee.eeee.ee.eeee.ee.ee..cBBBBBc..s
── legend ──
.  default
B  fg=primary bg=surface -- the type, or a button's label
p  fg=primary -- text
s  fg=secondary -- quiet text
g  fg=success -- the tick
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
e  fg=error -- an error
c  fg=surface -- the caps of a button
```

- **Type.** The extension is the file's icon. It takes no colour from the kind of file, since in Tessera a hue says how something went.
- **Name.** It starts seven cells in, so a column of files lines up whatever their extensions; a type of four letters pushes its own name one cell on.
- **Meta.** The type already shows the extension, so the default meta is the size alone.
- **Width.** An attachment takes the width of its longest row, up to that of its place. What does not fit moves below the name as a whole part: first the meta, then the bar, then the actions.

## Shape

| `variant`        | Looks like                                     | For                                       |
| ---------------- | ---------------------------------------------- | ----------------------------------------- |
| `chip` (default) | one row: type, name, meta, bar, actions        | files listed in a message, a card, a page |
| `tile`           | a picture 16 by 4 cells with the name under it | pictures side by side                     |
| `pill`           | name and `×` in a capsule                      | files waiting to be sent, above an editor |

- **Type.** `ext` when given, else the ending of `name`, else what `mime` says. More than four letters are cut to four.
- **Actions.** Those of the program come first, in its order, then `Retry`, then `×`. A tile has room for `×` and, once it has failed, for `Retry`.
- **Name.** It wraps in a chip. A tile and a pill are one row each, so there it is cut in the middle and keeps its extension.

## State model

| State          | Owner     | Type                                               | Reset or clamp rule                                         |
| -------------- | --------- | -------------------------------------------------- | ----------------------------------------------------------- |
| `state`        | program   | `idle`, `uploading`, `processing`, `error`, `done` | `idle` when it is missing                                   |
| `progress`     | program   | `Double?`                                          | held between 0 and 1; read only while the file is under way |
| `blob`         | program   | image data, by its identifier                      | the type stands in until it arrives                         |
| pressed action | NodeState | action name                                        | dropped when the press ends or leaves the button            |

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
2. r2 c18-c40 `processing` -- the spinner and `meta`; `Processing` without one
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
.......cBBBBBc..s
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
```

Without a text of its own a failed upload says `Not uploaded`.

### Long name

```wireframe 40x4 id=long-40
 PDF   harbour_lights_marking_notes_spri
       ng_term_group_b.pdf
       212 kB
▐harbour_light…oup_b.pdf  ×▌
```

```text
Callouts (40x4, 0-based):
1. r0-r1 c7-c39 Name -- a chip wraps it; with no space to break at, it breaks where the row ends
2. r3 c0-c27 Pill -- the name is cut in the middle at 23 cells and keeps its extension
```

> Wrap exception (rule 1): the name in a pill and under a tile is one row, because their height must not change with the file; the chip and the file's own page show it whole.

### Tiles

```wireframe 80x6 id=tiles-80
  █▄        ▄
  ██ ▄█▄ ▄▄ ██▄           CSV                 PDF
▄███▄██████▄▀██▀
▀█████▀█▀█▀▄▄ ▄
harbour.png  ×      harbours.csv  ×     ✘ notes.pdf  ×
                                        ▐Retry▌
```

```text
Callouts (80x6, 0-based):
1. r0-r3 c0-c15 Picture -- the file's own picture as [Image](image.md) draws it, in its own colours
2. r0-r3 c20-c35 Type -- a file that is no picture: the extension in the middle of a `surface` fill
3. r4 c0-c10 Name -- one row, cut in the middle
4. r5 c40-c46 Action -- under the name of a file that failed
```

At 40 columns two tiles stand side by side and the third goes to the next row, as [Row](row.md) wraps its children.

### Pills

```wireframe 40x3 id=pills-40
▐draw.py  ×▌ ▐report.md  ×▌
▐⠋ harbour.png  ×▌
▐✘ harbours.csv  ×▌
```

```text
Callouts (40x3, 0-based):
1. r1 c1 Under way -- the spinner before the name
2. r2 c1 Failed -- the mark before the name; the reason is the pill's tooltip
```

```text
── chars ──
▐draw.py  ×▌ ▐report.md  ×▌
▐⠋ harbour.png  ×▌
▐✘ harbours.csv  ×▌
── style ──
cBBBBBBBBBBc.cBBBBBBBBBBBBc
caBBBBBBBBBBBBBBBc
ceBBBBBBBBBBBBBBBBc
── legend ──
.  default
c  fg=surface -- the caps of the capsule
B  fg=primary bg=surface -- the name on the raised fill
a  fg=accent -- an accent mark
e  fg=error -- an error
```

### Empty

An attachment without a name shows its type alone. With neither, it draws `File` as its type.

## Key table

None. An attachment takes no focus. The program binds the keys of what holds it: Backspace in an empty editor may drop the last pill, and a list opens the file its cursor is on.

## Mouse table

Regions are the callouts of `anatomy`.

| Event | Region | Precondition            | Effect                                     | Consumed |
| ----- | ------ | ----------------------- | ------------------------------------------ | -------- |
| click | Name   | `href` or `path` is set | opens it, the address before the file      | yes      |
| click | Name   | neither is set          | nothing                                    | no       |
| click | Action | always                  | sends `action` with the name of the action | yes      |
| click | Remove | `removable`             | sends `action` with `remove`               | yes      |

The type and the meta count as the name. A name that opens something is underlined under the pointer.

## Colour

| Part                | Role                         |
| ------------------- | ---------------------------- |
| type, pill          | `primary` on `surface`       |
| name                | `primary`                    |
| meta, `×`           | `secondary`                  |
| bar                 | `accent` on a `border` track |
| spinner             | `accent`                     |
| failure, its mark   | `error`                      |
| tick of a sent file | `success`                    |

## Degradation

Where `surface` paints nothing, brackets take the blank cell on each side of the type, and the caps of the pill and of a tile without a picture. `NO_COLOR`:

```wireframe 40x7 id=mono-40
[PY]   draw.py  1.2 kB
[PNG]  harbour.png
       Uploading · 62%  ███████░░░░░  ×
[CSV]  harbours.csv
       ✘ The file is over 10 MB
       [Retry]  ×
[report.md  ×]
```

```text
Callouts (40x7, 0-based):
1. r0 c0-c3 Type -- brackets in place of the fill, no cell moves
2. r4 c7-c30 Error -- the mark carries it
```

ASCII:

```wireframe 40x8 id=ascii-40
[PY]   draw.py  1.2 kB
[MD]   report.md  [ok] Checked
[PNG]  harbour.png
       Uploading, 62%  #######.....  x
[CSV]  harbours.csv
       [!!] The file is over 10 MB
       [Retry]  x
[report.md  x]
```

```text
Callouts (40x8, 0-based):
1. r1 c18-c21 Done -- the ASCII form of the tick
2. r3 c37 Remove -- `x`
```

## Open questions

- **One row or two.** Proposed: one row while the width allows it, because a student hands in three files and three rows show them at a glance; at 40 columns a long meta moves below by itself. (owner to weigh) The alternative always keeps the meta below the name, which gives every chip one shape and doubles the rows:

```text standalone
── chars ──
 PY    draw.py
       1.2 kB
 MD    report.md
       ✔ Checked
 PNG   harbour.png  ×
       Uploading · 62%  ███████░░░░░
── style ──
BBBB...ppppppp
.......sss.ss
BBBB...ppppppppp
.......g.sssssss
BBBBB..ppppppppppp..s
.......sssssssss.s.sss..aaaaaaarrrrr
── legend ──
.  default
B  fg=primary bg=surface -- the type
p  fg=primary -- text
s  fg=secondary -- quiet text
g  fg=success -- the tick of a file that arrived
a  fg=accent -- an accent mark
r  fg=border -- a line or an empty track
```
