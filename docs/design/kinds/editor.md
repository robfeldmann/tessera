---
kind: view
status: implemented
wire: editor
swift: Editor
page: Input
group: fields
milestone: 3
cells: drawn
described: true
props:
- actions
- anchor
- buttons
- cursor
- decor
- disabled
- followCursor
- ghost
- gutter
- hidden
- highlight
- lang
- maxLines
- mode
- nowrap
- placeholder
- prompt
- readonly
- sendable
- text
- topline
- typeahead
- variant
- virt
---

# Editor

A text field of several lines: a note, a message, a snippet of code.

TSP reference: `elements/input.md#editor`.

## Anatomy

An editor is an [Input](input.md) that wraps and grows. The well, its edges, the cursor, the placeholder and the looks at rest, focused, invalid, disabled and read-only are the input's; this page gives what several rows add.

The look is a style, set by `.editorStyle(_:)` on one editor or on every editor in a view. The default, `.automatic`, is the well and sends no `variant`; `.well` and `.field` send their own names.

```wireframe 48x4 id=anatomy
▌1 Rename greet to welcome.                   █▐
▌2 Keep the old name as an alias.             █▐
▌3 Update the tests.                          │▐
 INSERT                                ▐Send  ⏎▌
```

```text
Callouts (48x4, 0-based):
1. r0-r2 c0-c47 Well -- the editor's rows, edges included
2. r0-r2 c0 Edge -- on every row; the last cell of each row is the other one
3. r0 c1-c2 Gutter -- `gutter`, `secondary`, on the first row of each line
4. r0-r2 c3-c45 Text -- the lines, wrapped by word; the terminal's cursor is at r1 c32
5. r0-r2 c46 Scroll indicator -- only while there are more rows than `maxLines`
6. r3 c1-c6 Mode chip -- `mode`, first on the line below the well
7. r3 c39-c47 Buttons -- right-aligned in the same row, each drawn as a [Button](button.md)
```

```text
── chars ──
▌1 Rename greet to welcome.                   █▐
▌2 Keep the old name as an alias.             █▐
▌3 Update the tests.                          │▐
 INSERT                                ▐Send  ⏎▌
── style ──
FddppppppppppppppppppppppppsssssssssssssssssssrF
FddpppppppppppppppppppppppppppppXsssssssssssssrF
FddpppppppppppppppppsssssssssssssssssssssssssslF
hhhhhhh................................ACCCCKKKA
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
h  fg=secondary -- secondary text off the well
l  fg=border bg=surface -- a hairline or divider
A  fg=accent -- caps, icons and marks in `accent`
C  fg=contrast bg=accent bold -- the label of a primary button
K  fg=contrast bg=accent -- its key
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
r  fg=accent bg=surface
```

### Shape

| Part             | Drawing                                                                                 | Drawn while                                                  |
| ---------------- | --------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| prompt           | as given, `secondary`, on the first row; the others are indented                        | there is no `gutter`                                         |
| gutter           | the line's string, `secondary`; blank on a wrapped row                                  | always                                                       |
| virtual text     | `virt`, `secondary`, after the last character of its line                               | always; it is not text and takes no cursor                   |
| ghost            | `secondary`, after the cursor                                                           | focused, the cursor at the end of the text, nothing selected |
| `decor`          | the span's [text token](text.md#drawing) over the characters; `hide` draws none of them | always                                                       |
| scroll indicator | an `accent` `█` on a `border` `│`, in the cell before the end edge                      | the text has more rows than are shown                        |
| mode chip        | `mode` as given: `INSERT` `secondary`, any other `accent`                               | `mode`                                                       |
| buttons          | [Buttons](button.md) one cell apart, right-aligned                                      | always                                                       |

