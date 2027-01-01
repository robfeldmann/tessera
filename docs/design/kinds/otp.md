---
kind: view
status: implemented
wire: otp
swift: OneTimeCodeField
page: Input
group: fields
milestone: 3
cells: drawn
described: true
props:
- cursor
- disabled
- group
- hint
- length
- mask
- state
- text
- variant
---

# OneTimeCodeField

Takes a code of a known number of characters, such as a sign-in code, each in its own slot; the slots are boxed one by one, joined into a strip for each group, or only underlined.

TSP reference: `elements/input.md#otp`.

The cells show how much is left to type. For text of any length use an [`Input`](input.md).

## Anatomy

| Look        | A cell                                   | Six cells, two groups | Rows | Use                          |
| ----------- | ---------------------------------------- | --------------------- | ---- | ---------------------------- |
| `cells`     | a ring of its own, three wide            | 21 wide               | 3    | the default, for short codes |
| `joined`    | one field to a group, split by hairlines | 17 wide               | 3    | dense forms and sheets       |
| `underline` | the character over a rule, three wide    | 25 wide               | 2    | a code on a page of its own  |

The look is a style, set by `.oneTimeCodeFieldStyle(_:)` on one code or on every code in a view. The default, `.automatic`, draws as `cells` and sends no `variant`; `.cells`, `.joined`, and `.underline` send their own names.

- **Groups.** `group` cells, three by default, then `–`. The dash is drawn and never typed. `0`, or as many as the length, draws one group.
- **Characters** are `primary` and bold. `mask` draws `•`, or a character the program picks, in the place of each; the mark is `secondary`.
- **Active cell.** Where typing lands next: heavy and bold, in `accent`, with the terminal's caret in it. It draws only while the code has focus; a code at rest shows no active cell. It is never past the last cell, so in a full code the last one is active and the next key replaces its character.
- **Hover.** The cells have no hover look. (owner to weigh)
- **Hint.** One line under the cells in `secondary`, wrapped when it is longer than the width. In a `row` [`Field`](field.md) it wraps at the code's width, so the cells stay in the value's column whatever the hint says.
- **State.** `error` draws the rings and the hint in `error` with `✘` before the hint, `success` in `success` with `✔`. The mark and the hint's words carry the state without colour, so give either state a hint.
- **In a field.** While the [`Field`](field.md) around it has an error, a code draws as `error` does, whatever its own state. The field draws the message, so the code needs no hint.
- **One-cell form.** Where the look does not fit, every look draws `4 8 1 – _ _ _`: a character or `_` to a cell, one blank between them, 13 wide for six.
- **Disabled.** Every cell keeps its frame and is in `disabled`, and none is active. An empty code can look like one at rest, since grey has no characters to colour, so give it a reason.
- **A reason.** `.disabled(reason:)` draws the reason in italic under the cells, in the hint's place, wrapped at the code's width, so nothing beside the code moves. In a [`Field`](field.md) the reason stands under the cells, and the field's hint or error under the reason. A code has no read-only form.

A code never stretches: its width is that of its cells, leaving the remainder of the row empty.

## State model

| State       | Owner   | Type                     | Reset or clamp rule                                                                                                                                             |
| ----------- | ------- | ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| text        | program | `String`, bound          | written through the binding as an [`Input`](input.md)'s is; whatever runs beyond `length` is left out                                                           |
| active cell | view    | `Int`, 0 to `length` − 1 | the first empty cell, or the last one of a full code; a `cursor` the program sets wins when it changes; held to no later than the first empty cell and the last |
| state, hint | program | optional                 | read on every draw; typing does not clear them                                                                                                                  |
| reason      | derived | `String?`                | the reason `.disabled(reason:)` gave, or nil; it draws in the hint's place while the code is disabled                                                           |
| focused     | library | `Bool`                   | a disabled code takes no focus                                                                                                                                  |

## States

### default

Every look, group, mask and state, one row apart. The first code has focus.

