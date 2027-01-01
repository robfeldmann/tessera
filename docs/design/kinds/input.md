---
kind: view
status: implemented
wire: input
swift: Input
page: Input
group: fields
milestone: 3
cells: drawn
described: true
props:
- anchor
- buttons
- clear
- cursor
- decor
- ghost
- icon
- keys
- lang
- mode
- mono
- placeholder
- prefix
- prompt
- readonly
- reveal
- secret
- sendable
- stepper
- suffix
- text
- typeahead
- unit
- variant
---

# Input

A one-line text field: a filter, a name, a number, a password.

TSP reference: `elements/input.md#input`.

## Anatomy

An input is one row: a well on `surface` as wide as the space it is given. The first and the last cell are its edges, blank at rest: focus draws the half blocks `▌` and `▐` there, and a failing input without focus draws bars. The fill stays, so only the input with focus has solid ends, and no input at rest looks selected beside it. The text line fills what the props around it leave. In an empty field, a terminal whose cursor is a thin bar shows it half a cell from the focused end; no blank cell is kept between them.

The look is a style, set by `.inputStyle(_:)` on one input or on every input in a view. The default, `.automatic`, is the well and sends no `variant`; `.well` and `.field` send their own names.

```wireframe 44x1 id=anatomy
 https://│⛓ api.example    │.com ⊗  ▐↗ Open▌
```

```text
Callouts (44x1, 0-based):
1. r0 c0-c34 Well -- the input's own cells, edges included, on `surface`
2. r0 c0 Edge -- blank at rest; the last cell of the well is the other one
3. r0 c1-c9 Prefix -- `prefix` in `secondary`, a divider in `border` after it
4. r0 c10 Icon -- from the [icon catalog](../tokens.md#icon-catalog), one blank cell after it
5. r0 c12-c23 Text line -- the value, the placeholder, the cursor and the ghost
6. r0 c27-c31 Suffix -- `suffix`, a divider before it
7. r0 c33 Clear -- drawn while there is text
8. r0 c36-c43 Buttons -- after the well, one blank cell apart, each drawn as a [Button](button.md)
```

```text
── chars ──
 https://│⛓ api.example    │.com ⊗  ▐↗ Open▌
── style ──
sddddddddbddpppppppppppssssbdddddds.cipppppc
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
i  fg=accent bg=surface -- the icon of a default button
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
c  fg=surface -- the caps of a default button
```

### Shape

The parts beside the text line are, counting in from its left, `prefix`, `icon` and `prompt`, and, counting in from its right, `suffix`, `unit`, the counter, `keys`, the clear mark, the reveal word and the stepper. `buttons` follow the well.

| Part        | Drawing                                                | Drawn while                                   |
| ----------- | ------------------------------------------------------ | --------------------------------------------- |
| prefix      | `https://│`, `secondary`, then a divider               | always                                        |
| suffix      | `│.com`, a divider, then `secondary`                   | always                                        |
| icon        | its glyph and one blank cell, `secondary`              | the charset has the glyph                     |
| prompt      | as given, `secondary`                                  | always                                        |
| placeholder | `secondary`, in the text line                          | the line is empty, and no ghost stands for it |
| ghost       | `secondary`, after the cursor                          | focused, the cursor at the end of the text    |
| unit        | `bytes`, `secondary`                                   | always                                        |
| keys        | `⌘ F`, `secondary`, in the glyphs of [KeyCaps](kbd.md) | at rest and there is no text                  |
| clear       | `⊗`, `secondary`                                       | there is text, not disabled and not read-only |
| reveal      | `│ Show` or `│ Hide`                                   | `secret`                                      |
| stepper     | `│ ˄ │ ˅`                                              | `stepper`                                     |
| buttons     | [Buttons](button.md) one cell apart, after the well    | always                                        |

- **One line.** The text never wraps. At rest it reads from its start, and a value too long for the line ends in `…`. While the input has focus the line scrolls sideways to keep the cursor's cell in sight, with no mark at either end.
- **The cursor** is the terminal's own, placed on the cell where the next character goes, so an input method and the phone's keyboard open there. The line keeps one cell for it after the last character. On a wide character the cursor covers both cells.
- **Wide characters** are never cut: where half of one would show at an end of the line, a blank cell shows.
- **Too narrow.** The text line keeps at least eight cells. Buttons go first, to rows of their own under the well, right-aligned, wrapping between whole buttons. Then parts drop in this order: `keys`, `icon`, `suffix`, `prefix`, `unit`, the stepper, the reveal word. Each dropped part still has its key. The least width an input is useful at is 12 cells.
- **Ring.** `.field` frames the line in a rounded ring of three rows and no fill, and focus turns the ring heavy. The default and `.well` are the one-row well. An addon does not bring the ring with it.
- **Disabled.** The input keeps its fill, and everything in it is `disabled`. It draws no clear mark and no decoration, and a secret is dots. In ASCII and without colour, where the fill cannot tell it from an input at rest, it stands between `[` and `]`. An empty input can look like one at rest when disabled, since grey has nothing to colour, so give it a reason or a placeholder.
- **A reason.** `.disabled(reason:)` draws the reason in italic on a row under the input, below its mode chip and buttons, as wide as the input and wrapping. In a [Field](field.md) the reason stands directly under the input, and the field's hint or error under the reason.
- **Copying.** A copy holds the selected text as it shows: what `decor` hides is not in it. A cut deletes the characters it copied and no others: what is hidden stays, also when the cut takes all that shows, which a deletion does not. A secret is never copied or cut, hidden or shown; a program's own `copy` button can still hand its value to the clipboard.
- `decor` and `mode` draw as they do in an [Editor](editor.md). A range `decor` hides is not on the line: the cursor steps over it, and an edit that leaves something on the line keeps it. What is typed over a selection goes where the first selected character on the line stood. A hidden secret and a disabled input draw no decoration. `lang` draws nothing, as it does in [Code](code.md). `mono` changes nothing in a terminal. `sendable` and `typeahead` draw nothing.
- **A line that shows nothing holds nothing** once a person deletes on it. A deletion that takes all that shows writes the empty text, whatever `decor` hides, and so does Backspace or Delete where nothing shows. Typing or pasting over a selection of all that shows replaces the hidden text too, so it gives what deleting first gives. With `[label](https://internal)` shown as `label`, Backspace over the whole of it writes nothing, not an address nobody sees; with `!l` shown as `l`, Backspace takes the `!` too. (owner to weigh) The alternative keeps a mark such as that `!` until one more Backspace. A program that puts the hidden text back is accepted.
- **All of the text hidden from the start** looks like an empty input: the placeholder shows, with the cursor on its first cell, and only the clear mark, if the input has one, says there is text. Typing keeps the hidden text and goes after it; one Backspace clears it.

### Sizing

| Proposal  | Result | Rule                                                            |
| --------- | ------ | --------------------------------------------------------------- |
| nil x nil | 24x1   | with no width proposed, 22 cells of text line and the two edges |
| 40x1      | 40x1   | is as wide as the space offered                                 |
| 80x24     | 80x1   | one row whatever the height; `.field` is three                  |
| 12x1      | 12x1   | the least useful width; the text line has ten cells             |