- **Wrapping.** A line wraps between words, at one cell less than the row, so the cursor after a full row has a cell to be on and focus never reflows the text. The blanks at a break are not drawn. A word longer than a row starts a row of its own and breaks between characters, as [Text](text.md) wraps it. Spaces before such a word at the start of a line keep a row of their own, so the person typing them sees the cursor behind them. `nowrap` cuts each line at the row's end instead and scrolls all rows sideways with the cursor.
- **A ghost's rows.** Where the editor accepts typing, its height counts the text and the ghost together, wherever the cursor is, focused or not, so neither taking focus nor moving the cursor moves anything below it. The ghost's cells are blank without focus, with the cursor before the end of the text, and while text is selected. (owner to weigh) The alternative to the first two gives the ghost its rows only while it draws, which leaves no blank rows and moves everything below on focus or on ←. The alternative for a selection keeps the ghost drawn after selected text.
- **Height.** An editor grows with its text and never drops below one row. `maxLines` caps it; it then shows the rows around the cursor, moving by the fewest rows that keep it in sight, and gives one column to the scroll indicator. A height given by a frame does the same.
- **Whose scroll it is.** With `topline` the program says which line is first and the cursor moves nothing. With `followCursor = false` and no `topline` the rows stay where they are until the wheel moves them.
- **The row under the well** holds the mode chip, the counter of a `characterLimit` and the buttons, in that order, and is drawn only when there is one of them. The counter says how many characters are left, `secondary`, and past the limit how many are too many, `error`. Buttons wider than the row wrap between whole buttons. They stay outside the well so a default button keeps its `surface` caps apart from the fill.
- **Ring.** `.field` frames the rows in a rounded ring with no fill, heavy while focused. Given fewer than three rows, or fewer than four with its buttons inside, it draws no ring. The default and `.well` have no ring.
- **Code.** `lang` names the language of the text, whose colours are [deferred](#deferred-post-10); `highlight` false keeps them off. `decor` draws over the text.
- **Hidden text.** A range `decor` hides is not on the screen: the cursor steps over it, and an edit that leaves some of the text keeps it. An editor that shows nothing holds nothing once a person deletes in it, by the rule an [Input](input.md#anatomy) keeps for its line.
- `hidden` draws nothing, takes no room and is no focus stop. `sendable`, `typeahead` and `actions` draw nothing.
- **Too narrow.** Under 24 cells the gutter drops, then the prompt. The least width an editor is useful at is 16 cells.

## State model

| State         | Owner       | Type               | Reset or clamp rule                                                                                                                   |
| ------------- | ----------- | ------------------ | ------------------------------------------------------------------------------------------------------------------------------------- |
| text          | Binding     | `Binding<String>`  | app-owned; every accepted edit writes it at once; line breaks are `\n`                                                                |
| cursor        | NodeState   | `Int`, characters  | clamps to the text on every update, onto a character boundary; the `cursor` prop moves it when the prop changes                       |
| anchor        | NodeState   | `Int?`, characters | clamps as the cursor does; nil when nothing is selected; a press with Shift and a drag set it, as in an [Input](input.md#state-model) |
| goal column   | NodeState   | `Int?`, cells      | set by the first of a run of ↑ and ↓, kept over shorter lines; nil after any other key, press or edit                                 |
| history       | NodeState   | the edits          | as an [Input's](input.md#state-model); [dropped](input.md#undo) when the text is not the one the last edit made                       |
| reveal offset | NodeState   | `Int`, rows        | clamps on every layout to the rows there are, by the least move that shows the cursor; replaced by `topline` when given               |
| side offset   | NodeState   | `Int`, cells       | with `nowrap`, clamps as an input's reveal offset does; 0 otherwise                                                                   |
| rows          | derived     | `[Range<Int>]`     | the wrapped rows, recomputed when the text or the width changes; only the changed lines wrap again                                    |
| focused       | Environment | `Bool`             | read from the graph                                                                                                                   |
| enabled       | Environment | `Bool`             | false, or the `disabled` prop, draws the disabled look and takes the editor out of the focus order                                    |
| invalid       | Environment | `Bool`             | set by the [Field](field.md) around it while it has an error                                                                          |

When the program changes the text, for example to group the digits of a number, the cursor stays after the letter or digit it stood after, and a cursor at the end with nothing selected stays at the end. A selection stays on its text when the program appends text, and when it drops lines from the start as it appends others.

The program hears of an edit by its binding changing, and by an event of `submit` for the key that sends and `action` for a button a host sent. A button a program attaches with `buttons { }` runs its own action. An editor has no other data of its own.

Over a constant binding nothing typed could be kept, so the editor shows its text and takes no focus, key, paste or press. The wheel still scrolls it, and the buttons attached to it still take presses and keep their keys. A read-only editor over a constant binding writes nothing, so it is a focus stop as any read-only editor is: `readonly` is how to let a person select, copy and scroll constant text.

## States

The states of the catalogue, then the looks a form needs. A state whose cursor matters is drawn with focus. Every state is drawn at 80 and 40 columns; the styled grid of a 40-column drawing is left out where it adds nothing to the one at 80.

### default

Every look in one column, the first one focused, and a composer under them. A hidden editor among them draws nothing.

At 80 columns:

```wireframe 80x26 id=default-80
▌> Post the changelog after @review                                            ▐

╭──────────────────────────────────────────────────────────────────────────────╮
│Write a reply, Enter to send                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯
                                                                   ▐+▌ ▐Send  ⏎▌

 2 | print(total)                                                             │
 3 |                                                                          █

 Ship the notes to the teamm.

 $ pnpm test

 git status
 INSERT

 git status
 NORMAL

 Two files changed, one test added.

╭──────────────────────────────────────────────────────────────────────────────╮
│> Summarize the failing test                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯
                                                     ▐+▌ ❐ [✘] ▐⠋ Run▌ ▐Send  ⏎▌
```

```text
Callouts (80x26, 0-based):
1. r0 c1-c2 Prompt -- `secondary`; rows after the first start under the text, not under it
2. r0 c28-c34 Selection -- `selection.fill`, over the `accent` range `decor` gives
3. r2-r4 c0-c79 Ring -- `variant = "field"`, rounded, in `border`
4. r3 c1-c13 Placeholder -- `secondary`
5. r5 c67-c79 Buttons -- under the well, right-aligned, each drawn as a [Button](button.md)
6. r7 c1-c4 Gutter -- `gutter`, `secondary`, before each line; `topline = 1` puts line 2 first, so line 1 and its `: integer` are out of sight
7. r7-r8 c78 Scroll indicator -- `maxLines` caps the rows at two of three; an `accent` thumb on a `border` track
8. r10 c23-c27 Typo -- `decor` with `typo`, underlined
9. r12 c1-c2 Prompt -- `secondary`
10. r15 c1-c6 Mode chip -- `mode`, under the well, `secondary`
11. r18 c1-c6 Mode chip -- `accent`: keys are commands, not text
12. r20 c1-c9 Text -- `readonly`: no fill and no edges
13. r25 c59-c61 Buttons -- `Stop` is disabled, `Run` is busy
```

```text
── chars ──
▌> Post the changelog after @review                                            ▐

╭──────────────────────────────────────────────────────────────────────────────╮
│Write a reply, Enter to send                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯
                                                                   ▐+▌ ▐Send  ⏎▌

 2 | print(total)                                                             │
 3 |                                                                          █

 Ship the notes to the teamm.

 $ pnpm test

 git status
 INSERT

 git status
 NORMAL

 Two files changed, one test added.

╭──────────────────────────────────────────────────────────────────────────────╮
│> Summarize the failing test                                                  │
╰──────────────────────────────────────────────────────────────────────────────╯
                                                     ▐+▌ ❐ [✘] ▐⠋ Run▌ ▐Send  ⏎▌
── style ──
FddppppppppppppppppppppppppsSSSSSSSXsssssssssssssssssssssssssssssssssssssssssssF

llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
lhhhhhhhhhhhhhhhhhhhhhhhhhhhh..................................................l
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
...................................................................cac.ACCCCKKKA

sddddppppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssbs
sddddsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssas

sppppppppppppppppppppppuuuuupsssssssssssssssssssssssssssssssssssssssssssssssssss

sddpppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

sppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
hhhhhhh

sppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss
AAAAAAA



llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
lhh............................................................................l
llllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllllll
.....................................................cac.A.xxx.AKKCCCA.ACCCCKKKA
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
b  fg=border bg=surface -- a divider in the well
a  fg=accent bg=surface -- an icon or an `accent` range
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
S  fg=primary bg=selection.fill -- the selected text
x  fg=disabled -- everything in a disabled control
h  fg=secondary -- secondary text off the well
l  fg=border -- a hairline or divider
A  fg=accent -- caps, icons and marks in `accent`
C  fg=contrast bg=accent bold -- the label of a primary button
K  fg=contrast bg=accent -- its key
c  fg=surface -- the caps of a default button
u  fg=primary bg=surface underline -- a typo
```

At 40 columns:

```wireframe 40x27 id=default-40
▌> Post the changelog after @review    ▐
▌                                      ▐

╭──────────────────────────────────────╮
│Write a reply, Enter to send          │
╰──────────────────────────────────────╯
                           ▐+▌ ▐Send  ⏎▌

 2 | print(total)                     │
 3 |                                  █

 Ship the notes to the teamm.

 $ pnpm test

 git status
 INSERT

 git status
 NORMAL

 Two files changed, one test added.

╭──────────────────────────────────────╮
│> Summarize the failing test          │
╰──────────────────────────────────────╯
             ▐+▌ ❐ [✘] ▐⠋ Run▌ ▐Send  ⏎▌
```

```text
Callouts (40x27, 0-based):
1. r0 c1-c2 Prompt -- `secondary`; rows after the first start under the text, not under it
2. r0 c28-c34 Selection -- `selection.fill`, over the `accent` range `decor` gives
3. r1 c3-c12 Ghost -- its cells, blank while text is selected
4. r3-r5 c0-c39 Ring -- `variant = "field"`, rounded, in `border`
5. r4 c1-c13 Placeholder -- `secondary`
6. r6 c27-c39 Buttons -- under the well, right-aligned, each drawn as a [Button](button.md)
7. r8 c1-c4 Gutter -- `gutter`, `secondary`, before each line; `topline = 1` puts line 2 first, so line 1 and its `: integer` are out of sight
8. r8-r9 c38 Scroll indicator -- `maxLines` caps the rows at two of three; an `accent` thumb on a `border` track
9. r11 c23-c27 Typo -- `decor` with `typo`, underlined
10. r13 c1-c2 Prompt -- `secondary`
11. r16 c1-c6 Mode chip -- `mode`, under the well, `secondary`
12. r19 c1-c6 Mode chip -- `accent`: keys are commands, not text
13. r21 c1-c9 Text -- `readonly`: no fill and no edges
14. r26 c19-c21 Buttons -- `Stop` is disabled, `Run` is busy
```

### typing

A draft, with the cursor at its end.

At 80 columns:

```wireframe 80x1 id=typing-80
▌Post the changelog                                                            ▐
```

```text
Callouts (80x1, 0-based):
1. r0 c1-c18 Text -- the draft
2. r0 c19 Cursor -- the cell after the last character
```

```text
── chars ──
▌Post the changelog                                                            ▐
── style ──
FppppppppppppppppppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x1 id=typing-40
▌Post the changelog                    ▐
```

```text
Callouts (40x1, 0-based):
1. r0 c1-c18 Text -- the draft
2. r0 c19 Cursor -- the cell after the last character
```

### typing-step-1

A suggestion after the cursor.

At 80 columns:

```wireframe 80x1 id=typing-step-1-80
▌Post the changelog after @review and tag it                                   ▐
```

```text
Callouts (80x1, 0-based):
1. r0 c1-c32 Text -- the draft
2. r0 c33 Cursor -- on the ghost's first cell, a blank
3. r0 c38-c43 Ghost -- `secondary`; → takes it
```

```text
── chars ──
▌Post the changelog after @review and tag it                                   ▐
── style ──
FppppppppppppppppppppppppppppppppXddddddddddsssssssssssssssssssssssssssssssssssF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
p  fg=primary bg=surface -- the value
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=typing-step-1-40
▌Post the changelog after @review and  ▐
▌tag it                                ▐
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c32 Text -- the draft
2. r0 c33 Cursor -- on the ghost's first cell, a blank
3. r1 c1-c6 Ghost -- `secondary`; → takes it
```

### typing-step-2

A full stop typed instead: the program drops the suggestion.

At 80 columns:

```wireframe 80x1 id=typing-step-2-80
▌Post the changelog after @review.                                             ▐
```

```text
Callouts (80x1, 0-based):
1. r0 c26-c33 Text -- the draft as typed
```

```text
── chars ──
▌Post the changelog after @review.                                             ▐
── style ──
FpppppppppppppppppppppppppppppppppXssssssssssssssssssssssssssssssssssssssssssssF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x1 id=typing-step-2-40
▌Post the changelog after @review.     ▐
```

```text
Callouts (40x1, 0-based):
1. r0 c26-c33 Text -- the draft as typed
```

### Composer

The `preview-` states are one composer: an editor over a bar with the key that sends. They are drawn with focus and the cursor at the end of the draft.

### preview-empty

Nothing typed.

At 80 columns:

```wireframe 80x2 id=preview-empty-80
▌What are we cooking?                                                          ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c11 Placeholder -- `secondary`; the cursor is on its first cell
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌What are we cooking?                                                          ▐
                                                                              ⏎
── style ──
FXdddddddddddddddddddssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=preview-empty-40
▌What are we cooking?                  ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c11 Placeholder -- `secondary`; the cursor is on its first cell
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-ghost

A command, with its argument suggested.

At 80 columns:

```wireframe 80x2 id=preview-ghost-80
▌/git-sync [base branch]                                                       ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c9 Text -- the command and a blank
2. r0 c11-c23 Ghost -- `secondary`; the cursor is on its `[`
3. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌/git-sync [base branch]                                                       ▐
                                                                              ⏎
── style ──
FpppppppppsXddddddddddddsssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
d  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

At 40 columns:

```wireframe 40x2 id=preview-ghost-40
▌/git-sync [base branch]               ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c9 Text -- the command and a blank
2. r0 c11-c23 Ghost -- `secondary`; the cursor is on its `[`
3. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-one-line

One line.

At 80 columns:

```wireframe 80x2 id=preview-one-line-80
▌Rename greet to welcome in src/greet.py                                       ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 Text -- one row
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Rename greet to welcome in src/greet.py                                       ▐
                                                                              ⏎
── style ──
FpppppppppppppppppppppppppppppppppppppppXssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x3 id=preview-one-line-40
▌Rename greet to welcome in            ▐
▌src/greet.py                          ▐
                                      ⏎
```

```text
Callouts (40x3, 0-based):
1. r0 Text -- the first row; the break is before a word that does not fit
2. r2 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-few-lines

Three lines, as tall as the text.

At 80 columns:

```wireframe 80x4 id=preview-few-lines-80
▌Rename greet to welcome.                                                      ▐
▌Keep the old name as an alias.                                                ▐
▌Update the tests.                                                             ▐
                                                                              ⏎
```

```text
Callouts (80x4, 0-based):
1. r0-r2 Text -- one row a line
2. r2 c18 Cursor -- after the last character
3. r3 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Rename greet to welcome.                                                      ▐
▌Keep the old name as an alias.                                                ▐
▌Update the tests.                                                             ▐
                                                                              ⏎
── style ──
FppppppppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssF
FppppppppppppppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssF
FpppppppppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x4 id=preview-few-lines-40
▌Rename greet to welcome.              ▐
▌Keep the old name as an alias.        ▐
▌Update the tests.                     ▐
                                      ⏎
```

```text
Callouts (40x4, 0-based):
1. r0-r2 Text -- one row a line
2. r2 c18 Cursor -- after the last character
3. r3 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-beyond-max-lines

Nine lines in an editor capped at five.

At 80 columns:

```wireframe 80x6 id=preview-beyond-max-lines-80
▌4. Update the README example                                                 │▐
▌5. Run the suite with coverage                                               │▐
▌6. Check the docs build                                                      │▐
▌7. Bump the version                                                          █▐
▌8. Write the changelog entry                                                 █▐
                                                                              ⏎
```

```text
Callouts (80x6, 0-based):
1. r0-r4 Text -- the last five rows, since the cursor is at the end
2. r0-r4 c78 Scroll indicator -- the thumb at the end of its track
3. r5 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌4. Update the README example                                                 │▐
▌5. Run the suite with coverage                                               │▐
▌6. Check the docs build                                                      │▐
▌7. Bump the version                                                          █▐
▌8. Write the changelog entry                                                 █▐
                                                                              ⏎
── style ──
FppppppppppppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssslF
FppppppppppppppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssslF
FpppppppppppppppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssslF
FpppppppppppppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssAF
FppppppppppppppppppppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssAF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
l  fg=border bg=surface -- a hairline or divider
A  fg=accent bg=surface -- caps, icons and marks in `accent`
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x6 id=preview-beyond-max-lines-40
▌4. Update the README example         │▐
▌5. Run the suite with coverage       │▐
▌6. Check the docs build              │▐
▌7. Bump the version                  █▐
▌8. Write the changelog entry         █▐
                                      ⏎
```

```text
Callouts (40x6, 0-based):
1. r0-r4 Text -- the last five rows, since the cursor is at the end
2. r0-r4 c38 Scroll indicator -- the thumb at the end of its track
3. r5 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-long-unbroken-path

A path with no blank to break at.

At 80 columns:

```wireframe 80x4 id=preview-long-unbroken-path-80
▌Open                                                                          ▐
▌/Users/example/projects/greeting-service/packages/core/src/templates/localize ▐
▌d/ja/welcome-message-template-with-a-very-long-name.json                      ▐
                                                                              ⏎
```

```text
Callouts (80x4, 0-based):
1. r1 Text -- the path starts a row of its own and breaks between characters
2. r2 Text -- the end of the path
```

```text
── chars ──
▌Open                                                                          ▐
▌/Users/example/projects/greeting-service/packages/core/src/templates/localize ▐
▌d/ja/welcome-message-template-with-a-very-long-name.json                      ▐
                                                                              ⏎
── style ──
FppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
FpppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppsF
FppppppppppppppppppppppppppppppppppppppppppppppppppppppppXsssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x6 id=preview-long-unbroken-path-40
▌Open                                  ▐
▌/Users/example/projects/greeting-serv ▐
▌ice/packages/core/src/templates/local ▐
▌ized/ja/welcome-message-template-with ▐
▌-a-very-long-name.json                ▐
                                      ⏎
```

```text
Callouts (40x6, 0-based):
1. r1 Text -- the path starts a row of its own and breaks between characters
2. r4 Text -- the end of the path
```

### preview-readonly

`readonly`: no fill and no edges.

At 80 columns:

```wireframe 80x2 id=preview-readonly-80
 Rename greet to welcome
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c12 Text -- `primary`; with focus the terminal's cursor shows in it
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
 Rename greet to welcome
                                                                              ⏎
── style ──

.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
```

At 40 columns:

```wireframe 40x2 id=preview-readonly-40
 Rename greet to welcome
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c12 Text -- `primary`; with focus the terminal's cursor shows in it
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-not-sendable, preview-sendable

`sendable` tells the program's side whether a send can be taken and draws nothing, so both draw as below.

At 80 columns:

```wireframe 80x2 id=preview-sendable-80
▌Rename greet to welcome                                                       ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c23 Text -- the draft
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Rename greet to welcome                                                       ▐
                                                                              ⏎
── style ──
FpppppppppppppppppppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=preview-sendable-40
▌Rename greet to welcome               ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c23 Text -- the draft
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-typeahead

Text typed before the program reads it draws as any other.

At 80 columns:

```wireframe 80x2 id=preview-typeahead-80
▌git sta                                                                       ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c7 Text -- the draft
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌git sta                                                                       ▐
                                                                              ⏎
── style ──
FpppppppXssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=preview-typeahead-40
▌git sta                               ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c7 Text -- the draft
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-mention-decor

A file named in the draft.

At 80 columns:

```wireframe 80x2 id=preview-mention-decor-80
▌Explain @src/greet.py to me                                                   ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c9-c21 Decoration -- `accent` and bold
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Explain @src/greet.py to me                                                   ▐
                                                                              ⏎
── style ──
FpppppppsMMMMMMMMMMMMMspppppXssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
M  fg=accent bg=surface bold -- an `accent` and `strong` range
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=preview-mention-decor-40
▌Explain @src/greet.py to me           ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c9-c21 Decoration -- `accent` and bold
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-non-latin

Wide characters, an emoji and a combining accent.

At 80 columns:

```wireframe 80x2 id=preview-non-latin-80
▌日本語で挨拶する関数を追加して 🚀 café                                        ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 Text -- two cells a character
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌日本語で挨拶する関数を追加して 🚀 café                                        ▐
                                                                              ⏎
── style ──
FppppppppppppppppppppppppppppppppppppppXsssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x3 id=preview-non-latin-40
▌日本語で挨拶する関数を追加して 🚀     ▐
▌café                                  ▐
                                      ⏎
```

```text
Callouts (40x3, 0-based):
1. r0 Text -- two cells a character; a row never ends in half of one
2. r2 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-shell-draft

A shell command: `decor` hides the `!` that made it one, and the cursor steps over it.

At 80 columns:

```wireframe 80x2 id=preview-shell-draft-80
▌git status --short                                                            ▐
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 c1-c18 Text -- the `!` before it is in the text and not drawn
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌git status --short                                                            ▐
                                                                              ⏎
── style ──
FppppppppppppppppppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssF
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x2 id=preview-shell-draft-40
▌git status --short                    ▐
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 c1-c18 Text -- the `!` before it is in the text and not drawn
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-disabled

`disabled`.

At 80 columns:

```wireframe 80x2 id=preview-disabled-80
 Rename greet to welcome
                                                                              ⏎
```

```text
Callouts (80x2, 0-based):
1. r0 Well -- the fill stays and the draft is `disabled`
2. r1 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
 Rename greet to welcome
                                                                              ⏎
── style ──
yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
y  fg=disabled bg=surface -- a disabled editor, on its fill
```

At 40 columns:

```wireframe 40x2 id=preview-disabled-40
 Rename greet to welcome
                                      ⏎
```

```text
Callouts (40x2, 0-based):
1. r0 Well -- the fill stays and the draft is `disabled`
2. r1 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-vim-normal

Normal mode, the cursor on the first character.

At 80 columns:

```wireframe 80x3 id=preview-vim-normal-80
▌Rename greet to welcome                                                       ▐
 NORMAL
                                                                              ⏎
```

```text
Callouts (80x3, 0-based):
1. r0 c1 Cursor -- on `R`; the block of this mode is [deferred](#deferred-post-10)
2. r1 c1-c6 Mode chip -- `accent`
3. r2 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Rename greet to welcome                                                       ▐
 NORMAL
                                                                              ⏎
── style ──
FXppppppppppppppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssF
AAAAAAA
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
A  fg=accent -- caps, icons and marks in `accent`
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x3 id=preview-vim-normal-40
▌Rename greet to welcome               ▐
 NORMAL
                                      ⏎
```

```text
Callouts (40x3, 0-based):
1. r0 c1 Cursor -- on `R`; the block of this mode is [deferred](#deferred-post-10)
2. r1 c1-c6 Mode chip -- `accent`
3. r2 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-vim-visual

Visual mode, a word selected.

At 80 columns:

```wireframe 80x3 id=preview-vim-visual-80
▌Rename greet to welcome                                                       ▐
 VISUAL
                                                                              ⏎
```

```text
Callouts (80x3, 0-based):
1. r0 c8-c12 Selection -- `selection.fill`
2. r1 c1-c6 Mode chip -- `accent`
3. r2 c78 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

```text
── chars ──
▌Rename greet to welcome                                                       ▐
 VISUAL
                                                                              ⏎
── style ──
FppppppsSSSSSXppppppppppsssssssssssssssssssssssssssssssssssssssssssssssssssssssF
AAAAAAA
.............................................................................ppp
── legend ──
.  default
p  fg=primary bg=surface -- the value
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
S  fg=primary bg=selection.fill -- the selected text
A  fg=accent -- caps, icons and marks in `accent`
s  bg=surface -- the well
```

At 40 columns:

```wireframe 40x3 id=preview-vim-visual-40
▌Rename greet to welcome               ▐
 VISUAL
                                      ⏎
```

```text
Callouts (40x3, 0-based):
1. r0 c8-c12 Selection -- `selection.fill`
2. r1 c1-c6 Mode chip -- `accent`
3. r2 c38 Send bar -- the composer's own row: a [KeyCaps](kbd.md) keycap, not part of the editor
```

### preview-attachment-chip

The chip is a [Card](card.md) in a row over the editor and belongs to that page; the editor under it draws as in `preview-one-line`.

### Looks

At rest, empty, focused, invalid, focused and invalid, disabled and read-only, down to the narrowest useful width.

At 80 columns:

```wireframe 80x13 id=looks-80
 Page the on-call only when a deploy to production fails twice.

 What should the on-call know?

▌Page the on-call only when a deploy to production fails twice.                ▐

│Page                                                                          │

▌Page                                                                          ▐

 Page the on-call only when a deploy to production fails twice.

 Page the on-call only when a deploy to production fails twice.
```

```text
Callouts (80x13, 0-based):
1. r0 At rest -- the draft on `surface`, wrapped by word
2. r2 Placeholder -- `secondary`
3. r4 Focused -- `▌` and `▐` in `focus` at both ends of every row, on the fill
4. r6 Invalid -- `│` in `error`, the fill kept
5. r8 Focused and invalid -- `▌` and `▐` in `error`
6. r10 Disabled -- the fill stays on every row, all in `disabled`
7. r12 Read-only -- no fill and no edges
```

```text
── chars ──
 Page the on-call only when a deploy to production fails twice.

 What should the on-call know?

▌Page the on-call only when a deploy to production fails twice.                ▐

│Page                                                                          │

▌Page                                                                          ▐

 Page the on-call only when a deploy to production fails twice.

 Page the on-call only when a deploy to production fails twice.
── style ──
sppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppsssssssssssssssss

sdddddddddddddddddddddddddddddssssssssssssssssssssssssssssssssssssssssssssssssss

FppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppXsssssssssssssssF

EppppssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssE

GppppXsssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssG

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
y  fg=disabled bg=surface -- a disabled editor, on its fill
```

At 40 columns:

```wireframe 40x17 id=looks-40
 Page the on-call only when a deploy
 to production fails twice.

 What should the on-call know?

▌Page the on-call only when a deploy   ▐
▌to production fails twice.            ▐

│Page                                  │

▌Page                                  ▐

 Page the on-call only when a deploy
 to production fails twice.

 Page the on-call only when a deploy
 to production fails twice.
```

```text
Callouts (40x17, 0-based):
1. r0-r1 At rest -- the draft on `surface`, wrapped by word
2. r3 Placeholder -- `secondary`
3. r5-r6 Focused -- `▌` and `▐` in `focus` at both ends of every row, on the fill
4. r8 Invalid -- `│` in `error`, the fill kept
5. r10 Focused and invalid -- `▌` and `▐` in `error`
6. r12-r13 Disabled -- the fill stays on every row, all in `disabled`
7. r15-r16 Read-only -- no fill and no edges
```

```text
── chars ──
 Page the on-call only when a deploy
 to production fails twice.

 What should the on-call know?

▌Page the on-call only when a deploy   ▐
▌to production fails twice.            ▐

│Page                                  │

▌Page                                  ▐

 Page the on-call only when a deploy
 to production fails twice.

 Page the on-call only when a deploy
 to production fails twice.
── style ──
spppppppppppppppppppppppppppppppppppssss
sppppppppppppppppppppppppppsssssssssssss

sdddddddddddddddddddddddddddddssssssssss

FpppppppppppppppppppppppppppppppppppsssF
FppppppppppppppppppppppppppXsssssssssssF

EppppssssssssssssssssssssssssssssssssssE

GppppXsssssssssssssssssssssssssssssssssG

yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy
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
y  fg=disabled bg=surface -- a disabled editor, on its fill
```

```wireframe 16x9 id=looks-16
 Page the
 on-call when
 https://ci.ex
 ample.com/dep
 loy fails.

▌https://ci.e │▐
▌xample.com/d │▐
▌eploy fails. █▐
```

```text
Callouts (16x9, 0-based):
1. r0 At rest -- as tall as the text
2. r2 Text -- the address fills its row and breaks between characters
3. r6-r8 c14 Scroll indicator -- `maxLines = 3`; the cursor's row is the last
```

### Disabled with a reason

The reason stands in italic under the editor, below its chip and buttons, and wraps at the editor's width, as under an [Input](input.md#disabled-with-a-reason).

At 80 columns:

```wireframe 80x2 id=reason-80
 Page the on-call only when a deploy to production fails twice.
Locked while a deploy runs
```

```text
Callouts (80x2, 0-based):
1. r0 Well -- the fill stays and the draft is `disabled`
2. r1 c0-c25 Reason -- `disabled`, italic, outside the well
```

At 40 columns:

```wireframe 40x3 id=reason-40
 Page the on-call only when a deploy
 to production fails twice.
Locked while a deploy runs
```

```text
Callouts (40x3, 0-based):
1. r2 c0-c25 Reason -- under the last row of the well
```

With a mode chip and buttons, the reason stands below their row:

```wireframe 40x3 id=reason-buttons-40
 Roll back api to build 412.
 NORMAL                           [Send]
Locked while a deploy runs
```

```text
Callouts (40x3, 0-based):
1. r2 c0-c25 Reason -- below the chip and the buttons
```

## Key table

The rows of an [Input](input.md#key-table) that move by character and by word, select, copy, cut, delete, paste, [undo](input.md#undo) and redo hold here too, over line breaks as over any character; the rows below are the editor's own or replace an input's. A focused editor gets a key before the program does. Tab and Shift-Tab are the graph's and move focus, so an editor never types a tab. A key with no row goes on to the views around it and then to the program.

| Key                             | Precondition                                 | Effect                                                                                     | Consumed |
| ------------------------------- | -------------------------------------------- | ------------------------------------------------------------------------------------------ | -------- |
| Enter                           | focused, not read-only, no `onSubmit`        | writes text via binding with a line break at the cursor                                    | yes      |
| Enter                           | focused, `onSubmit` given                    | calls `onSubmit`; the text is not changed                                                  | yes      |
| Shift-Enter, Alt-Enter, Ctrl-j  | focused, not read-only                       | writes text via binding with a line break at the cursor                                    | yes      |
| ↑, ↓                            | focused, a row above, or below, the cursor's | moves cursor to the goal column of that row; clears anchor                                 | yes      |
| ↑                               | focused, the cursor on the first row         | none; the program can recall an earlier message                                            | no       |
| ↓                               | focused, the cursor on the last row          | none; the view around it, or the page beside it, scrolls                                   | no       |
| Shift-↑, Shift-↓                | focused                                      | sets anchor if nil, then moves cursor by a row, or to the start or end of the text         | yes      |
| Home, End, Ctrl-a, Ctrl-e       | focused                                      | moves cursor to the start or the end of its row; clears anchor                             | yes      |
| Ctrl-Home, Ctrl-End             | focused                                      | moves cursor to the start or the end of the text; clears anchor                            | yes      |
| Ctrl-Shift-Home, Ctrl-Shift-End | focused                                      | sets anchor if nil, then moves cursor to the start or the end of the text (owner to weigh) | yes      |
| PgUp, PgDn                      | focused, more rows than are shown            | moves cursor by the rows shown less one; reveal offset follows                             | yes      |
| PgUp, PgDn                      | focused, every row shown                     | none; the view around it, or the page beside it, scrolls                                   | no       |
| PgUp                            | focused, the cursor on the first row         | none; the view around it, or the page beside it, scrolls                                   | no       |
| PgDn                            | focused, the cursor on the last row          | none; the view around it, or the page beside it, scrolls                                   | no       |
| Ctrl-u, Ctrl-k                  | focused, not read-only                       | writes text via binding without the cursor's line before, or after, the cursor             | yes      |
| →                               | focused, cursor at the end, ghost given      | writes text via binding with the ghost added; moves cursor to the end                      | yes      |
| any key                         | focused, `mode` given and not `INSERT`       | none; the program runs the mode and its commands, and moves the cursor by its prop         | no       |
| Tab, Shift-Tab                  | always                                       | the graph moves focus                                                                      | yes      |

A copy holds `\n` between logical lines and none where a line wraps, and nothing `decor` hides. With a `mode` other than `INSERT` a drag still selects and the keys that copy still work on the selection; the keys that cut are the program's like any other, as all of them are while nothing is selected. (owner to weigh) A key a button declares that also copies or cuts is the text's while text is selected and presses the button otherwise, so the button goes on showing it. (owner to weigh) The alternative gives such a key to the button alone. The repeats of a held cut key press no button, as the [Input's](input.md#key-table) notes say. A terminal may keep a key or ignore a copy, as the [Input's](input.md#key-table) notes say.

Ctrl-j is the one line-break chord every terminal sends; Shift-Enter arrives only from a terminal with the kitty keyboard protocol, and elsewhere is Enter. A program that sends on Enter names Ctrl-j or Alt-Enter in its hint.

A paste goes in as one edit with its line breaks kept, `\r\n` and `\r` each written as `\n`; it never submits. Esc is not the editor's.

A line break is a step of its own for Ctrl-Shift-z, so a line typed after it comes back without the break. A program that clears the editor when it sends starts its history over, so undo never brings a sent message back. A button that declares a key that undoes or redoes goes on showing it, and the key presses the button while there is no such step.

## Mouse table

| Event            | Region    | Precondition                            | Effect                                                                                                                                                    | Consumed |
| ---------------- | --------- | --------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| click            | Text      | enabled                                 | the graph moves focus here; moves cursor to the character pressed, or the end of its row; clears anchor                                                   | yes      |
| click with Shift | Text      | enabled, the terminal passes it on      | the graph moves focus here; moves cursor to the character pressed; sets anchor if nil                                                                     | yes      |
| double-click     | Text      | enabled                                 | selects the word pressed                                                                                                                                  | yes      |
| triple-click     | Text      | enabled                                 | selects the logical line pressed                                                                                                                          | yes      |
| click            | Edge      | enabled                                 | the graph moves focus here; moves cursor to the start or the end of that row                                                                              | yes      |
| click            | Gutter    | enabled                                 | the graph moves focus here; puts the cursor first on that row                                                                                             | yes      |
| click            | Buttons   | as [Button](button.md#mouse-table)      | runs its action; a host's goes out as `action`                                                                                                            | yes      |
| click            | Mode chip | always                                  | none                                                                                                                                                      | no       |
| click            | Well      | disabled                                | none                                                                                                                                                      | no       |
| wheel-up         | Well      | reveal offset above 0, no `topline`     | moves reveal offset up three rows; the cursor stays in the text and may go out of sight                                                                   | yes      |
| wheel-down       | Well      | rows below the last shown, no `topline` | moves reveal offset down three rows                                                                                                                       | yes      |
| wheel-up         | Well      | otherwise                               | none; the view around it scrolls                                                                                                                          | no       |
| wheel-down       | Well      | otherwise                               | none; the view around it scrolls                                                                                                                          | no       |
| drag             | Text      | enabled, from a press on the text       | selects from the press to the character under the pointer, by words if a second click began it and by lines if a third did; the rows scroll to the cursor | yes      |

**Selecting** is as in an [Input](input.md#mouse-table), over the editor's rows: a drag above or below them, or past a side with `nowrap`, moves the cursor on with each pointer event, and the rows scroll as far as the cursor needs. A triple click takes the logical line, however many rows it wraps to, without its break. A drag that starts in the gutter, on an edge or under the well selects nothing.

The well, its gutter and the mode chip have no hover look; the buttons under it underline as a [Button](button.md#mouse-table) does. (owner to weigh) The alternative is the [Input's](input.md#mouse-table), the `hover` fill on the well.

The next key that moves the cursor or edits brings its row back into sight. On a phone a tap puts the cursor where the finger lands, a swipe the terminal sends as the wheel scrolls the text and then, at its end, the form around it, and the row under the well is what a finger presses to send, since the phone's return key may type a line break.

## Colour

The [Input's table](input.md#colour) holds for the well, the edges, the text, the placeholder, the prompt and the selection.

| Part             | Role                                             |
| ---------------- | ------------------------------------------------ |
| gutter           | `secondary`                                      |
| virtual text     | `secondary`                                      |
| ghost            | `secondary`                                      |
| `decor`          | the roles of its text tokens                     |
| scroll indicator | thumb `accent`, track `border`                   |
| mode chip        | `secondary` for `INSERT`, `accent` for any other |

In a disabled editor all of these are `disabled`, and the well keeps its `surface`. In ASCII and without colour `[` and `]` stand at both ends of every row, as around a disabled [Input](input.md#colour). A reason given with `.disabled(reason:)` draws under the editor, below its chip and buttons, in `disabled` italic. An empty editor can look like one at rest when disabled, since grey has nothing to colour, so give it a reason or a placeholder.

## Degradation

- **`NO_COLOR`**, and the light `slots` tier: no fill, so the edges at rest are `│` on every row. The mode chip reads by its word. A ghost and a placeholder are dim, which keeps them apart from the draft.

```wireframe 40x17 id=looks-no-colour-40
│Page the on-call only when a deploy   │
│to production fails twice.            │

│What should the on-call know?         │

▌Page the on-call only when a deploy   ▐
▌to production fails twice.            ▐

│Page                                  │

▌Page                                  ▐

[Page the on-call only when a deploy   ]
[to production fails twice.            ]

 Page the on-call only when a deploy
 to production fails twice.
```

```text
Callouts (40x17, 0-based):
1. r0-r1 At rest -- `│` edges stand for the fill
2. r5-r6 Focused -- `▌` `▐` edges
3. r12-r13 Disabled -- `[` `]`, dim
```

- **ASCII.** The edges of an invalid editor are `|`, and focus is `>` and `<`, bold, on every row; the ring is `+`, `-` and `|`; the scroll indicator is `#` on `|`; the caps of the buttons are brackets and their icons take their ASCII forms or their titles.

```wireframe 40x28 id=default-ascii-40
>> Post the changelog after @review    <
>                                      <

+--------------------------------------+
|Write a reply, Enter to send          |
+--------------------------------------+
                       [+] [Send  enter]

 2 | print(total)                     |
 3 |                                  #

 Ship the notes to the teamm.

 $ pnpm test

 git status
 INSERT

 git status
 NORMAL

 Two files changed, one test added.

+--------------------------------------+
|> Summarize the failing test          |
+--------------------------------------+
           [+] Copy draft [[!!]] [| Run]
                           [Send  enter]
```

```text
Callouts (40x27, 0-based):
1. r2-r4 Ring -- `+`, `-` and `|`
2. r7-r8 c38 Scroll indicator -- `#` on `|`
3. r25 c15-c24 Buttons -- a quiet button with no ASCII icon draws its title
```

- **No room.** Given fewer rows than its text, an editor scrolls as `maxLines` makes it. The row under the well is the last to go.

## Deferred post-1.0

- **Code colours.** `lang` colours nothing until [Code](code.md) has a highlighter. It will draw the text in the [syntax roles](../tokens.md#roles), unless `highlight` is false, under `decor`.
- **Vim's block cursor.** A mode other than `INSERT` shows the terminal's cursor in the shape it already has, not as a block.

## Open questions

- **Where the buttons go.** Proposed: a row under the well. The reference sets them inside the frame, at its bottom right. (owner to weigh) The alternative draws them there, which reads as one object but puts a default button's `surface` caps on a `surface` fill, where they vanish:

```text standalone
── chars ──
 Summarize the failing test
                          ▐+▌ ▐Send  ⏎▌
── style ──
sppppppppppppppppppppppppppsssssssssssss
sssssssssssssssssssssssssscBcsACCCCKKKAs
── legend ──
.  default
s  bg=surface -- the well
p  fg=primary bg=surface -- the value
A  fg=accent -- caps, icons and marks in `accent`
B  fg=accent bg=surface -- the icon of a button
C  fg=contrast bg=accent bold -- the label of a primary button
K  fg=contrast bg=accent -- its key
c  fg=surface -- the caps of a default button
```

- **The mode chip.** Proposed: in the row under the well, which costs a row when there are no buttons. (owner to weigh) The alternative puts it at the end of the last row, over the text line:

```text standalone
── chars ──
▌git status                     NORMAL ▐
── style ──
FXpppppppppsssssssssssssssssssssAAAAAAsF
── legend ──
.  default
F  fg=focus bg=surface bold -- the focused edge
X  reverse -- the cursor's cell: the terminal's own cursor, not a painted cell
A  fg=accent bg=surface -- caps, icons and marks in `accent`
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
```

- **Enter.** Proposed: a line break, unless the program gives `onSubmit`; then Enter sends and Ctrl-j breaks the line. (owner to weigh) The alternative is one meaning everywhere, Enter for a line break and Ctrl-Enter to send, which only a terminal with the kitty protocol tells from Enter.
- **A button's key.** The hint on a button in an editor shows the key that presses the button while the editor has the focus; it stays as it is while the focus is elsewhere, where the key legend leaves the key out. The key of a button a program attaches with `buttons { }` comes before the editor's own, so it is shown unless it types a character, is Tab or Shift-Tab, or presses an enabled button before it. For a button a host sent, a key the editor takes for itself, such as a character it types, Enter, or Ctrl-k, is not shown. Enter with `onSubmit` is shown, since it does what the button that shows it does: a wireframe on this page that shows `⏎` stands for an editor with `onSubmit`.
- **Tab.** Proposed: always moves focus, so a form with an editor in it can be left. (owner to weigh) The alternative types a tab in an editor with `lang`, which then needs another key to leave it.
- **Edges on every row.** Proposed: bars on both sides of each row while focused. (owner to weigh) The alternative draws the start's alone, as the [Input's](input.md#open-questions) alternative does.