```wireframe 80x43 id=default-80
Type the digits texted to •••• 17

╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯
Lapses in 0:24

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮╭─╮
│ ││ ││ ││ │ – │ ││ ││ ││ │
╰─╯╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│*││*││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

 4   8   1   9
─── ─── ─── ───
✔ Verified

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (80x43, 0-based):
1. r2-r4 c0-c8  Cells -- three to a group, each in a ring of its own in `border`; characters `primary` and bold
2. r2-r4 c12-c14  Active cell -- heavy ring in `accent`, bold; the caret stands in it
3. r3 c10  Dash -- between groups, `secondary`
4. r5 c0-c19  Hint -- `secondary`
5. r7-r9 c0-c16  Joined -- one field to a group, split by hairlines
6. r12-r13 c0-c14  Underline -- no rings: a rule under each cell
7. r15-r17 c0-c26  Empty -- eight cells in groups of four
8. r19-r25 c0-c20  Masked -- `•`, or the character the program chose
9. r27-r30 c0-c35  Wrong -- rings and hint in `error`, `✘` before the hint
10. r32-r34 c0-c14  Right -- rules and hint in `success`, `✔` before the hint
11. r36-r42 c0-c20  Disabled -- all in `disabled`
```

```text
── chars ──
Type the digits texted to •••• 17

╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯
Lapses in 0:24

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮╭─╮
│ ││ ││ ││ │ – │ ││ ││ ││ │
╰─╯╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│*││*││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

 4   8   1   9
─── ─── ─── ───
✔ Verified

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
── style ──
pppp.ppp.pppppp.pppppp.pp.pppp.pp

LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL
dddd.dddd.dd.dddd.dd

LLLLLLL...LLLLLLL
LPLPL.L.d.L.L.L.L
LLLLLLL...LLLLLLL
dddddd.dd.dddd

.P...P...P...P
LLL.LLL.LLL.LLL

LLLLLLLLLLLL...LLLLLLLLLLLL
L.LL.LL.LL.L.d.L.LL.LL.LL.L
LLLLLLLLLLLL...LLLLLLLLLLLL

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

eeeeeeeee...eeeeeeeee
ePeePeePe.d.ePeePeePe
eeeeeeeee...eeeeeeeee
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee

.P...P...P...P
ggg.ggg.ggg.ggg
g.gggggggg

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
g  fg=success -- rings and hint of a right code
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
p  fg=primary -- a page's own text
x  fg=disabled -- a disabled code
```

```wireframe 40x43 id=default-40
Type the digits texted to •••• 17

╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯
Lapses in 0:24

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮╭─╮
│ ││ ││ ││ │ – │ ││ ││ ││ │
╰─╯╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│*││*││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

 4   8   1   9
─── ─── ─── ───
✔ Verified

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (40x43, 0-based):
1. r2-r4 c0-c8  Cells -- three to a group, each in a ring of its own in `border`; characters `primary` and bold
2. r2-r4 c12-c14  Active cell -- heavy ring in `accent`, bold; the caret stands in it
3. r3 c10  Dash -- between groups, `secondary`
4. r5 c0-c19  Hint -- `secondary`
5. r7-r9 c0-c16  Joined -- one field to a group, split by hairlines
6. r12-r13 c0-c14  Underline -- no rings: a rule under each cell
7. r15-r17 c0-c26  Empty -- eight cells in groups of four
8. r19-r25 c0-c20  Masked -- `•`, or the character the program chose
9. r27-r30 c0-c35  Wrong -- rings and hint in `error`, `✘` before the hint
10. r32-r34 c0-c14  Right -- rules and hint in `success`, `✔` before the hint
11. r36-r42 c0-c20  Disabled -- all in `disabled`
```

```text
── chars ──
Type the digits texted to •••• 17

╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯
Lapses in 0:24

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮╭─╮
│ ││ ││ ││ │ – │ ││ ││ ││ │
╰─╯╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│*││*││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

 4   8   1   9
─── ─── ─── ───
✔ Verified

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
── style ──
pppp.ppp.pppppp.pppppp.pp.pppp.pp

LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL
dddd.dddd.dd.dddd.dd

LLLLLLL...LLLLLLL
LPLPL.L.d.L.L.L.L
LLLLLLL...LLLLLLL
dddddd.dd.dddd

.P...P...P...P
LLL.LLL.LLL.LLL

LLLLLLLLLLLL...LLLLLLLLLLLL
L.LL.LL.LL.L.d.L.LL.LL.LL.L
LLLLLLLLLLLL...LLLLLLLLLLLL

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

eeeeeeeee...eeeeeeeee
ePeePeePe.d.ePeePeePe
eeeeeeeee...eeeeeeeee
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee

.P...P...P...P
ggg.ggg.ggg.ggg
g.gggggggg

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
g  fg=success -- rings and hint of a right code
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
p  fg=primary -- a page's own text
x  fg=disabled -- a disabled code
```

