---
kind: view
status: implemented
wire: switch
swift: Toggle
page: Input
group: choices
milestone: 3
cells: drawn
described: true
props:
- disabled
- hint
- label
- labels
- on
- variant
---

# Switch

Turns one setting on or off at once: a row with a box at its end, a small box before its label, or two named sides.

TSP reference: `elements/input.md#switch`.

This page records the kind `switch`, which a terminal that draws itself receives, and the looks of its three variants. [`Toggle`](../widgets/toggle.md) is the view a program writes, and its style says which of them draws.

## Anatomy

A switch draws the state the program gives it (`on`) and asks for the other one. It never turns itself: a press or a key sends `change` with the new state, and the box turns when the program sets `on`.

| Look         | Drawing                    | Width         | Use                                     |
| ------------ | -------------------------- | ------------- | --------------------------------------- |
| `default`    | `Wrap text            ▐✓▌` | fills its row | a settings row, with the box at the end |
| `compact`    | `▐✓▌ Auto-scroll`          | its content   | dense lists and toolbars                |
| `segment`    | `Telemetry      ▐Off▌ On`  | fills its row | two sides that need names               |
| in a `Field` | `true`, `false`            | the word      | a value column beside other values      |

- **Box.** Three cells: a cap, a cell, a cap, made like a [button](button.md)'s. While on, the fill is `solid(accent)` and the cell holds the tick `✓`; while off, the fill is `off.fill`, a plain grey. The cell of an off box is blank, and nothing but the fill marks it (owner to weigh). The tick says the state, so it never rests on colour. Every charset draws three cells, so nothing shifts between them; the Nerd Font charset draws the same box.
- **Brackets.** Without colour, in ASCII, and where the fill paints nothing (the grey fills on a light terminal of 16 colours), the box stands between brackets instead of caps: `[✓]` or `[ ]`, the tick `x` in ASCII.
- **Label.** `primary`. It wraps, and the box stays on its first row; in `compact`, wrapped rows start under the label's first column.
- **Hint.** Under the label in `secondary`, wrapped the same way. On a `segment` whose sides stand under its label, it draws under the sides.
- **Sides.** `segment` is the [segmented control](../tokens.md#text-roles): each side has one blank on each side of its word, and the chosen one is `solid(accent)` between caps, so the width never changes. A row that does not hold both sides draws the chosen one alone ([Degradation](#degradation)). `labels` names the sides, off first; `Off` and `On` stand in when it is absent. The other looks ignore it.
- **In a field.** With no label of its own inside a [`Field`](field.md), and in a bool row of a [form](../widgets/form.md), a switch draws the word `true` in `success` or `false` in `secondary`: the label is drawn beside it, and the value column holds words. A `variant` set on the switch wins over the word. The switch's own hint or reason draws on the row under the word, so it stands between the word and the field's hint, error or warning. In a `row` field the word, or the box or the sides, and the line under it end at the right edge; a `row` field too narrow for its label beside its control stacks, and the word then ends where its line does (owner to weigh).
- **Without a label** the box or the sides stand alone, as wide as their content. While focused the box is filled in `focus`, on or off, and the tick tells the state; the word is in `focus`, bold, and a side standing alone underlines its name. A hint or a reason draws under the box, the word or the sides, from their first column, and wraps; the switch is then as wide as the longer of the two, within the width it is given. In a place one row high the box or the word stands alone.
- **Hover.** A switch has no hover look. (owner to weigh)
- **Disabled.** Every cell is in `disabled`; the box keeps a grey fill, `surface`, one grey for on and off (owner to weigh), and its tick still says which state holds. A reason draws in italic where the hint would, and wraps as a hint does.
- **Invalid.** A switch has no invalid look: either state is a value. A message about it belongs to the [field](field.md) that holds it.

## State model

| State   | Owner   | Type   | Reset or clamp rule                                                                         |
| ------- | ------- | ------ | ------------------------------------------------------------------------------------------- |
| on      | program | `Bool` | read on every draw; the switch only sends the state it asks for                             |
| focused | library | `Bool` | [focus](../../spec/phase-4/slice-04-focus-and-key-routing.md); a disabled switch takes none |
| pressed | view    | `Bool` | true from a press to its release; cleared when the switch is disabled, hidden or gone       |

## States

### default

The three looks, on and off, disabled, and with named sides, one row apart.

```wireframe 80x22 id=default-80
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane

Clock on lines                                                               ▐ ▌

Sync preferences                                                             ▐✓▌
Managed by your team

Offline mode                                                                 ▐ ▌

▐✓▌ Auto-scroll

▐ ▌ Show dotfiles

▐✓▌ Group by owner
    Locked

Telemetry                                                              ▐Off▌ On

Theme                                                               Light ▐Dark▌

Mode                                                                 ▐dry▌ live
```

```text
Callouts (80x22, 0-based):
1. r0-r1 c0-c79  Switch -- the whole width, hint row included, is one hit target
2. r0 c0-c8  Label -- `primary`
3. r0 c77-c79  Box, on -- the tick on `solid(accent)`, between caps
4. r3 c77-c79  Box, off -- blank on `off.fill`
5. r1 c0-c25  Hint -- `secondary`, under the label
6. r5-r8 c0-c79  Disabled -- label and box in `disabled` on the `surface` fill; the tick still says which state holds
7. r6 c0-c19  Reason -- `disabled` in italic, where a hint would stand
8. r10 c0-c14  Compact -- the box, one blank, the label; as wide as its content
9. r14-r15 c0-c17  Disabled compact -- the reason starts under the label
10. r17 c71-c79  Segments -- the chosen side is `solid(accent)` between caps, the other `secondary` on `surface`
11. r19 c67-c79  Named sides -- `labels` names them, off first
12. r21 c69-c79  Disabled segments -- the chosen side is reversed in `disabled`
```

```text
── chars ──
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane

Clock on lines                                                               ▐ ▌

Sync preferences                                                             ▐✓▌
Managed by your team

Offline mode                                                                 ▐ ▌

▐✓▌ Auto-scroll

▐ ▌ Show dotfiles

▐✓▌ Group by owner
    Locked

Telemetry                                                              ▐Off▌ On

Theme                                                               Light ▐Dark▌

Mode                                                                 ▐dry▌ live
── style ──
pppp.pppp....................................................................cAc
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp...............................................................oOo

xxxx.xxxxxxxxxxx.............................................................uXu
iiiiiii.ii.iiii.iiii

xxxxxxx.xxxx.................................................................uXu

cAc.ppppppppppp

oOo.pppp.pppppppp

uXu.xxxxx.xx.xxxxx
....iiiiii

ppppppppp..............................................................cAAAcssss

ppppp..............................................................ssssssscAAAAc

xxxx.................................................................xYYYxXXXXXX
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
o  fg=off.fill -- an off box's caps
O  fg=primary bg=off.fill -- an off box's cell
u  fg=surface -- a disabled box's caps
i  fg=disabled italic -- the reason a switch is disabled
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
X  fg=disabled bg=surface -- the other side and a box's cell, disabled
x  fg=disabled -- disabled
Y  fg=disabled reverse -- the chosen side, disabled
```

```wireframe 40x22 id=default-40
Wrap text                            ▐✓▌
Fold lines to fit the pane

Clock on lines                       ▐ ▌

Sync preferences                     ▐✓▌
Managed by your team

Offline mode                         ▐ ▌

▐✓▌ Auto-scroll

▐ ▌ Show dotfiles

▐✓▌ Group by owner
    Locked

Telemetry                      ▐Off▌ On

Theme                       Light ▐Dark▌

Mode                         ▐dry▌ live
```

```text
Callouts (40x22, 0-based):
1. r0-r1 c0-c39  Switch -- the whole width, hint row included, is one hit target
2. r0 c0-c8  Label -- `primary`
3. r0 c37-c39  Box, on -- the tick on `solid(accent)`, between caps
4. r3 c37-c39  Box, off -- blank on `off.fill`
5. r1 c0-c25  Hint -- `secondary`, under the label
6. r5-r8 c0-c39  Disabled -- label and box in `disabled` on the `surface` fill; the tick still says which state holds
7. r6 c0-c19  Reason -- `disabled` in italic, where a hint would stand
8. r10 c0-c14  Compact -- the box, one blank, the label; as wide as its content
9. r14-r15 c0-c17  Disabled compact -- the reason starts under the label
10. r17 c31-c39  Segments -- the chosen side is `solid(accent)` between caps, the other `secondary` on `surface`
11. r19 c27-c39  Named sides -- `labels` names them, off first
12. r21 c29-c39  Disabled segments -- the chosen side is reversed in `disabled`
```

```text
── chars ──
Wrap text                            ▐✓▌
Fold lines to fit the pane

Clock on lines                       ▐ ▌

Sync preferences                     ▐✓▌
Managed by your team

Offline mode                         ▐ ▌

▐✓▌ Auto-scroll

▐ ▌ Show dotfiles

▐✓▌ Group by owner
    Locked

Telemetry                      ▐Off▌ On

Theme                       Light ▐Dark▌

Mode                         ▐dry▌ live
── style ──
pppp.pppp............................cAc
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp.......................oOo

xxxx.xxxxxxxxxxx.....................uXu
iiiiiii.ii.iiii.iiii

xxxxxxx.xxxx.........................uXu

cAc.ppppppppppp

oOo.pppp.pppppppp

uXu.xxxxx.xx.xxxxx
....iiiiii

ppppppppp......................cAAAcssss

ppppp......................ssssssscAAAAc

xxxx.........................xYYYxXXXXXX
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
o  fg=off.fill -- an off box's caps
O  fg=primary bg=off.fill -- an off box's cell
u  fg=surface -- a disabled box's caps
i  fg=disabled italic -- the reason a switch is disabled
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
X  fg=disabled bg=surface -- the other side and a box's cell, disabled
x  fg=disabled -- disabled
Y  fg=disabled reverse -- the chosen side, disabled
```

### narrow

At 20 columns a label wraps and segments drop under their label. Below the width of the longest word, two blanks and the box, words break between characters; no word of a label or a hint is cut.

```wireframe 20x7 id=narrow-20
Hide blank rows  ▐✓▌
in the pane

▐✓▌ Auto-scroll

Send telemetry
           ▐Off▌ On
```

```text
Callouts (20x7, 0-based):
1. r0-r1 c0-c19  Switch -- the label wraps before the box, which stays on the first row
2. r1 c0-c15  Label -- its second row
3. r5-r6 c0-c19  Stacked segments -- label and sides do not fit on one row, so the sides take the next one, at the right edge
```

```text
── chars ──
Hide blank rows  ▐✓▌
in the pane

▐✓▌ Auto-scroll

Send telemetry
           ▐Off▌ On
── style ──
pppp.ppppp.pppp..cAc
pp.ppp.pppp

cAc.ppppppppppp

pppp.ppppppppp
...........cAAAcssss
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
```

### long names

A `segment` whose row does not hold both names draws the chosen one alone, between its caps, beside the label or under it as the two sides would stand. A name wider than the row ends in the truncation mark. A press or a key still asks for the other side. (owner to weigh)

```wireframe 40x4 id=long-names-40
Theme                ▐Follow the system▌

Sleep
▐Only while the computer is plugged in…▌
```

```text
Callouts (40x4, 0-based):
1. r0 c21-c39  Chosen side -- alone: the row does not hold `Follow the system` beside `Always use the dark theme`
2. r2-r3 c0-c39  Switch -- the chosen name takes the row under the label and ends in `…`
```

```text
── chars ──
Theme                ▐Follow the system▌

Sleep
▐Only while the computer is plugged in…▌
── style ──
ppppp................cAAAAAAAAAAAAAAAAAc

ppppp
cAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
c  fg=accent -- the chosen side's caps
p  fg=primary -- a label
```

### focused

The label carries the focus, one switch at a time; the looks are drawn together to compare them. Without a label the box or the word carries it.

```wireframe 80x8 id=focused-80
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane

▐✓▌ Auto-scroll

Telemetry                                                              ▐Off▌ On

▐✓▌
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c8  Label -- focused: `focus` (bold) and underlined; the box keeps its colour
2. r3 c4-c14  Compact label -- the same
3. r5 c71-c79  Segments -- the side not chosen turns from `secondary` to `primary`
4. r7 c0-c2  No label -- the box alone, filled in `focus`
```

```text
── chars ──
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane

▐✓▌ Auto-scroll

Telemetry                                                              ▐Off▌ On

▐✓▌
── style ──
FFFFFFFFF....................................................................cAc
dddd.ddddd.dd.ddd.ddd.dddd

cAc.FFFFFFFFFFF

FFFFFFFFF..............................................................cAAAcqqqq

hHh
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
h  fg=focus -- the caps of a focused box with no label
H  fg=contrast bg=focus bold -- the cell of a focused box with no label
F  fg=focus bold underline -- the focused control's label
q  fg=primary bg=surface -- the other side while focused
```

```wireframe 40x8 id=focused-40
Wrap text                            ▐✓▌
Fold lines to fit the pane

▐✓▌ Auto-scroll

Telemetry                      ▐Off▌ On

▐✓▌
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c8  Label -- focused: `focus` (bold) and underlined; the box keeps its colour
2. r3 c4-c14  Compact label -- the same
3. r5 c31-c39  Segments -- the side not chosen turns from `secondary` to `primary`
4. r7 c0-c2  No label -- the box alone, filled in `focus`
```

```text
── chars ──
Wrap text                            ▐✓▌
Fold lines to fit the pane

▐✓▌ Auto-scroll

Telemetry                      ▐Off▌ On

▐✓▌
── style ──
FFFFFFFFF............................cAc
dddd.ddddd.dd.ddd.ddd.dddd

cAc.FFFFFFFFFFF

FFFFFFFFF......................cAAAcqqqq

hHh
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
h  fg=focus -- the caps of a focused box with no label
H  fg=contrast bg=focus bold -- the cell of a focused box with no label
F  fg=focus bold underline -- the focused control's label
q  fg=primary bg=surface -- the other side while focused
```

### flip

A switch that is off, before a press.

```wireframe 80x2 id=flip-80
Wrap text                                                                    ▐ ▌
Fold lines to fit the pane
```

```text
Callouts (80x2, 0-based):
1. r0 c77-c79  Box -- blank on `off.fill`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                                                                    ▐ ▌
Fold lines to fit the pane
── style ──
pppp.pppp....................................................................oOo
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
d  fg=secondary -- a hint
o  fg=off.fill -- an off box's caps
O  fg=primary bg=off.fill -- an off box's cell
p  fg=primary -- a label
```

```wireframe 40x2 id=flip-40
Wrap text                            ▐ ▌
Fold lines to fit the pane
```

```text
Callouts (40x2, 0-based):
1. r0 c37-c39  Box -- blank on `off.fill`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                            ▐ ▌
Fold lines to fit the pane
── style ──
pppp.pppp............................oOo
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
d  fg=secondary -- a hint
o  fg=off.fill -- an off box's caps
O  fg=primary bg=off.fill -- an off box's cell
p  fg=primary -- a label
```

### flip-step-1

After the program answered `change` with the new state. Only the box's cells changed.

```wireframe 80x2 id=flip-step-1-80
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane
```

```text
Callouts (80x2, 0-based):
1. r0 c77-c79  Box -- the tick on `solid(accent)`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                                                                    ▐✓▌
Fold lines to fit the pane
── style ──
pppp.pppp....................................................................cAc
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
p  fg=primary -- a label
```

```wireframe 40x2 id=flip-step-1-40
Wrap text                            ▐✓▌
Fold lines to fit the pane
```

```text
Callouts (40x2, 0-based):
1. r0 c37-c39  Box -- the tick on `solid(accent)`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                            ▐✓▌
Fold lines to fit the pane
── style ──
pppp.pppp............................cAc
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
p  fg=primary -- a label
```

### preview

One switch of each look.

```wireframe 80x6 id=preview-80
Hide blank rows                                                              ▐✓▌
Closes up the gaps in a report

▐✓▌ Mute the bell

Theme                                                               Light ▐Dark▌
```

```text
Callouts (80x6, 0-based):
1. r0-r1 c0-c79  Default -- fills the width
2. r3 c0-c16  Compact -- as wide as its content
3. r5 c0-c79  Segment -- `Dark` chosen
```

```text
── chars ──
Hide blank rows                                                              ▐✓▌
Closes up the gaps in a report

▐✓▌ Mute the bell

Theme                                                               Light ▐Dark▌
── style ──
pppp.ppppp.pppp..............................................................cAc
dddddd.dd.ddd.dddd.dd.d.dddddd

cAc.pppp.ppp.pppp

ppppp..............................................................ssssssscAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
```

```wireframe 40x6 id=preview-40
Hide blank rows                      ▐✓▌
Closes up the gaps in a report

▐✓▌ Mute the bell

Theme                       Light ▐Dark▌
```

```text
Callouts (40x6, 0-based):
1. r0-r1 c0-c39  Default -- fills the width
2. r3 c0-c16  Compact -- as wide as its content
3. r5 c0-c39  Segment -- `Dark` chosen
```

```text
── chars ──
Hide blank rows                      ▐✓▌
Closes up the gaps in a report

▐✓▌ Mute the bell

Theme                       Light ▐Dark▌
── style ──
pppp.ppppp.pppp......................cAc
dddddd.dd.ddd.dddd.dd.d.dddddd

cAc.pppp.ppp.pppp

ppppp......................ssssssscAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
```

### Text style

The switch as a word: four fields of a form, the first with focus. The field draws the label and the switch the word.

```wireframe 80x7 id=form-row-80
   Wrap text  true

 Auto-update  true

       Clock  false

Offline mode  false
```

```text
Callouts (80x7, 0-based):
1. r0 c3-c11  Label -- the `Field`'s, in `focus`, bold: focus is in its control
2. r0 c14-c17  Focused word -- `focus`, bold
3. r2 c14-c17  Word -- `true` in `success`
4. r4 c14-c18  Word -- `false` in `secondary`
5. r6 c0-c18  Disabled -- label and word in `disabled`
```

```text
── chars ──
   Wrap text  true

 Auto-update  true

       Clock  false

Offline mode  false
── style ──
...fffffffff..ffff

.ppppppppppp..gggg

.......ppppp..ddddd

xxxxxxxxxxxx..xxxxx
── legend ──
.  default
d  fg=secondary -- the word `false`
f  fg=focus bold -- a word with no label of its own, the label of its field
g  fg=success -- the word `true`
p  fg=primary -- a label
x  fg=disabled -- disabled
```

```wireframe 40x7 id=form-row-40
   Wrap text  true

 Auto-update  true

       Clock  false

Offline mode  false
```

```text
Callouts (40x7, 0-based):
1. r0 c3-c11  Label -- the `Field`'s, in `focus`, bold: focus is in its control
2. r0 c14-c17  Focused word -- `focus`, bold
3. r2 c14-c17  Word -- `true` in `success`
4. r4 c14-c18  Word -- `false` in `secondary`
5. r6 c0-c18  Disabled -- label and word in `disabled`
```

```text
── chars ──
   Wrap text  true

 Auto-update  true

       Clock  false

Offline mode  false
── style ──
...fffffffff..ffff

.ppppppppppp..gggg

.......ppppp..ddddd

xxxxxxxxxxxx..xxxxx
── legend ──
.  default
d  fg=secondary -- the word `false`
f  fg=focus bold -- a word with no label of its own, the label of its field
g  fg=success -- the word `true`
p  fg=primary -- a label
x  fg=disabled -- disabled
```

A switch's own line under its word, and the field's hint under that.

```wireframe 80x6 id=form-note-80
   Wrap text  true
              Fold long lines

 Auto-update  false
              Managed by your team
              Checked each day
```

```text
Callouts (80x6, 0-based):
1. r1 c14-c28  Hint -- the switch's own, under the word, in `secondary`
2. r3 c14-c18  Word -- the disabled switch's, in `disabled`; the label beside it is the field's
3. r4 c14-c33  Reason -- under the word, in `disabled` italic
4. r5 c14-c29  Field's hint -- under the switch's line
```

```text
── chars ──
   Wrap text  true
              Fold long lines

 Auto-update  false
              Managed by your team
              Checked each day
── style ──
...fffffffff..ffff
..............dddd.dddd.ddddd

.ppppppppppp..xxxxx
..............iiiiiii.ii.iiii.iiii
..............dddddddddddddddd
── legend ──
.  default
d  fg=secondary -- a hint
f  fg=focus bold -- a word with no label of its own, the label of its field
i  fg=disabled italic -- the reason a switch is disabled
p  fg=primary -- a label
x  fg=disabled -- disabled
```

```wireframe 40x6 id=form-note-40
   Wrap text  true
              Fold long lines

 Auto-update  false
              Managed by your team
              Checked each day
```

```text
Callouts (40x6, 0-based):
1. r1 c14-c28  Hint -- the switch's own, under the word, in `secondary`
2. r3 c14-c18  Word -- the disabled switch's, in `disabled`; the label beside it is the field's
3. r4 c14-c33  Reason -- under the word, in `disabled` italic
4. r5 c14-c29  Field's hint -- under the switch's line
```

```text
── chars ──
   Wrap text  true
              Fold long lines

 Auto-update  false
              Managed by your team
              Checked each day
── style ──
...fffffffff..ffff
..............dddd.dddd.ddddd

.ppppppppppp..xxxxx
..............iiiiiii.ii.iiii.iiii
..............dddddddddddddddd
── legend ──
.  default
d  fg=secondary -- a hint
f  fg=focus bold -- a word with no label of its own, the label of its field
i  fg=disabled italic -- the reason a switch is disabled
p  fg=primary -- a label
x  fg=disabled -- disabled
```

In a `row` field the word and the switch's own line end at the right edge, the value column's.

```wireframe 80x8 id=form-row-note-80
Wrap text                                                                   true

Clock                                                                      false
                                                                 Fold long lines

Auto-update                                                                false
                                                         Managed by your team at
                                                                            work
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c8  Label -- the `Field`'s, in `focus`, bold: focus is in its control
2. r0 c76-c79  Focused word -- `focus`, bold
3. r2 c75-c79  Word -- `false` in `secondary`, at the right edge with a line under it or with none
4. r3 c65-c79  Hint -- the switch's own, ending under the word, in `secondary`
5. r5 c75-c79  Word -- the disabled switch's, in `disabled`
6. r6-r7 c57-c79  Reason -- wrapped, each row ending at the right edge, in `disabled` italic
```

```wireframe 40x8 id=form-row-note-40
Wrap text                           true

Clock                              false
                         Fold long lines

Auto-update                        false
                    Managed by your team
                                 at work
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c8  Label -- the `Field`'s, in `focus`, bold: focus is in its control
2. r0 c36-c39  Focused word -- `focus`, bold
3. r2 c35-c39  Word -- `false` in `secondary`, at the right edge with a line under it or with none
4. r3 c25-c39  Hint -- the switch's own, ending under the word, in `secondary`
5. r5 c35-c39  Word -- the disabled switch's, in `disabled`
6. r6-r7 c20-c39  Reason -- wrapped, each row ending at the right edge, in `disabled` italic
```

### ASCII

```wireframe 40x15 id=ascii-40
Wrap text                            [x]
Fold lines to fit the pane

Clock on lines                       [ ]

[x] Auto-scroll

[ ] Show dotfiles

Theme                       Light [Dark]

Sync preferences                     [x]
Managed by your team

Offline mode                         [ ]
```

```text
Callouts (40x15, 0-based):
1. r0 c37-c39  Box -- `[x]` while on, `[ ]` while off
2. r5 c0-c14  Compact -- the box, one blank, the label
3. r9 c27-c39  Segments -- the caps become `[` and `]`
4. r11-r14 c0-c39  Disabled -- brackets and label in `disabled`; the reason in italic
```

```text
── chars ──
Wrap text                            [x]
Fold lines to fit the pane

Clock on lines                       [ ]

[x] Auto-scroll

[ ] Show dotfiles

Theme                       Light [Dark]

Sync preferences                     [x]
Managed by your team

Offline mode                         [ ]
── style ──
pppp.pppp............................aaa
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp.......................d.d

aaa.ppppppppppp

d.d.pppp.pppppppp

ppppp......................ssssssscAAAAc

xxxx.xxxxxxxxxxx.....................xxx
iiiiiii.ii.iiii.iiii

xxxxxxx.xxxx.........................x.x
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`, and an on box's tick
a  fg=accent -- an on box's brackets
c  fg=accent -- the chosen side's caps and an on box's caps
d  fg=secondary -- a hint
i  fg=disabled italic -- the reason a switch is disabled
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
x  fg=disabled -- disabled
```

### No colour

With `NO_COLOR` the boxes stand between brackets and a reason stays italic. The first switch has focus.

```wireframe 40x11 id=no-colour-40
Wrap text                            [✓]
Fold lines to fit the pane

Clock on lines                       [ ]

Theme                       Light ▐Dark▌

Sync preferences                     [✓]
Managed by your team

Offline mode                         [ ]
```

```text
Callouts (40x11, 0-based):
1. r0 c0-c8  Label -- focused: bold and underlined
2. r0 c37-c39  Box -- between brackets, since no fill can show
3. r5 c27-c39  Segments -- the chosen side is reversed and bold; the other is dim
4. r7-r10 c0-c39  Disabled -- all dim; the reason dim and italic
```

```text
── chars ──
Wrap text                            [✓]
Fold lines to fit the pane

Clock on lines                       [ ]

Theme                       Light ▐Dark▌

Sync preferences                     [✓]
Managed by your team

Offline mode                         [ ]
── style ──
FFFFFFFFF
dddd.ddddd.dd.ddd.ddd.dddd

.....................................d.d

............................ddddd..AAAA

dddd.ddddddddddd.....................ddd
IIIIIII.II.IIII.IIII

ddddddd.dddd.........................d.d
── legend ──
.  default
A  reverse bold -- the chosen side
d  dim -- a hint, an off box, the other side, a disabled switch
F  bold underline -- the focused control's label
I  dim italic -- the reason a switch is disabled
```

## Key table

A focused switch sees a key before the program does. It never opens an editor or a menu, so in a form Enter flips it, as it does in the form's bool row.

| Key            | Precondition                             | Effect                                         | Consumed |
| -------------- | ---------------------------------------- | ---------------------------------------------- | -------- |
| Space, Enter   | focused                                  | sends `change` with the other state            | yes      |
| ←, `h`         | focused, `segment`, on                   | sends `change` with `false`                    | yes      |
| →, `l`         | focused, `segment`, off                  | sends `change` with `true`                     | yes      |
| ← →, `h` `l`   | focused, `segment`, already on that side | none                                           | yes      |
| ← →, `h` `l`   | focused, any other look                  | none                                           | no       |
| Tab, Shift-Tab | always                                   | none; focus moves to the next or previous view | no       |
| any other key  | always                                   | none                                           | no       |

A disabled switch takes no focus, so no key reaches it. The left and right arrows, and `h` and `l`, do not wrap: on the last side they do nothing.

## Mouse table

| Event | Region                             | Precondition                 | Effect                                                                | Consumed                           |
| ----- | ---------------------------------- | ---------------------------- | --------------------------------------------------------------------- | ---------------------------------- |
| click | Switch                             | enabled                      | moves focus to it, then sends `change` with the other state           | yes                                |
| click | a side                             | enabled                      | moves focus; sends `change` with that side, nothing when it is chosen | yes                                |
| click | the label of the `Field` around it | enabled, no label of its own | the same as on the switch                                             | yes                                |
| click | the label of the `Field` around it | enabled, a label of its own  | moves the focus to it and changes nothing                             | the press, when it moves the focus |
| click | Switch                             | disabled                     | none; the click falls through to the views behind                     | no                                 |
| click | its hint or reason                 | enabled                      | none, and no focus; the click falls through to the views behind       | no                                 |
| drag  | Switch                             | pressed                      | off the switch and let go there: sends nothing                        | yes                                |

- A click is a press and its release on the same switch, as on a [button](../guide.md#letting-go-on-a-button), so a drag off it takes the press back.
- **A side alone.** Where the row draws one side, a click on it is a click on the switch: it asks for the other side.
- **Touch.** The box is three cells wide and never the target: on a switch with a label, the whole of the label's rows across to the control answers, the blank cells between them included. A hint or a reason does nothing, and neither do the blank cells a line wider than the box or the label adds beside it. A `compact` switch is as wide as its label, so give it a label where a finger is to reach it. On `segment` a press on the label or the blank cells beside it flips it, so a side a few cells wide need not be hit. In a `row` field the switch's first cell, blank where its line is wider than the word, flips it too: a press on the field's label arrives there.
- Two switches one row apart leave a blank row between them that answers to neither.

## Events

| Event    | Payload                      | When                                       |
| -------- | ---------------------------- | ------------------------------------------ |
| `change` | `value`, the state asked for | a click or a key asked for the other state |

The program sets `on` in answer, or leaves it to refuse. Nothing is sent when the program sets `on` itself.

## Sizing

| Proposal                               | Result | Rule                                                                        |
| -------------------------------------- | ------ | --------------------------------------------------------------------------- |
| 80 x nil, `Wrap text` with a hint      | 80x2   | `default` takes all the width offered                                       |
| nil x nil, `Wrap text`                 | 14x1   | label, two blanks, box                                                      |
| nil x nil, `Auto-scroll`, `compact`    | 15x1   | box, one blank, label                                                       |
| 80 x nil, `Auto-scroll`, `compact`     | 15x1   | hugs its content                                                            |
| 20 x nil, `Send telemetry`, `segment`  | 20x2   | the sides go under the label when the row does not hold both and two blanks |
| 9 x nil, `segment`, no label           | 9x1    | `Off` and `On` with their blanks: the floor of the look                     |
| nil x nil, no label, `Fold long lines` | 15x2   | box or word, its line under it                                              |
| nil x 1, no label, `Fold long lines`   | 3x1    | one row: the box or the word alone                                          |
| 40 x nil, `segment`, two long names    | 40x1   | the row does not hold both: the chosen side alone, cut where too wide       |
| 1 x 1, no label                        | 1x1    | under three columns, the box's middle cell: the tick or blank; `○` unfilled |

## Colour

| Part         | Normal                         | Focused                                                    | Disabled                  | `NO_COLOR`                                                     |
| ------------ | ------------------------------ | ---------------------------------------------------------- | ------------------------- | -------------------------------------------------------------- |
| Label        | `primary`                      | `focus`, bold and underlined                               | `disabled`                | plain; bold and underlined; dim                                |
| Box, on      | `solid(accent)`, caps `accent` | the same; with no label, or no room for it, `solid(focus)` | `disabled` on `surface`   | `[✓]`; with no label, or no room for it, bold, underlined; dim |
| Box, off     | `off.fill`, caps `off.fill`    | the same; with no label, or no room for it, `solid(focus)` | a `surface` fill and caps | `[ ]`; with no label, or no room for it, bold, underlined; dim |
| Hint         | `secondary`                    | `secondary`                                                | `disabled`                | dim                                                            |
| Reason       | not drawn                      | not drawn                                                  | `disabled`, italic        | dim, italic                                                    |
| Chosen side  | `solid(accent)`                | `solid(accent)`                                            | `disabled` reversed       | reversed and bold; dim when disabled                           |
| Other side   | `secondary` on `surface`       | `primary` on `surface`                                     | `disabled` on `surface`   | dim; plain when focused                                        |
| Word `true`  | `success`                      | `focus`, bold                                              | `disabled`                | plain, the word says it; bold; dim                             |
| Word `false` | `secondary`                    | `focus`, bold                                              | `disabled`                | dim; bold when focused                                         |

## Degradation

- **`NO_COLOR`.** The box stands between brackets, `[✓]` or `[ ]`, and words keep their shapes. The chosen side is reversed and stands between its caps. A disabled switch looks like an enabled one in its box alone; its dim label and reason tell them apart.
- **ASCII.** The box is `[x]` or `[ ]`, and the caps of a side are `[` and `]`. The words `true` and `false` need no other form.
- **Narrow.** Labels, hints and reasons wrap; segments drop under their label. A `segment` whose row does not hold both names draws the chosen one alone, cut with `…` (`~` in ASCII) where that is still too wide; below nine columns it draws the box instead.