A disabled input with a reason is taller by the reason's rows.

## State model

| State           | Owner       | Type               | Reset or clamp rule                                                                                                                                                                                                                                                        |
| --------------- | ----------- | ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| text            | Binding     | `Binding<String>`  | app-owned; every accepted edit writes it at once, and a value the app writes is shown as it is                                                                                                                                                                             |
| cursor          | NodeState   | `Int`, characters  | clamps to the text on every update, onto a character boundary; the `cursor` prop moves it when the prop changes                                                                                                                                                            |
| anchor          | NodeState   | `Int?`, characters | clamps as the cursor does; nil when nothing is selected; a press with Shift and a drag set it; the `anchor` prop moves it when the prop changes                                                                                                                            |
| reveal offset   | NodeState   | `Int`, cells       | clamps on every layout to the least move that shows the cursor's cell; 0 at rest                                                                                                                                                                                           |
| history         | NodeState   | the edits          | what each edit took out and put in, and the cursor and anchor around it: at most 200 steps and 8 MiB (owner to weigh), the oldest dropped first and the last kept whatever its size; [dropped](#undo) when the text is not the one the last edit made; none for a `secret` |
| shown           | NodeState   | `Bool`             | false for a new node; the `reveal` prop sets it when the prop changes; without `secret` it means nothing                                                                                                                                                                   |
| selection       | derived     | `Range<Int>?`      | between the anchor and the cursor, recomputed on every update                                                                                                                                                                                                              |
| focused         | Environment | `Bool`             | read from the graph; without focus there is no cursor and the line reads from its start                                                                                                                                                                                    |
| enabled         | Environment | `Bool`             | false draws the disabled look and takes the input out of the focus order                                                                                                                                                                                                   |
| disabled reason | derived     | `String?`          | the reason `.disabled(reason:)` gave, or nil; it draws under the input while the input is disabled                                                                                                                                                                         |
| invalid         | Environment | `Bool`             | set by the [Field](field.md) around it while it has an error; an input has no error of its own                                                                                                                                                                             |
| character limit | Environment | `Int?`             | read on every render from `.characterLimit(_:)`; nil draws no counter                                                                                                                                                                                                      |
| count           | derived     | `Int`, characters  | the text's length in user-perceived characters, recomputed on every render                                                                                                                                                                                                 |

The event of a press says whether it selects characters, words or all, and each drag after it extends by the same: characters from the anchor, words or all from what the press took, which the node keeps. Both move with the text when the program changes it, as the cursor does.

When the program changes the text, for example to group the digits of a number, the cursor stays after the letter or digit it stood after, and a cursor at the end with nothing selected stays at the end.

The text is the program's, which has to answer an edit before the next event arrives, and the runtime sees to that: every event runs the program's update before the next one is read. The next edit builds on the text the program gives. When that is still the text from before the edit:

- after a deletion with nothing selected, the cursor goes past what the deletion took, in the direction it took it, so Backspace and Delete step over a comma the program puts back;
- after an edit that changed only the case of letters, the cursor goes on, since a program that keeps capitals answers so;
- after any other edit, the edit is refused, and the cursor and the selection go back to where they were.

When the text of the last edit arrives later, and the person did nothing in between, the cursor goes where that edit left it, also when the text of an earlier edit arrives first.

An edit reaches the program as a change to its binding, or as a call of `onChange(_:)` with what the text has become, and the input then draws whatever the program keeps. It hears of everything else by an event: `submit` for Enter, and `action` with `clear`, `inc`, `dec` or the name of a button a host sent. A button a program attaches with `buttons { }` runs its own action, and `stepper(onIncrement:onDecrement:)` runs a closure for each arrow. Clearing is an edit too: the input reports the empty text, through its binding or `onChange(_:)`, and then sends `action` `clear`. Stepping writes nothing: the program sets the text, since only it knows what a next value is.

Over a constant binding nothing typed could be kept, so the input shows its text and takes no focus, key, paste or press. It offers no clear mark, step or way to show a secret; the buttons attached to it still take presses and keep their keys. A read-only input over a constant binding writes nothing, so it is a focus stop as any [read-only input](#key-table) is: `readonly` is how to let a person select, copy and scroll constant text. An input with a plain value and `onChange(_:)` takes edits as one with a binding does.

## States

The states of the catalogue, then the looks a form needs. Every state is drawn at 80 and 40 columns; the styled grid of a 40-column drawing is left out where it adds nothing to the one at 80.

### default

An input at rest beside the focused one, which has a selection.

At 80 columns:

```wireframe 80x3 id=default-80
 /Filter

▌/deploy logs                                                                  ▐
```

```text
Callouts (80x3, 0-based):
1. r0 c1 Prompt -- `secondary`
2. r0 c2-c7 Placeholder -- `secondary`
3. r2 c0 Edge -- `▌` in `focus`; `▐` is at the end of the row, on the fill
4. r2 c2-c7 Selection -- `selection.fill`, from the anchor up to the cursor
5. r2 c8 Cursor -- the terminal's own, on the cell after the selection
```

```text
── chars ──
 /Filter

▌/deploy logs                                                                  ▐
── style ──
sdddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

FdSSSSSSXppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
── legend ──
.  default
s  bg=surface -- the well
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
S  fg=primary bg=selection.fill -- the selected text
p  fg=primary bg=surface -- the value
```

At 40 columns:

```wireframe 40x3 id=default-40
 /Filter

▌/deploy logs                          ▐
```

```text
Callouts (40x3, 0-based):
1. r0 c1 Prompt -- `secondary`
2. r0 c2-c7 Placeholder -- `secondary`
3. r2 c0 Edge -- `▌` in `focus`; `▐` is at the end of the row, on the fill
4. r2 c2-c7 Selection -- `selection.fill`, from the anchor up to the cursor
5. r2 c8 Cursor -- the terminal's own, on the cell after the selection
```

### addons

Icons, keycaps, a clear mark, a stepper, a unit, affixes, secrets and buttons, all at rest.

At 80 columns:

```wireframe 80x13 id=addons-80
 alice                                                                        ⊗

 4096                                                             bytes │ ˄ │ ˅

 https://│⛓ api.example                                          │.com  ▐↗ Open▌

 ••••••••••••••                                                      │ Show  ▐❐▌

 vk-test-7b3d5e                                                          │ Hide

 Summarize the logs            ▐Send  ⏎▌ ✘ ▐Stop  esc▌ [Save] ▐Fast▌ ▐⠋ Run▌ [⌫]

 Search                                                                     esc
```

```text
Callouts (80x13, 0-based):
1. r0 c1-c5 Text line -- the value in `primary` on the `surface` well; `icon = "search"` has no Unicode glyph, so it takes no cell
2. r0 c78 Clear -- the `x-circle` icon in `secondary`, drawn only while there is text
3. r2 c1-c4 Text line -- `mono` changes nothing: every cell is monospaced
4. r2 c66-c70 Unit -- `secondary`, after the text line
5. r2 c72-c78 Stepper -- `˄` sends `inc`, `˅` sends `dec`; three cells each, the edge included
6. r4 c1-c9 Prefix -- `secondary`, parted from the text line by a divider in `border`
7. r4 c10 Icon -- the `link` icon in `secondary`, one blank cell after it
8. r4 c65-c69 Suffix -- `secondary`, against the end of the well
9. r4 c72-c79 Buttons -- a default [Button](button.md), one cell after the well
10. r6 c1-c14 Secret -- one `•` for each character of the value
11. r6 c69-c74 Reveal -- shows the value; the word turns to `Hide`
12. r6 c77-c79 Buttons -- an icon-only button: `copy`
13. r8 c73-c78 Reveal -- the value is shown; pressing hides it
14. r10 c32-c79 Buttons -- in the order given, one cell apart; `Save` and the bin are disabled, `Run` is busy
15. r12 c76-c78 Key hint -- `secondary`, drawn only while the well is empty and at rest
```

```text
── chars ──
 alice                                                                        ⊗

 4096                                                             bytes │ ˄ │ ˅

 https://│⛓ api.example                                          │.com  ▐↗ Open▌

 ••••••••••••••                                                      │ Show  ▐❐▌

 vk-test-7b3d5e                                                          │ Hide

 Summarize the logs            ▐Send  ⏎▌ ✘ ▐Stop  esc▌ [Save] ▐Fast▌ ▐⠋ Run▌ [⌫]

 Search                                                                     esc
── style ──
spppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssdds

sppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssddddddsbpppbpps

sddddddddbddpppppppppppssssssssssssssssssssssssssssssssssssssssssbdddds.cipppppc

sppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssbppppps.cic

sppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbppppps

sppppppppppppppppppsssssssssss.ACCCCKKKA.A.rDDDDDDDDDr.xxxxxx.cppppc.AKKCCCA.xxx

sddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssdddds
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
i  fg=accent bg=surface -- the icon of a default button
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
x  fg=disabled -- everything in a disabled control
A  fg=accent -- caps, icons and marks in `accent`
C  fg=contrast bg=accent bold -- the label of a primary button
K  fg=contrast bg=accent -- its key and spinner
c  fg=surface -- the caps of a default button
D  fg=destructive bg=faint(destructive) -- the label of a danger button
r  fg=faint(destructive) -- the caps of a danger button
```

At 40 columns:

```wireframe 40x15 id=addons-40
 alice                                ⊗

 4096                     bytes │ ˄ │ ˅

 https://│⛓ api.example  │.com  ▐↗ Open▌

 ••••••••••••••              │ Show  ▐❐▌

 vk-test-7b3d5e                  │ Hide

 Summarize the logs
   ▐Send  ⏎▌ ✘ ▐Stop  esc▌ [Save] ▐Fast▌
                             ▐⠋ Run▌ [⌫]

 Search                             esc
```

```text
Callouts (40x15, 0-based):
1. r0 c1-c5 Text line -- the value in `primary` on the `surface` well; `icon = "search"` has no Unicode glyph, so it takes no cell
2. r0 c38 Clear -- the `x-circle` icon in `secondary`, drawn only while there is text
3. r2 c1-c4 Text line -- `mono` changes nothing: every cell is monospaced
4. r2 c26-c30 Unit -- `secondary`, after the text line
5. r2 c32-c38 Stepper -- `˄` sends `inc`, `˅` sends `dec`; three cells each, the edge included
6. r4 c1-c9 Prefix -- `secondary`, parted from the text line by a divider in `border`
7. r4 c10 Icon -- the `link` icon in `secondary`, one blank cell after it
8. r4 c25-c29 Suffix -- `secondary`, against the end of the well
9. r4 c32-c39 Buttons -- a default [Button](button.md), one cell after the well
10. r6 c1-c14 Secret -- one `•` for each character of the value
11. r6 c29-c34 Reveal -- shows the value; the word turns to `Hide`
12. r6 c37-c39 Buttons -- an icon-only button: `copy`
13. r8 c33-c38 Reveal -- the value is shown; pressing hides it
14. r11-r12 c0-c39 Buttons -- beside them the text line would keep under eight cells, so they go below the well, right-aligned, wrapping between whole buttons
15. r14 c36-c38 Key hint -- `secondary`, drawn only while the well is empty and at rest
```

### typing

Two letters of a search. The three steps are drawn with focus, as typing gives it.

At 80 columns:

```wireframe 80x1 id=typing-80
▌al                                                                           ⊗▐
```

```text
Callouts (80x1, 0-based):
1. r0 c1-c2 Text line -- what was typed
2. r0 c3 Cursor -- the cell after the last character
3. r0 c78 Clear -- there is text now; Esc does the same
```

```text
── chars ──
▌al                                                                           ⊗▐
── style ──
FppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssddF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

At 40 columns:

```wireframe 40x1 id=typing-40
▌al                                   ⊗▐
```

```text
Callouts (40x1, 0-based):
1. r0 c1-c2 Text line -- what was typed
2. r0 c3 Cursor -- the cell after the last character
3. r0 c38 Clear -- there is text now; Esc does the same
```

### typing-step-1

The word, with the cursor after it.

At 80 columns:

```wireframe 80x1 id=typing-step-1-80
▌alice                                                                        ⊗▐
```

```text
Callouts (80x1, 0-based):
1. r0 c1-c5 Text line -- the word
2. r0 c6 Cursor -- the cell after the last character
```

```text
── chars ──
▌alice                                                                        ⊗▐
── style ──
FpppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssddF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

At 40 columns:

```wireframe 40x1 id=typing-step-1-40
▌alice                                ⊗▐
```

```text
Callouts (40x1, 0-based):
1. r0 c1-c5 Text line -- the word
2. r0 c6 Cursor -- the cell after the last character
```

### typing-step-2

Cleared: the placeholder is back, the clear mark is gone and focus stays.

At 80 columns:

```wireframe 80x1 id=typing-step-2-80
▌Search rows                                                                   ▐
```

```text
Callouts (80x1, 0-based):
1. r0 c1-c11 Placeholder -- `secondary`; the cursor is on its first cell
```

```text
── chars ──
▌Search rows                                                                   ▐
── style ──
FXddddddddddsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x1 id=typing-step-2-40
▌Search rows                           ▐
```

```text
Callouts (40x1, 0-based):
1. r0 c1-c11 Placeholder -- `secondary`; the cursor is on its first cell
```

### preview

One line in each look, at rest.

At 80 columns:

```wireframe 80x13 id=preview-80
 /worker logs

 alice                                                                        ⊗

 Search rows                                                                ⌘ F

 4096                                                             bytes │ ˄ │ ˅

 ••••••••••••••                                                          │ Show

 https://│api.example                                            │.com  ▐↗ Open▌

 Summarize the logs                                             ▐Send  ⏎▌ ▐Stop▌
```

```text
Callouts (80x13, 0-based):
1. r0 c1-c12 Prompt and text line -- the selection and the cursor are not drawn without focus
2. r2 c78 Clear
3. r4 c76-c78 Key hint -- the chord the program binds to reach the input
4. r6 c72-c78 Stepper
5. r8 c73-c78 Reveal
6. r10 c1-c9 Prefix
7. r12 c64-c79 Buttons -- a primary and a danger [Button](button.md)
```

```text
── chars ──
 /worker logs

 alice                                                                        ⊗

 Search rows                                                                ⌘ F

 4096                                                             bytes │ ˄ │ ˅

 ••••••••••••••                                                          │ Show

 https://│api.example                                            │.com  ▐↗ Open▌

 Summarize the logs                                             ▐Send  ⏎▌ ▐Stop▌
── style ──
sdpppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

spppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssdds

sdddddddddddsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssdddds

sppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssddddddsbpppbpps

sppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbppppps

sddddddddbpppppppppppssssssssssssssssssssssssssssssssssssssssssssbdddds.cipppppc

sppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssss.ACCCCKKKA.rDDDDr
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
i  fg=accent bg=surface -- the icon of a default button
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
A  fg=accent -- caps, icons and marks in `accent`
C  fg=contrast bg=accent bold -- the label of a primary button
K  fg=contrast bg=accent -- its key
c  fg=surface -- the caps of a default button
D  fg=destructive bg=faint(destructive) -- the label of a danger button
r  fg=faint(destructive) -- the caps of a danger button
```

At 40 columns:

```wireframe 40x13 id=preview-40
 /worker logs

 alice                                ⊗

 Search rows                        ⌘ F

 4096                     bytes │ ˄ │ ˅

 ••••••••••••••                  │ Show

 https://│api.example    │.com  ▐↗ Open▌

 Summarize the logs     ▐Send  ⏎▌ ▐Stop▌
```

```text
Callouts (40x13, 0-based):
1. r0 c1-c12 Prompt and text line -- the selection and the cursor are not drawn without focus
2. r2 c38 Clear
3. r4 c36-c38 Key hint -- the chord the program binds to reach the input
4. r6 c32-c38 Stepper
5. r8 c33-c38 Reveal
6. r10 c1-c9 Prefix
7. r12 c24-c39 Buttons -- a primary and a danger [Button](button.md)
```

### Looks

At rest, focused, invalid, disabled and read-only, down to the narrowest useful width.

At 80 columns:

```wireframe 80x15 id=looks-80
 booking-api

 Service name

▌booking-api                                                                   ▐

▌Service name                                                                  ▐

│booking api                                                                   │

▌booking api                                                                   ▐

 booking-api

 booking-api
```

```text
Callouts (80x15, 0-based):
1. r0 At rest -- the value in `primary`; the well is `surface`, its first and last cell blank edges
2. r2 Placeholder -- `secondary`, at rest and empty
3. r4 Focused -- `▌` and `▐` in `focus` at both ends, on the fill; the cursor's cell is the first after the text
4. r6 Focused and empty -- the cursor sits on the placeholder's first cell and hides none of it
5. r8 Invalid -- `│` in `error` at both ends, the fill kept
6. r10 Focused and invalid -- `▌` and `▐` in `error`, on the fill; the cursor is on the space at c8
7. r12 Disabled -- the fill stays and the value is `disabled`
8. r14 Read-only -- the value in `primary` with no fill and no edges
```

```text
── chars ──
 booking-api

 Service name

▌booking-api                                                                   ▐

▌Service name                                                                  ▐

│booking api                                                                   │

▌booking api                                                                   ▐

 booking-api

 booking-api
── style ──
spppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

sddddddddddddsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

FpppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF

FXdddddddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF

EpppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE

GpppppppXpppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssG

yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy


── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
G  fg=error bg=surface bold -- focused and invalid
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
y  fg=disabled bg=surface -- a disabled input, on its fill
```

At 40 columns:

```wireframe 40x15 id=looks-40
 booking-api

 Service name

▌booking-api                           ▐

▌Service name                          ▐

│booking api                           │

▌booking api                           ▐

 booking-api

 booking-api
```

```text
Callouts (40x15, 0-based):
1. r0 At rest -- the value in `primary`; the well is `surface`, its first and last cell blank edges
2. r2 Placeholder -- `secondary`, at rest and empty
3. r4 Focused -- `▌` and `▐` in `focus` at both ends, on the fill; the cursor's cell is the first after the text
4. r6 Focused and empty -- the cursor sits on the placeholder's first cell and hides none of it
5. r8 Invalid -- `│` in `error` at both ends, the fill kept
6. r10 Focused and invalid -- `▌` and `▐` in `error`, on the fill; the cursor is on the space at c8
7. r12 Disabled -- the fill stays and the value is `disabled`
8. r14 Read-only -- the value in `primary` with no fill and no edges
```

```text
── chars ──
 booking-api

 Service name

▌booking-api                           ▐

▌Service name                          ▐

│booking api                           │

▌booking api                           ▐

 booking-api

 booking-api
── style ──
spppppppppppssssssssssssssssssssssssssss

sddddddddddddsssssssssssssssssssssssssss

FpppppppppppXssssssssssssssssssssssssssF

FXdddddddddddssssssssssssssssssssssssssF

EpppppppppppsssssssssssssssssssssssssssE

GpppppppXpppsssssssssssssssssssssssssssG

yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy


── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
G  fg=error bg=surface bold -- focused and invalid
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
y  fg=disabled bg=surface -- a disabled input, on its fill
```

```wireframe 12x15 id=looks-12
 booking-a…

 Service n…

▌oking-api ▐

▌Service n…▐

│booking a…│

▌booking ap▐

 booking-a…

 booking-a…
```

```text
Callouts (12x15, 0-based):
1. r2 c1-c10 Placeholder -- ends in `…`, focused or not, since it is not being edited
2. r12 c0-c11 Disabled -- the value ends in `…`
```

### Disabled with a reason

The reason stands in italic under the input it is about, and wraps at the input's width.

At 80 columns:

```wireframe 80x2 id=reason-80
 booking-api
Locked while a deploy runs
```

```text
Callouts (80x2, 0-based):
1. r0 Well -- the fill stays and the value is `disabled`
2. r1 c0-c25 Reason -- `disabled`, italic, outside the well
```

```text
── chars ──
 booking-api
Locked while a deploy runs
── style ──
yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy
rrrrrr.rrrrr.r.rrrrrr.rrrr
── legend ──
.  default
y  fg=disabled bg=surface -- a disabled input, on its fill
r  fg=disabled italic -- the reason
```

At 40 columns:

```wireframe 40x2 id=reason-40
 booking-api
Locked while a deploy runs
```

```text
Callouts (40x2, 0-based):
1. r1 c0-c25 Reason -- under the well, wrapping at the input's width
```

```wireframe 16x3 id=reason-16
 booking-api
Locked while a
deploy runs
```

```text
Callouts (16x3, 0-based):
1. r1-r2 Reason -- wrapped
```

### A long value

At rest, with the cursor at the end, and with the cursor moved back to the thirteenth character.

At 80 columns:

```wireframe 80x5 id=long-80
 https://ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall…

▌ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall-primary ▐

▌https://ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall-▐
```

```text
Callouts (80x5, 0-based):
1. r0 c78 Tail mark -- the value goes on; `secondary`
2. r2 c78 Cursor -- the last cell of the line; the start of the value has scrolled off, with no mark
3. r4 c13 Cursor -- on `x`; the line scrolls only as far as the cursor needs
```

```text
── chars ──
 https://ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall…

▌ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall-primary ▐

▌https://ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall-▐
── style ──
spppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppds

FpppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppXF

FppppppppppppXpppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppF
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
```

At 40 columns:

```wireframe 40x5 id=long-40
 https://ci.example.com/hooks/deploy/v…

▌duction?retry=3&notify=oncall-primary ▐

▌https://ci.example.com/hooks/deploy/va▐
```

```text
Callouts (40x5, 0-based):
1. r0 c38 Tail mark -- the value goes on; `secondary`
2. r2 c38 Cursor -- the last cell of the line; the start of the value has scrolled off, with no mark
3. r4 c13 Cursor -- on `x`; the line scrolls only as far as the cursor needs
```

```wireframe 12x5 id=long-12
 https://c…

▌l-primary ▐

▌ps://ci.ex▐
```

```text
Callouts (12x5, 0-based):
1. r0 c1-c10 Text line -- at rest
2. r2 c10 Cursor -- after the last character
```

### Wide characters

Japanese takes two cells a character, the emoji two, and `é`, written as a letter and a combining accent, one.

At 80 columns:

```wireframe 80x5 id=wide-80
 東京リージョンの本番環境で使うサーバー名 🚀 café

▌東京リージョンの本番環境で使うサーバー名 🚀 café                              ▐

▌東京リージョンの本番環境で使うサーバー名 🚀 café                              ▐
```

```text
Callouts (80x5, 0-based):
1. r0 At rest -- the whole value
2. r2 Focused -- the cursor is after `é`
3. r4 c5-c6 Cursor -- on a wide character it covers both cells
```

```text
── chars ──
 東京リージョンの本番環境で使うサーバー名 🚀 café

▌東京リージョンの本番環境で使うサーバー名 🚀 café                              ▐

▌東京リージョンの本番環境で使うサーバー名 🚀 café                              ▐
── style ──
sppppppppppppppppppppppppppppppppppppppppppppppppsssssssssssssssssssssssssssssss

FppppppppppppppppppppppppppppppppppppppppppppppppXsssssssssssssssssssssssssssssF

FppppXXppppppppppppppppppppppppppppppppppppppppppssssssssssssssssssssssssssssssF
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
```

At 40 columns:

```wireframe 40x5 id=wide-40
 東京リージョンの本番環境で使うサーバ …

▌ ンの本番環境で使うサーバー名 🚀 café ▐

▌東京リージョンの本番環境で使うサーバー▐
```

```text
Callouts (40x5, 0-based):
1. r0 At rest -- cut before the character that `…` would halve
2. r2 Focused -- the cursor is after `é`; a character halved by the start of the line shows as a blank cell
3. r4 c5-c6 Cursor -- on a wide character it covers both cells
```

### Secret

Empty, hidden, shown and disabled. The dots count characters, so the cursor moves over a hidden value as it does over a shown one. The dots show no words, so a key that moves or deletes by a word takes the text to its start or its end. A disabled secret is always dots.

The input's description says a secret's text as its dots, shown or hidden, and a trace leaves out what was typed or pasted into it, and the release of a key that was, wherever focus went by then. Shown, the text is on the screen, so a picture of the screen holds it.

At 80 columns:

```wireframe 80x7 id=secret-80
 Required                                                                │ Show

▌••••••••••••••                                                          │ Show▐

▌vk-test-7b3d5e                                                          │ Hide▐

 ••••••••••••••                                                          │ Show
```

```text
Callouts (80x7, 0-based):
1. r0 c1-c8 Placeholder -- readable: it is not the secret
2. r2 c1-c14 Secret -- a hidden value being edited
3. r2 c73-c78 Reveal -- press it, or Ctrl-r
4. r4 c73-c78 Reveal -- the value is shown until it is pressed again
5. r6 Disabled -- the dots and the word in `disabled`, on the fill; it cannot be shown
```

```text
── chars ──
 Required                                                                │ Show

▌••••••••••••••                                                          │ Show▐

▌vk-test-7b3d5e                                                          │ Hide▐

 ••••••••••••••                                                          │ Show
── style ──
sddddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbppppps

FppppppppppppppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssbsppppF

FppppppppppppppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssbsppppF

yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
y  fg=disabled bg=surface -- a disabled input, on its fill
```

At 40 columns:

```wireframe 40x7 id=secret-40
 Required                        │ Show

▌••••••••••••••                  │ Show▐

▌vk-test-7b3d5e                  │ Hide▐

 ••••••••••••••                  │ Show
```

```text
Callouts (40x7, 0-based):
1. r0 c1-c8 Placeholder -- readable: it is not the secret
2. r2 c1-c14 Secret -- a hidden value being edited
3. r2 c33-c38 Reveal -- press it, or Ctrl-r
4. r4 c33-c38 Reveal -- the value is shown until it is pressed again
5. r6 Disabled -- the dots and the word in `disabled`, on the fill; it cannot be shown
```

```wireframe 12x7 id=secret-12
 Required

▌••••••••• ▐

▌st-7b3d5e ▐

 •••••••••…
```

```text
Callouts (12x7, 0-based):
1. r2 Secret -- the reveal word has dropped; Ctrl-r still shows the value
```

### Character counter

`.characterLimit(24)` counts down in the well. The limit never stops typing: past it the count turns to `+N` in `error`, and refusing the value is the program's to do.

At 80 columns:

```wireframe 80x5 id=counter-80
▌Rotate keys                                                                 13▐

 Rotate the signing keys!                                                     0

 Rotate the signing keys now                                                 +3
```

```text
Callouts (80x5, 0-based):
1. r0 c77-c78 Counter -- characters left, `secondary`
2. r2 c77-c78 Counter -- none left, still `secondary`
3. r4 c77-c78 Counter -- three past the limit, `error`
```

```text
── chars ──
▌Rotate keys                                                                 13▐

 Rotate the signing keys!                                                     0

 Rotate the signing keys now                                                 +3
── style ──
FpppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssddF

sppppppppppppppppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssds

spppppppppppppppppppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssEEs
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
F  fg=focus bg=surface bold -- the focused edge
E  fg=error bg=surface -- the invalid edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
```

At 40 columns:

```wireframe 40x5 id=counter-40
▌Rotate keys                         13▐

 Rotate the signing keys!             0

 Rotate the signing keys now         +3
```

```text
Callouts (40x5, 0-based):
1. r0 c37-c38 Counter -- characters left, `secondary`
2. r2 c37-c38 Counter -- none left, still `secondary`
3. r4 c37-c38 Counter -- three past the limit, `error`
```

### Ring

`.field`, at rest, focused and invalid.

At 80 columns:

```wireframe 80x9 id=ring-80
╭──────────────────────────────────────────────────────────────────────────────╮
│Search rows                                                                ⌘ F│
╰──────────────────────────────────────────────────────────────────────────────╯
┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃alice                                                                        ⊗┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
╭──────────────────────────────────────────────────────────────────────────────╮
│alice!                                                                        │
╰──────────────────────────────────────────────────────────────────────────────╯
```

```text
Callouts (80x9, 0-based):
1. r0-r2 c0-c79 Ring -- rounded, in `border`, no fill inside
2. r3-r5 c0-c79 Ring -- heavy, in `accent`, bold
3. r6-r8 c0-c79 Ring -- rounded, in `error`
```

```text
── chars ──
╭──────────────────────────────────────────────────────────────────────────────╮
│Search rows                                                                ⌘ F│
╰──────────────────────────────────────────────────────────────────────────────╯
┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃alice                                                                        ⊗┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
╭──────────────────────────────────────────────────────────────────────────────╮
│alice!                                                                        │
╰──────────────────────────────────────────────────────────────────────────────╯
── style ──
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
lhhhhhhhhhhh...............................................................hhhhl
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
F.....X......................................................................hhF
FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF
eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
e..............................................................................e
eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
── legend ──
.  default
F  fg=accent bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
h  fg=secondary -- secondary text off the well
e  fg=error -- the error
l  fg=border -- a hairline or divider
```

At 40 columns:

```wireframe 40x9 id=ring-40
╭──────────────────────────────────────╮
│Search rows                        ⌘ F│
╰──────────────────────────────────────╯
┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
┃alice                                ⊗┃
┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
╭──────────────────────────────────────╮
│alice!                                │
╰──────────────────────────────────────╯
```

```text
Callouts (40x9, 0-based):
1. r0-r2 c0-c39 Ring -- rounded, in `border`, no fill inside
2. r3-r5 c0-c39 Ring -- heavy, in `accent`, bold
3. r6-r8 c0-c39 Ring -- rounded, in `error`
```

## Key table

A focused input gets a key before the program does. Tab and Shift-Tab are the graph's and never reach it: they move focus. A key with no row here goes on to the views around the input and then to the program. A disabled input has no focus, so it takes no key, and its buttons are disabled with it.

| Key                                     | Precondition                                                                       | Effect                                                                                                                  | Consumed |
| --------------------------------------- | ---------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- | -------- |
| printable character, Space              | focused, not read-only                                                             | writes text via binding: replaces the selection, or inserts at the cursor; moves cursor past it                         | yes      |
| Backspace                               | focused, not read-only                                                             | writes text via binding without the selection, or without the character before the cursor                               | yes      |
| Delete                                  | focused, not read-only                                                             | writes text via binding without the selection, or without the character at the cursor                                   | yes      |
| ←, →                                    | focused                                                                            | moves cursor by one character; with a selection, to its start or end; clears anchor                                     | yes      |
| →                                       | focused, cursor at the end, ghost given                                            | writes text via binding with the ghost added; moves cursor to the end                                                   | yes      |
| Alt-←, Alt-→, Ctrl-←, Ctrl-→            | focused                                                                            | moves cursor by one word; clears anchor                                                                                 | yes      |
| Home, End, Ctrl-a, Ctrl-e               | focused                                                                            | moves cursor to the start or the end; clears anchor                                                                     | yes      |
| Shift with ←, →, Home or End            | focused                                                                            | sets anchor if nil, then moves cursor                                                                                   | yes      |
| Ctrl-w, Alt-Backspace                   | focused, not read-only                                                             | writes text via binding without the word before the cursor                                                              | yes      |
| Ctrl-u, Ctrl-k                          | focused, not read-only                                                             | writes text via binding without what is before, or after, the cursor                                                    | yes      |
| Shift with Alt- or Ctrl-←, →            | focused                                                                            | sets anchor if nil, then moves cursor by one word (owner to weigh)                                                      | yes      |
| Alt-b, Alt-f                            | focused                                                                            | as Alt-← and Alt-→ (owner to weigh)                                                                                     | yes      |
| Ctrl-Home, Ctrl-End                     | focused                                                                            | moves cursor to the start or the end of the text; with Shift, sets anchor if nil first (owner to weigh)                 | yes      |
| Shift-Backspace                         | focused, not read-only                                                             | as Backspace (owner to weigh)                                                                                           | yes      |
| Ctrl-Backspace                          | focused, not read-only                                                             | as Alt-Backspace (owner to weigh)                                                                                       | yes      |
| Alt-d, Alt-Delete, Ctrl-Delete          | focused, not read-only                                                             | writes text via binding without the word after the cursor (owner to weigh)                                              | yes      |
| Ctrl-r                                  | focused, `secret`                                                                  | flips shown                                                                                                             | yes      |
| Cmd-c, Alt-w, Ctrl-Shift-c, Ctrl-Insert | focused, text selected, not `secret`                                               | copies the selection, which stays selected                                                                              | yes      |
| Cmd-x, Ctrl-x, Shift-Delete             | focused, text selected, not `secret`, not read-only, no `mode` but `INSERT`        | copies the selection and, where the copy is taken, writes text via binding without it; moves cursor to where it was     | yes      |
| Ctrl-c                                  | focused, text selected                                                             | copies the selection, which stays selected; in a `secret` copies nothing                                                | yes      |
| a repeat of a key that cuts             | focused, nothing selected, not `secret`, not read-only, no `mode` but `INSERT`     | none, so a held key cuts once and goes no further                                                                       | yes      |
| the keys that copy or cut               | focused, nothing selected, not the repeat above                                    | none; they go on, so Ctrl-c still quits a program, also from a dialog                                                   | no       |
| Ctrl-Shift-z, Ctrl-_                    | focused, an edit to take back, not `secret`, not read-only, no `mode` but `INSERT` | [takes back](#undo) the last step: writes text via binding without it; puts cursor and anchor where they were before it | yes      |
| Ctrl-y                                  | focused, a step taken back, not `secret`, not read-only, no `mode` but `INSERT`    | makes that step again: writes text via binding with it; puts cursor where it was after it (owner to weigh)              | yes      |
| a repeat of the key that undid or redid | focused, no step left, not `secret`, not read-only, no `mode` but `INSERT`         | none, so a held key stops at the last step and goes no further                                                          | yes      |
| the keys that undo or redo              | focused, otherwise                                                                 | none; the program's own undo can take them                                                                              | no       |
| ↑, ↓                                    | focused, `stepper`, not read-only                                                  | sends `action` `inc` or `dec`                                                                                           | yes      |
| ↑, ↓                                    | focused, no `stepper`                                                              | none; a list under a filter can take them                                                                               | no       |
| Enter                                   | focused, `onSubmit` given                                                          | calls `onSubmit`; the text is not changed                                                                               | yes      |
| Enter                                   | focused, no `onSubmit`                                                             | none; the form around it can submit                                                                                     | no       |
| Esc                                     | focused, `clear`, not read-only, text given                                        | writes text via binding, now empty; sends `action` `clear`                                                              | yes      |
| Esc                                     | focused, otherwise                                                                 | none; the screen can close                                                                                              | no       |
| Tab, Shift-Tab                          | always                                                                             | the graph moves focus                                                                                                   | yes      |

**Copying and cutting.** The text stays selected after a copy, and a cut is one edit. A read-only input copies and does not cut. The keys that copy work in every `mode`, Ctrl-c among them, so a selection on show never lets Ctrl-c end the program; the keys that cut are the program's outside `INSERT`, as the other keys that edit are. (owner to weigh) A cut leaves nothing selected, so where the text can be cut the repeats of a held cut key are taken and do nothing, and none presses a button or reaches the program. A terminal that sends repeats as plain presses cannot be helped: the second press finds nothing selected and goes on. An input writes the clipboard through its host, and a terminal program's host takes text only where the program's configuration enables writing (`clipboardWriting`, off by default) and the text is within its limit; refused, a copy does nothing and a cut leaves the text. A terminal may keep a key for itself: many pass neither Cmd-c nor Ctrl-Shift-c on, and on a Mac Alt-w arrives only where the terminal sends Option as Alt. Without the kitty keyboard protocol Ctrl-Shift-c arrives as Ctrl-c, which copies too. Some terminals ignore the request to set the clipboard (Terminal.app does), and the input cannot tell, so a cut there takes the text out though the clipboard has not changed.

A read-only input is a focus stop: it shows its cursor and moves and selects as any other does, and the keys that edit go on to the program. The keys its buttons declare are the [buttons'](button.md#keys) and are offered while the input or a view inside it has focus. The key of a button a program attaches comes before the input's own, Enter with `onSubmit` too; while that button is disabled the key goes on to the program. A key that types a character is always the text's, Tab and Shift-Tab always move the focus, and no button shows one of these. Of several enabled buttons on one key the first takes it, and only it shows the key. Backspace at the start and Delete at the end are taken and change nothing, so a held key never turns into the program's. With focus it draws the two solid ends and no fill: a text that can only be read has no well.

### Undo

Ctrl-Shift-z takes back what a person did to the text, a step at a time. Ctrl-z pauses the program and is never the input's. A terminal without the kitty keyboard protocol sends Ctrl-Shift-z as Ctrl-z, so Ctrl-_ does the same.

A step is what a person thinks of as one act:

- a run of typing, up to a move of the cursor, a press, a deletion, a line break, the loss of focus, or a new word after blanks;
- a run of characters deleted one after another with Backspace or Delete;
- each of these by itself: a paste, a cut, a ghost accepted, text typed over a selection, a deletion of a selection, a word or a line, a clear, and a line break.

Undo goes through the binding as any other edit does, and brings the cursor into view. An edit after an undo drops the steps taken back, so Ctrl-y has nothing to make again. The key whose press undid or redid a step is the input's until it is let go, whether its modifiers go up before it or after; with no step at its press, all of it is the program's. Another key let go meanwhile goes where it would without the held one.

The history fits one text only, the one its last edit made, and is never applied to another. When the program answers an edit with a text of its own, such as the same in capitals or cut to a length, or changes the text at any other time, the history is dropped, and the next edit starts a new one. An input whose program rewrites every edit has no undo. A text counts by its bytes: a program that composes accents and answers with the same letters in other bytes drops the history too, and undo goes back to that answer. When the program refuses an edit, the text is the one from before it, and the history is too. When it refuses an undo, the history is dropped, so the key goes back to the program.

An input knows its text and not whose it is. A program that shows another record in the same input gives it an identity of its own with `.id(record)`; without one, a record whose text is the same as the last one's gets that one's undo.

A clear is a step once the text is empty, whether the input wrote it through its binding or the program answered with it.

A `secret` keeps no history: a password deleted is gone, and cannot be brought back and revealed by the next person at the keyboard.

These keys are not in the key legend, as the keys that move by a word are not. A program that lists its keys in a help page names them there. The legend leaves out a program's own undo on the same key while the input with focus has a step to take back, since the key then takes back that step, and lists it again when there is none. (owner to weigh) The alternative lists `undo` while there is a step, which moves the legend's other entries with the first letter typed.

## Paste-input contract

The focused input takes a paste as a single edit. Each line break in it, `\r\n` counted once, becomes one space; then the text replaces the selection or goes in at the cursor, and the cursor ends after it. A paste never submits. A read-only input passes it on, except that a read-only secret takes it and does nothing, so that no trace holds it. Text from an input method or dictation arrives as typed characters.

## Mouse table

| Event            | Region             | Precondition                       | Effect                                                                                                                                                                  | Consumed |
| ---------------- | ------------------ | ---------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click            | Text line          | enabled                            | the graph moves focus here; moves cursor to the character pressed, or the end; clears anchor                                                                            | yes      |
| click with Shift | Text line          | enabled, the terminal passes it on | the graph moves focus here; moves cursor to the character pressed; sets anchor if nil                                                                                   | yes      |
| click            | Edge, Prefix, Icon | enabled                            | the graph moves focus here; moves cursor to the start or, at the end of the well, to the end                                                                            | yes      |
| click            | Suffix, Unit       | enabled                            | the graph moves focus here; moves cursor to the end                                                                                                                     | yes      |
| click            | Clear              | drawn                              | the graph moves focus here; writes text via binding, now empty; sends `action` `clear`                                                                                  | yes      |
| click            | Reveal             | enabled                            | the graph moves focus here; flips shown                                                                                                                                 | yes      |
| click            | Stepper            | enabled, not read-only             | the graph moves focus here; sends `action` `inc` on the `˄` half, `dec` on the `˅` half                                                                                 | yes      |
| click            | Buttons            | as [Button](button.md#mouse-table) | runs its action; a host's goes out as `action`                                                                                                                          | yes      |
| click            | Well               | disabled                           | none                                                                                                                                                                    | no       |
| double-click     | Text line          | enabled                            | selects the word pressed                                                                                                                                                | yes      |
| triple-click     | Text line          | enabled                            | selects the whole text                                                                                                                                                  | yes      |
| drag             | Text line          | enabled, from a press on the line  | selects from the press to the character under the pointer, by whole words if a second click began it and over everything if a third did; the line scrolls to the cursor | yes      |
| wheel-up         | Well               | always                             | none; the view around it scrolls                                                                                                                                        | no       |
| wheel-down       | Well               | always                             | none; the view around it scrolls                                                                                                                                        | no       |

Clear, Reveal and Stepper act when the pointer is let go on the part it pressed, as [buttons](../guide.md#letting-go-on-a-button) do, so dragging off takes the press back; the press on Clear moves focus. Everywhere else in the well the press acts.

**Selecting.** A press puts the cursor before a character, and a drag selects from there to before the character under the pointer, so a selection never takes part of a grapheme, of a wide character, or of what `decor` hides. A drag past an end of the line moves the cursor on with each pointer event, and the line scrolls as far as the cursor needs. The input holds the pointer from the press to the release: a drag that leaves it still selects, and no scroll view around it scrolls. A drag that starts beside the text line, on an edge, an affix, a mark or a button, selects nothing. Words are the ones the word keys use, and a double click between two takes what lies between them. A secret's dots show no words, so a double click takes all of them. Shift with a press reaches the program only from a terminal that does not keep it for its own selection. A disabled input selects nothing.

The well has no hover look. The buttons after it, and Clear, Reveal and Stepper in it, underline as a [Button](button.md#mouse-table) does. (owner to weigh) The alternative gives the well the `hover` fill, which without colour is an underline along the whole text.

On a phone a tap is a click. The whole row takes it, so a finger that lands on an edge or an affix still starts editing. The clear mark is pressed through its glyph and the blank cell each side of it, the stepper's halves are three cells each, and the reveal word is six. Opening the phone's keyboard is the terminal app's to do; the terminal's cursor in the text line is what tells it where typing goes. The row above and below an input is not part of it, whatever `buttonPressArea(_:)` says.

## Colour

| Part                                     | At rest                    | Focused                    | Invalid                            | Disabled   |
| ---------------------------------------- | -------------------------- | -------------------------- | ---------------------------------- | ---------- |
| well                                     | `surface`                  | `surface`                  | `surface`                          | `surface`  |
| edges                                    | blank                      | `▌` `▐` `focus`, bold      | `│` `error`; focused, `▌` `▐` bold | blank      |
| value                                    | `primary`                  | `primary`                  | `primary`                          | `disabled` |
| placeholder, prompt, affixes, unit, hint | `secondary`                | `secondary`                | `secondary`                        | `disabled` |
| dividers                                 | `border`                   | `border`                   | `border`                           | `disabled` |
| selection                                | not drawn                  | `selection.fill`           | `selection.fill` while focused     | not drawn  |
| counter                                  | `secondary`; past, `error` | `secondary`; past, `error` | `secondary`; past, `error`         | `disabled` |

In ASCII and without colour a disabled input's edges are `[` and `]`, in `disabled`. The reason under a disabled input is `disabled` and italic.

A focused well keeps its fill, and only it has solid ends: in a form, a well without its fill would make its filled neighbour look like the selected one. The cursor, the selection, the placeholder, a suggestion and the affixes all stand on `surface`. The value never turns `error`: it is the person's text, and the edges and the [Field's](field.md) message say what is wrong with it.

## Degradation

- **`NO_COLOR`**, and the light `slots` tier, have no `surface`. The edges at rest are `│`, in `border` where there is colour, so the well keeps its extent; focused they are the half blocks `▌` and `▐`, bold, as with a fill. Invalid and at rest look alike there, and the Field's `✘` tells them apart. The selection is reversed. Disabled is dim: without colour it stands between `[` and `]`, and on the light `slots` tier the edges stay `│`, in `disabled`. The columns never move.

```wireframe 40x15 id=looks-no-colour-40
│booking-api                           │

│Service name                          │

▌booking-api                           ▐

▌Service name                          ▐

│booking api                           │

▌booking api                           ▐

[booking-api                           ]

 booking-api
```

```text
Callouts (40x15, 0-based):
1. r0 At rest -- `│` edges stand for the fill
2. r4 Focused -- `▌` and `▐` edges
3. r8 Invalid -- as at rest; the message under it says so
4. r12 Disabled -- `[` `]`, dim
5. r14 Read-only -- no edges
```

- **ASCII.** The edges of an invalid field are `|`, and focus is `>` at the start and `<` at the end, bold: a bold `|` looks like `|`, and `[` `]` mean disabled. `…` is `...`; a secret's dots are `*`; the icons and keys take their ASCII forms or none, and a button that has only an icon shows its title where the icon has no ASCII form. `˄` and `˅` are `^` and `v`, and the clear mark is `x`. The ring is `+`, `-` and `|`, bold while focused.

```wireframe 40x15 id=addons-ascii-40
 [/] alice                            x

 4096                     bytes | ^ | v

 https://|& api.example  |.com  [^ Open]

 **************       | Show  [Copy key]

 vk-test-7b3d5e                  | Hide

 Summarize the logs
   [Send  enter] [!!] [Stop  esc] [Save]
                 [Fast] [| Run] [Delete]

 [/] Search                         esc
```

```text
Callouts (40x15, 0-based):
1. r0 c1-c3 Icon -- `search`
2. r0 c37-c38 Clear
3. r2 c32-c38 Stepper
4. r6 c1-c11 Secret
5. r6 c30-c39 Buttons -- `copy` has no ASCII form, so its title stands for it
```

```wireframe 40x15 id=looks-ascii-40
 booking-api

 Service name

>booking-api                           <

>Service name                          <

|booking api                           |

>booking api                           <

[booking-api                           ]

 booking-api
```

```text
Callouts (40x15, 0-based):
1. r4 Focused -- `>` `<` in `focus`, bold
2. r8 Invalid -- `|` in `error`
3. r12 Disabled -- `[` `]`, which the fill alone would not tell from rest
```

- **ASCII without colour.** The edges at rest and invalid are `|`, and focus is `>` and `<`, bold.
- **No room.** Under 12 cells the text line keeps shrinking with the edges in place; at three cells and under only the text line draws. An input given no row draws nothing and takes no focus.

## Deferred post-1.0

- **Colours of a language.** `lang` waits for the highlighter that [Code](code.md) waits for, and will draw as it does.
- **Keeping focus elsewhere.** A press on Reveal or the Stepper gives the input focus, as a press anywhere in a view that takes focus does.
- **Scrolling to the cursor.** An input scrolled out of sight keeps focus and takes what is typed, with no cursor on the screen, and typing does not scroll it back.

## Open questions

- **Ctrl chords.** Proposed: Ctrl-a, Ctrl-e, Ctrl-u, Ctrl-k and Ctrl-w edit, as every shell does, so a program cannot use them while an input has focus. (owner to weigh) The alternative takes only Ctrl-u and Ctrl-w, which [MultiPicker's](../widgets/multi-picker.md) draft line uses.
- **Ctrl-r for a secret.** Proposed, since the reveal word is otherwise the pointer's alone. (owner to weigh) The alternative makes the word a focus stop after the input, one more Tab in every form with a secret.
- **Esc clears.** Proposed: while `clear` is set and there is text, the first Esc clears and the next closes the screen. (owner to weigh) The alternative leaves Esc to the screen and clears with Ctrl-u.