### entry

Four digits typed.

```wireframe 80x4 id=entry-80
╭─╮╭─╮╭─╮   ╭─╮┏━┓╭─╮
│4││8││1│ – │9│┃ ┃│ │
╰─╯╰─╯╰─╯   ╰─╯┗━┛╰─╯
Lapses in 0:24
```

```text
Callouts (80x4, 0-based):
1. r0-r2 c15-c17  Active cell -- the first empty one, the fifth
2. r3 c0-c13  Hint -- `secondary`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮┏━┓╭─╮
│4││8││1│ – │9│┃ ┃│ │
╰─╯╰─╯╰─╯   ╰─╯┗━┛╰─╯
Lapses in 0:24
── style ──
LLLLLLLLL...LLLfffLLL
LPLLPLLPL.d.LPLf.fL.L
LLLLLLLLL...LLLfffLLL
dddddd.dd.dddd
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

```wireframe 40x4 id=entry-40
╭─╮╭─╮╭─╮   ╭─╮┏━┓╭─╮
│4││8││1│ – │9│┃ ┃│ │
╰─╯╰─╯╰─╯   ╰─╯┗━┛╰─╯
Lapses in 0:24
```

```text
Callouts (40x4, 0-based):
1. r0-r2 c15-c17  Active cell -- the first empty one, the fifth
2. r3 c0-c13  Hint -- `secondary`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮┏━┓╭─╮
│4││8││1│ – │9│┃ ┃│ │
╰─╯╰─╯╰─╯   ╰─╯┗━┛╰─╯
Lapses in 0:24
── style ──
LLLLLLLLL...LLLfffLLL
LPLLPLLPL.d.LPLf.fL.L
LLLLLLLLL...LLLfffLLL
dddddd.dd.dddd
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

### entry-step-1

Six digits, and the program found them wrong.

```wireframe 80x4 id=entry-step-1-80
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✘ Incorrect code. Request a new one.
```

```text
Callouts (80x4, 0-based):
1. r0-r2 c0-c17  Rings -- `error`
2. r0-r2 c18-c20  Active cell -- the last, heavy, in `error`: Backspace takes its character
3. r3 c0-c35  Hint -- `✘` and the message, `error`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✘ Incorrect code. Request a new one.
── style ──
eeeeeeeee...eeeeeeEEE
ePeePeePe.d.ePeePeEPE
eeeeeeeee...eeeeeeEEE
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
E  fg=error bold -- the active cell of a wrong code
e  fg=error -- rings and hint of a wrong code
P  fg=primary bold -- a character
```

```wireframe 40x4 id=entry-step-1-40
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✘ Incorrect code. Request a new one.
```

```text
Callouts (40x4, 0-based):
1. r0-r2 c0-c17  Rings -- `error`
2. r0-r2 c18-c20  Active cell -- the last, heavy, in `error`: Backspace takes its character
3. r3 c0-c35  Hint -- `✘` and the message, `error`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✘ Incorrect code. Request a new one.
── style ──
eeeeeeeee...eeeeeeEEE
ePeePeePe.d.ePeePeEPE
eeeeeeeee...eeeeeeEEE
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
E  fg=error bold -- the active cell of a wrong code
e  fg=error -- rings and hint of a wrong code
P  fg=primary bold -- a character
```

### entry-step-2

The right code. The program usually leaves the page now, or disables the code.

```wireframe 80x4 id=entry-step-2-80
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✔ Verified
```

```text
Callouts (80x4, 0-based):
1. r0-r2 c0-c17  Rings -- `success`
2. r0-r2 c18-c20  Active cell -- the last, still focused: `accent`, bold
3. r3 c0-c9  Hint -- `✔` and the message, `success`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✔ Verified
── style ──
ggggggggg...ggggggfff
gPggPggPg.d.gPggPgfPf
ggggggggg...ggggggfff
g.gggggggg
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
g  fg=success -- rings and hint of a right code
P  fg=primary bold -- a character
```

```wireframe 40x4 id=entry-step-2-40
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✔ Verified
```

```text
Callouts (40x4, 0-based):
1. r0-r2 c0-c17  Rings -- `success`
2. r0-r2 c18-c20  Active cell -- the last, still focused: `accent`, bold
3. r3 c0-c9  Hint -- `✔` and the message, `success`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ╭─╮╭─╮┏━┓
│4││8││1│ – │9││2│┃7┃
╰─╯╰─╯╰─╯   ╰─╯╰─╯┗━┛
✔ Verified
── style ──
ggggggggg...ggggggfff
gPggPggPg.d.gPggPgfPf
ggggggggg...ggggggfff
g.gggggggg
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
g  fg=success -- rings and hint of a right code
P  fg=primary bold -- a character
```

### focused

One code has focus at a time; they are drawn together to compare the looks.

```wireframe 80x14 id=focused-80
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯

╭─┬─┳━┓   ╭─┬─┬─╮
│4│8┃ ┃ – │ │ │ │
╰─┴─┻━┛   ╰─┴─┴─╯

 4   8
─── ─── ━━━ ───

╭─╮┏━┓╭─╮   ╭─╮╭─╮╭─╮
│4│┃8┃│1│ – │9││2││7│
╰─╯┗━┛╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (80x14, 0-based):
1. r0-r2 c12-c14  Cells -- the active cell's ring turns heavy
2. r4-r6 c4-c6  Joined -- the heavy ring joins the hairlines beside it
3. r9 c8-c10  Underline -- the rule turns to `━`
4. r11-r13 c3-c5  On a character -- after ←: the next character typed replaces it
```

```text
── chars ──
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯

╭─┬─┳━┓   ╭─┬─┬─╮
│4│8┃ ┃ – │ │ │ │
╰─┴─┻━┛   ╰─┴─┴─╯

 4   8
─── ─── ━━━ ───

╭─╮┏━┓╭─╮   ╭─╮╭─╮╭─╮
│4│┃8┃│1│ – │9││2││7│
╰─╯┗━┛╰─╯   ╰─╯╰─╯╰─╯
── style ──
LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL

LLLLfff...LLLLLLL
LPLPf.f.d.L.L.L.L
LLLLfff...LLLLLLL

.P...P
LLL.LLL.fff.LLL

LLLfffLLL...LLLLLLLLL
LPLfPfLPL.d.LPLLPLLPL
LLLfffLLL...LLLLLLLLL
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

```wireframe 40x14 id=focused-40
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯

╭─┬─┳━┓   ╭─┬─┬─╮
│4│8┃ ┃ – │ │ │ │
╰─┴─┻━┛   ╰─┴─┴─╯

 4   8
─── ─── ━━━ ───

╭─╮┏━┓╭─╮   ╭─╮╭─╮╭─╮
│4│┃8┃│1│ – │9││2││7│
╰─╯┗━┛╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (40x14, 0-based):
1. r0-r2 c12-c14  Cells -- the active cell's ring turns heavy
2. r4-r6 c4-c6  Joined -- the heavy ring joins the hairlines beside it
3. r9 c8-c10  Underline -- the rule turns to `━`
4. r11-r13 c3-c5  On a character -- after ←: the next character typed replaces it
```

```text
── chars ──
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯

╭─┬─┳━┓   ╭─┬─┬─╮
│4│8┃ ┃ – │ │ │ │
╰─┴─┻━┛   ╰─┴─┴─╯

 4   8
─── ─── ━━━ ───

╭─╮┏━┓╭─╮   ╭─╮╭─╮╭─╮
│4│┃8┃│1│ – │9││2││7│
╰─╯┗━┛╰─╯   ╰─╯╰─╯╰─╯
── style ──
LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL

LLLLfff...LLLLLLL
LPLPf.f.d.L.L.L.L
LLLLfff...LLLLLLL

.P...P
LLL.LLL.fff.LLL

LLLfffLLL...LLLLLLLLL
LPLfPfLPL.d.LPLLPLLPL
LLLfffLLL...LLLLLLLLL
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

### preview

```wireframe 80x24 id=preview-80
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (80x24, 0-based):
1. r0-r3 c0-c20  Cells -- focused
2. r5-r7 c0-c16  Joined -- two of six typed
3. r9-r10 c0-c14  Underline -- full
4. r12-r15 c0-c35  Wrong -- rings and hint in `error`
5. r17-r19 c0-c20  Masked -- `•`
6. r21-r23 c0-c20  Disabled -- all in `disabled`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
── style ──
LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL
dddd.dddd.dd.dddd.dd

LLLLLLL...LLLLLLL
LPLPL.L.d.L.L.L.L
LLLLLLL...LLLLLLL

.P...P...P...P
LLL.LLL.LLL.LLL

eeeeeeeee...eeeeeeeee
ePeePeePe.d.ePeePeePe
eeeeeeeee...eeeeeeeee
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
x  fg=disabled -- a disabled code
```

```wireframe 40x24 id=preview-40
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (40x24, 0-based):
1. r0-r3 c0-c20  Cells -- focused
2. r5-r7 c0-c16  Joined -- two of six typed
3. r9-r10 c0-c14  Underline -- full
4. r12-r15 c0-c35  Wrong -- rings and hint in `error`
5. r17-r19 c0-c20  Masked -- `•`
6. r21-r23 c0-c20  Disabled -- all in `disabled`
```

```text
── chars ──
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─┬─┬─╮   ╭─┬─┬─╮
│4│8│ │ – │ │ │ │
╰─┴─┴─╯   ╰─┴─┴─╯

 4   8   1   9
─── ─── ─── ───

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│•││•││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
── style ──
LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL
dddd.dddd.dd.dddd.dd

LLLLLLL...LLLLLLL
LPLPL.L.d.L.L.L.L
LLLLLLL...LLLLLLL

.P...P...P...P
LLL.LLL.LLL.LLL

eeeeeeeee...eeeeeeeee
ePeePeePe.d.ePeePeePe
eeeeeeeee...eeeeeeeee
e.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee

LLLLLLLLL...LLLLLLLLL
LdLLdLL.L.d.L.LL.LL.L
LLLLLLLLL...LLLLLLLLL

xxxxxxxxx...xxxxxxxxx
x.xx.xx.x.x.x.xx.xx.x
xxxxxxxxx...xxxxxxxxx
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
x  fg=disabled -- a disabled code
```

### Disabled with a reason

The reason takes the hint's place and wraps within the cells.

```wireframe 40x5 id=reason-40
╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
Too many attempts.
Try again later.
```

```text
Callouts (40x5, 0-based):
1. r0-r2 c0-c20  Cells -- all in `disabled`
2. r3-r4 c0-c17  Reason -- `disabled`, italic
```

```wireframe 20x4 id=reason-20
4 8 1 – _ _ _
Too many
attempts. Try
again later.
```

```text
Callouts (20x4, 0-based):
1. r1-r3  Reason -- wrapped under the one-cell form
```

### narrow

At 20 columns six cells no longer fit, so the one-cell form draws.

```wireframe 20x7 id=narrow-20
4 8 1 – _ _ _
Code sent to •••• 17

• • _ – _ _ _

4 8 1 – 9 2 7
✘ Incorrect code
```

```text
Callouts (20x7, 0-based):
1. r0 c0-c12  One-cell form -- a character or `_` to a cell, one blank between them
2. r0 c8  Active cell -- `_` in `accent`, bold; the caret stands on it
3. r3 c0-c14  Masked -- the same
```

```text
── chars ──
4 8 1 – _ _ _
Code sent to •••• 17

• • _ – _ _ _

4 8 1 – 9 2 7
✘ Incorrect code
── style ──
P.P.P.d.f.L.L
dddd.dddd.dd.dddd.dd

d.d.L.d.L.L.L

P.P.P.d.P.P.P
e.eeeeeeeee.eeee
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

### ASCII

```wireframe 40x18 id=ascii-40
+-++-++-+   +-++-++-+
|4||8||1| - | || || |
+-++-++-+   +-++-++-+
Code sent to **** 17

+-+-+-+   +-+-+-+
|4|8| | - | | | |
+-+-+-+   +-+-+-+
Lapses in 0:24

+-++-++-+   +-++-++-+
|4||8||1| - |9||2||7|
+-++-++-+   +-++-++-+
[!!] Incorrect code. Request a new one.

 4   8   1   9
--- --- --- ---
[ok] Verified
```

```text
Callouts (40x18, 0-based):
1. r0-r2 c0-c20  Cells -- rings in `+`, `-` and `|`; the active one is bold and holds the caret
2. r5-r7 c0-c16  Joined -- the same
3. r13 c0-c38  Wrong -- `[!!]` before the hint
4. r15-r17 c0-c14  Right -- `[ok]` before the hint
```

```text
── chars ──
+-++-++-+   +-++-++-+
|4||8||1| - | || || |
+-++-++-+   +-++-++-+
Code sent to **** 17

+-+-+-+   +-+-+-+
|4|8| | - | | | |
+-+-+-+   +-+-+-+
Lapses in 0:24

+-++-++-+   +-++-++-+
|4||8||1| - |9||2||7|
+-++-++-+   +-++-++-+
[!!] Incorrect code. Request a new one.

 4   8   1   9
--- --- --- ---
[ok] Verified
── style ──
LLLLLLLLL...fffLLLLLL
LPLLPLLPL.d.f.fL.LL.L
LLLLLLLLL...fffLLLLLL
dddd.dddd.dd.dddd.dd

LLLLLLL...LLLLLLL
LPLPL.L.d.L.L.L.L
LLLLLLL...LLLLLLL
dddddd.dd.dddd

eeeeeeeee...eeeeeeeee
ePeePeePe.d.ePeePeePe
eeeeeeeee...eeeeeeeee
eeee.eeeeeeeee.eeeee.eeeeeee.e.eee.eeee

.P...P...P...P
ggg.ggg.ggg.ggg
gggg.gggggggg
── legend ──
.  default
d  fg=secondary -- the hint, a dash, a mask
e  fg=error -- rings and hint of a wrong code
f  fg=accent bold -- the active cell while the code has focus
g  fg=success -- rings and hint of a right code
L  fg=border -- rings and rules at rest
P  fg=primary bold -- a character
```

### No colour

```wireframe 40x13 id=no-colour-40
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
```

```text
Callouts (40x13, 0-based):
1. r0-r2 c12-c14  Active cell -- heavy and bold
2. r5-r8 c0-c35  Wrong -- the rings are plain; `✘` and the message say it
3. r10-r12 c0-c20  Disabled -- all dim
```

```text
── chars ──
╭─╮╭─╮╭─╮   ┏━┓╭─╮╭─╮
│4││8││1│ – ┃ ┃│ ││ │
╰─╯╰─╯╰─╯   ┗━┛╰─╯╰─╯
Code sent to •••• 17

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│4││8││1│ – │9││2││7│
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
✘ Incorrect code. Request a new one.

╭─╮╭─╮╭─╮   ╭─╮╭─╮╭─╮
│ ││ ││ │ – │ ││ ││ │
╰─╯╰─╯╰─╯   ╰─╯╰─╯╰─╯
── style ──
............fff
.f..f..f..d.f.f
............fff
dddd.dddd.dd.dddd.dd


.f..f..f..d..f..f..f



ddddddddd...ddddddddd
d.dd.dd.d.d.d.dd.dd.d
ddddddddd...ddddddddd
── legend ──
.  default
d  dim -- the hint, a dash, a disabled code
f  bold -- a character, the active cell
```

## Key table

A focused code sees a key before the program does. It takes the keys of an [`Input`](input.md) listed here, and no others.

| Key                           | Precondition              | Effect                                                                                                    | Consumed |
| ----------------------------- | ------------------------- | --------------------------------------------------------------------------------------------------------- | -------- |
| a letter or digit             | focused                   | writes it to the active cell, replacing what is there; the next cell is active, and the last one stays so | yes      |
| any other character, Space    | focused                   | none                                                                                                      | yes      |
| Backspace                     | focused, on an empty cell | deletes the character before it and makes that cell active                                                | yes      |
| Backspace                     | focused, on a character   | deletes that character; the rest close up and the cell stays active                                       | yes      |
| Delete                        | focused                   | deletes the character in the active cell; the rest close up and the cell stays active                     | yes      |
| Ctrl-u, Ctrl-w, Alt-Backspace | focused                   | deletes what is before the active cell; the first cell is active                                          | yes      |
| Ctrl-k                        | focused                   | deletes the character in the active cell and all after it                                                 | yes      |
| ← →                           | focused                   | moves the active cell, from the first to the first empty one, or to the last                              | yes      |
| Home, Ctrl-a                  | focused                   | the first cell is active                                                                                  | yes      |
| End, Ctrl-e                   | focused                   | the first empty cell is active, or the last one of a full code                                            | yes      |
| paste                         | focused                   | replaces the whole code; blanks, dashes and line ends are dropped, and what is past `length`              | yes      |
| Enter                         | always                    | none; the program or the form submits                                                                     | no       |
| Tab, Shift-Tab                | always                    | none; focus moves to the next or previous view, never between cells                                       | no       |
| any other key                 | always                    | none                                                                                                      | no       |

The keys of an Input that select text or move by words do nothing here: a code is one short word, and a press or an arrow reaches every cell. A code has no [undo](input.md#undo) either, and its keys go on to the program: a few characters are typed again sooner than taken back, and a code that was sent or refused should not come back.

The code is one stop for Tab. It submits nothing by itself: the program sees the text reach `length` and checks it.

## Mouse table

| Event | Region                                         | Precondition | Effect                                                                                                          | Consumed |
| ----- | ---------------------------------------------- | ------------ | --------------------------------------------------------------------------------------------------------------- | -------- |
| press | a cell                                         | enabled      | moves focus; the pressed cell is active, or the first empty one when the press is past the text; sends `action` | yes      |
| press | dash, hint, the label of the `Field` around it | enabled      | moves focus; the first empty cell is active; sends `action`                                                     | yes      |
| press | OneTimeCodeField                               | disabled     | none; the press falls through to the views behind                                                               | no       |

**Touch.** A tap anywhere on the code, its three rows, dash and hint, gives it the keyboard at the first empty cell, which is what a finger wants nearly every time. A cell is three columns by three rows, so one with a character can be hit to replace it.

## Events

| Event    | Payload                                              | When                            |
| -------- | ---------------------------------------------------- | ------------------------------- |
| `action` | `act: "focus"`, `value`: the cell now active, from 0 | a press put the caret in a cell |

The text itself reaches the program through its binding, or through `onChange(_:)` with the new text, one change per key or paste, and the code draws what the program holds after it.

Over a constant binding nothing typed could be kept, so the code shows its characters and takes no focus, key, paste or press.

A masked code is a secret: its description says a dot for each character, and no record of events keeps what was typed into it.

## Sizing

| Proposal                                     | Result | Rule                                                   |
| -------------------------------------------- | ------ | ------------------------------------------------------ |
| nil x nil, six cells                         | 21x3   | three to a cell, three for the dash                    |
| 80 x nil, six cells and a hint               | 21x4   | never stretches; a hint adds its rows and may be wider |
| 80 x nil, six cells, `joined`                | 17x3   | two groups of seven and the dash                       |
| 80 x nil, four cells, `underline`, one group | 15x2   | three to a cell, one blank between                     |
| 40 x nil, eight cells by four                | 27x3   | the longest common code fits 34 columns                |
| 20 x nil, six cells                          | 13x1   | the one-cell form                                      |
| 12 x nil, six cells                          | 11x1   | the dash goes: `4 8 1 _ _ _`, the floor                |

## Colour

| Part             | At rest        | Focused        | `error`, invalid        | `success`         | Disabled   | `NO_COLOR`                  |
| ---------------- | -------------- | -------------- | ----------------------- | ----------------- | ---------- | --------------------------- |
| Ring, rule, `_`  | `border`       | `border`       | `error`                 | `success`         | `disabled` | plain; dim when disabled    |
| Active cell      | none           | `accent`, bold | `error`, heavy and bold | `accent`, bold    | none       | heavy and bold              |
| Character        | `primary` bold | the same       | the same                | the same          | `disabled` | bold                        |
| Mask, dash, hint | `secondary`    | `secondary`    | hint in `error`         | hint in `success` | `disabled` | dim; the state's mark stays |

The reason of a disabled code is `disabled` and italic.

## Degradation

- **`NO_COLOR`.** A wrong code and a right one differ by the mark and words of the hint. Without a hint they look alike.
- **ASCII.** Rings are `+`, `-` and `|`, the dash is `-`, the mask `*`, and the marks `[!!]` and `[ok]`. The active cell has the same glyphs in bold and holds the caret.
- **Narrow.** The one-cell form, then without its dash.

## Open questions

- **What Backspace leaves.** Proposed: the characters after the deleted one close up, so the text never has a hole. The alternative leaves the cell empty for the next key, which the text the program holds cannot say. (owner to weigh)
- **Letters.** Proposed: a code takes letters and digits, as typed. The alternative takes digits alone unless the program asks for letters, which stops a mistyped letter in the common case and needs a prop the kind does not have. (owner to weigh)
