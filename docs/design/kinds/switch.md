---
kind: view
status: implemented
wire: switch
swift: Switch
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

A setting that is on or off and takes effect at once: a settings row, a compact mark with its label, or two named sides.

TSP reference: `elements/input.md#switch`.

## Anatomy

A switch draws the state the program gives it (`on`) and asks for the other one. It never turns itself: a press or a key sends `change` with the new state, and the mark turns when the program sets `on`.

| Look         | Drawing                    | Width         | Use                                        |
| ------------ | -------------------------- | ------------- | ------------------------------------------ |
| `default`    | `Wrap text              ☑` | fills its row | a settings row: the words left, mark right |
| `compact`    | `☑ Auto-scroll`            | its content   | dense lists and toolbars                   |
| `segment`    | `Telemetry      ▐Off▌ On`  | fills its row | two sides that need names                  |
| in a `Field` | `true`, `false`            | the word      | a value column beside other values         |

- **Mark.** `☑` in `accent` while on, `☐` in `secondary` while off. The two glyphs differ in shape, so the state never rests on colour. The Nerd Font charset draws U+F14A and U+F096, each with a blank after it as its second cell ([Nerd Font cells](../tokens.md#nerd-font-cells)).
- **Label.** `primary`. It wraps, and the mark stays on its first row; in `compact`, wrapped rows start under the label's first column.
- **Hint.** Under the label in `secondary`, wrapped the same way. `segment` draws none, since the names of its sides say what they do.
- **Sides.** `segment` is the [segmented control](../tokens.md#text-roles): each side has one blank on each side of its word, and the chosen one is `solid(accent)` between caps, so the width never changes. A row that does not hold both sides draws the chosen one alone ([Degradation](#degradation)). `labels` names the sides, off first; `Off` and `On` stand in when it is absent. The other looks ignore it.
- **In a field.** With no label of its own inside a [`Field`](field.md), and in a bool row of a [form](../widgets/form.md), a switch draws the word `true` in `success` or `false` in `secondary`: the label is drawn beside it, and the value column holds words. A `variant` set on the switch wins over the word.
- **Without a label** the mark or the sides stand alone, as wide as their content. While focused the mark, like the word, is in `focus`, bold, and a side standing alone underlines its name. (owner to weigh)
- **Hover.** A switch has no hover look. (owner to weigh)
- **Disabled.** Every cell is in `disabled`, and the mark still says which state holds. A reason is the switch's tooltip, as a [button](button.md)'s is; it draws nothing in the row.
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

```wireframe 80x20 id=default-80
Wrap text                                                                      ☑
Fold lines to fit the pane

Clock on lines                                                                 ☐

Sync preferences                                                               ☑

Offline mode                                                                   ☐

☑ Auto-scroll

☐ Show dotfiles

☑ Group by owner

Telemetry                                                              ▐Off▌ On

Theme                                                               Light ▐Dark▌

Mode                                                                 ▐dry▌ live
```

```text
Callouts (80x20, 0-based):
1. r0-r1 c0-c79  Switch -- the whole width, hint row included, is one hit target
2. r0 c0-c8  Label -- `primary`
3. r0 c79  Mark -- `☑` in `accent` while on; `☐` in `secondary` while off (r3)
4. r1 c0-c25  Hint -- `secondary`, under the label
5. r5-r7 c0-c79  Disabled -- label and mark in `disabled`; the mark still says on or off
6. r9 c0-c12  Compact -- the mark, one blank, the label; as wide as its content
7. r13 c0-c15  Disabled compact -- all in `disabled`
8. r15 c71-c79  Segments -- the chosen side is `solid(accent)` between caps, the other `secondary` on `surface`
9. r17 c67-c79  Named sides -- `labels` names them, off first
10. r19 c69-c79  Disabled segments -- the chosen side is reversed in `disabled`
```

```text
── chars ──
Wrap text                                                                      ☑
Fold lines to fit the pane

Clock on lines                                                                 ☐

Sync preferences                                                               ☑

Offline mode                                                                   ☐

☑ Auto-scroll

☐ Show dotfiles

☑ Group by owner

Telemetry                                                              ▐Off▌ On

Theme                                                               Light ▐Dark▌

Mode                                                                 ▐dry▌ live
── style ──
pppp.pppp......................................................................a
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp.................................................................d

xxxx.xxxxxxxxxxx...............................................................x

xxxxxxx.xxxx...................................................................x

a.ppppppppppp

d.pppp.pppppppp

x.xxxxx.xx.xxxxx

ppppppppp..............................................................cAAAcssss

ppppp..............................................................ssssssscAAAAc

xxxx.................................................................xYYYxXXXXXX
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
X  fg=disabled bg=surface -- the other side, disabled
x  fg=disabled -- disabled
Y  fg=disabled reverse -- the chosen side, disabled
```

```wireframe 40x20 id=default-40
Wrap text                              ☑
Fold lines to fit the pane

Clock on lines                         ☐

Sync preferences                       ☑

Offline mode                           ☐

☑ Auto-scroll

☐ Show dotfiles

☑ Group by owner

Telemetry                      ▐Off▌ On

Theme                       Light ▐Dark▌

Mode                         ▐dry▌ live
```

```text
Callouts (40x20, 0-based):
1. r0-r1 c0-c39  Switch -- the whole width, hint row included, is one hit target
2. r0 c0-c8  Label -- `primary`
3. r0 c39  Mark -- `☑` in `accent` while on; `☐` in `secondary` while off (r3)
4. r1 c0-c25  Hint -- `secondary`, under the label
5. r5-r7 c0-c39  Disabled -- label and mark in `disabled`; the mark still says on or off
6. r9 c0-c12  Compact -- the mark, one blank, the label; as wide as its content
7. r13 c0-c15  Disabled compact -- all in `disabled`
8. r15 c31-c39  Segments -- the chosen side is `solid(accent)` between caps, the other `secondary` on `surface`
9. r17 c27-c39  Named sides -- `labels` names them, off first
10. r19 c29-c39  Disabled segments -- the chosen side is reversed in `disabled`
```

```text
── chars ──
Wrap text                              ☑
Fold lines to fit the pane

Clock on lines                         ☐

Sync preferences                       ☑

Offline mode                           ☐

☑ Auto-scroll

☐ Show dotfiles

☑ Group by owner

Telemetry                      ▐Off▌ On

Theme                       Light ▐Dark▌

Mode                         ▐dry▌ live
── style ──
pppp.pppp..............................a
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp.........................d

xxxx.xxxxxxxxxxx.......................x

xxxxxxx.xxxx...........................x

a.ppppppppppp

d.pppp.pppppppp

x.xxxxx.xx.xxxxx

ppppppppp......................cAAAcssss

ppppp......................ssssssscAAAAc

xxxx.........................xYYYxXXXXXX
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
X  fg=disabled bg=surface -- the other side, disabled
x  fg=disabled -- disabled
Y  fg=disabled reverse -- the chosen side, disabled
```

### narrow

At 20 columns a label wraps and segments drop under their label. Below the width of the longest word, two blanks and the mark, words break between characters; no word of a label or a hint is cut.

```wireframe 20x7 id=narrow-20
Wrap long lines    ☑
in the pane

☑ Auto-scroll

Send telemetry
           ▐Off▌ On
```

```text
Callouts (20x7, 0-based):
1. r0-r1 c0-c19  Switch -- the label wraps before the mark, which stays on the first row
2. r1 c0-c15  Label -- its second row
3. r5-r6 c0-c19  Stacked segments -- label and sides do not fit on one row, so the sides take the next one, at the right edge
```

```text
── chars ──
Wrap long lines    ☑
in the pane

☑ Auto-scroll

Send telemetry
           ▐Off▌ On
── style ──
pppp.pppp.ppppp....a
pp.ppp.pppp

a.ppppppppppp

pppp.ppppppppp
...........cAAAcssss
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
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

The label carries the focus, one switch at a time; the looks are drawn together to compare them. Without a label the mark or the word carries it.

```wireframe 80x8 id=focused-80
Wrap text                                                                      ☑
Fold lines to fit the pane

☑ Auto-scroll

Telemetry                                                              ▐Off▌ On

☑
```

```text
Callouts (80x8, 0-based):
1. r0 c0-c8  Label -- focused: `focus` (bold) and underlined; the mark keeps its colour
2. r3 c2-c12  Compact label -- the same
3. r5 c71-c79  Segments -- the side not chosen turns from `secondary` to `primary`
4. r7 c0  No label -- the mark alone, in `focus`, bold
```

```text
── chars ──
Wrap text                                                                      ☑
Fold lines to fit the pane

☑ Auto-scroll

Telemetry                                                              ▐Off▌ On

☑
── style ──
FFFFFFFFF......................................................................a
dddd.ddddd.dd.ddd.ddd.dddd

a.FFFFFFFFFFF

FFFFFFFFF..............................................................cAAAcqqqq

f
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- a mark or word with no label of its own, the label of its field
q  fg=primary bg=surface -- the other side while focused
```

```wireframe 40x8 id=focused-40
Wrap text                              ☑
Fold lines to fit the pane

☑ Auto-scroll

Telemetry                      ▐Off▌ On

☑
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c8  Label -- focused: `focus` (bold) and underlined; the mark keeps its colour
2. r3 c2-c12  Compact label -- the same
3. r5 c31-c39  Segments -- the side not chosen turns from `secondary` to `primary`
4. r7 c0  No label -- the mark alone, in `focus`, bold
```

```text
── chars ──
Wrap text                              ☑
Fold lines to fit the pane

☑ Auto-scroll

Telemetry                      ▐Off▌ On

☑
── style ──
FFFFFFFFF..............................a
dddd.ddddd.dd.ddd.ddd.dddd

a.FFFFFFFFFFF

FFFFFFFFF......................cAAAcqqqq

f
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- a mark or word with no label of its own, the label of its field
q  fg=primary bg=surface -- the other side while focused
```

### flip

A switch that is off, before a press.

```wireframe 80x2 id=flip-80
Wrap text                                                                      ☐
Fold lines to fit the pane
```

```text
Callouts (80x2, 0-based):
1. r0 c79  Mark -- `☐`, `secondary`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                                                                      ☐
Fold lines to fit the pane
── style ──
pppp.pppp......................................................................d
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
```

```wireframe 40x2 id=flip-40
Wrap text                              ☐
Fold lines to fit the pane
```

```text
Callouts (40x2, 0-based):
1. r0 c39  Mark -- `☐`, `secondary`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                              ☐
Fold lines to fit the pane
── style ──
pppp.pppp..............................d
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
```

### flip-step-1

After the program answered `change` with the new state. Only the mark's cell changed.

```wireframe 80x2 id=flip-step-1-80
Wrap text                                                                      ☑
Fold lines to fit the pane
```

```text
Callouts (80x2, 0-based):
1. r0 c79  Mark -- `☑`, `accent`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                                                                      ☑
Fold lines to fit the pane
── style ──
pppp.pppp......................................................................a
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
a  fg=accent -- an on mark
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
```

```wireframe 40x2 id=flip-step-1-40
Wrap text                              ☑
Fold lines to fit the pane
```

```text
Callouts (40x2, 0-based):
1. r0 c39  Mark -- `☑`, `accent`
2. r1 c0-c25  Hint -- unchanged
```

```text
── chars ──
Wrap text                              ☑
Fold lines to fit the pane
── style ──
pppp.pppp..............................a
dddd.ddddd.dd.ddd.ddd.dddd
── legend ──
.  default
a  fg=accent -- an on mark
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
```

### preview

One switch of each look.

```wireframe 80x6 id=preview-80
Wrap long lines                                                                ☑
Soft-wrap instead of scrolling

☑ Follow output

Theme                                                               Light ▐Dark▌
```

```text
Callouts (80x6, 0-based):
1. r0-r1 c0-c79  Default -- fills the width
2. r3 c0-c14  Compact -- as wide as its content
3. r5 c0-c79  Segment -- `Dark` chosen
```

```text
── chars ──
Wrap long lines                                                                ☑
Soft-wrap instead of scrolling

☑ Follow output

Theme                                                               Light ▐Dark▌
── style ──
pppp.pppp.ppppp................................................................a
ddddddddd.ddddddd.dd.ddddddddd

a.pppppp.pppppp

ppppp..............................................................ssssssscAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
```

```wireframe 40x6 id=preview-40
Wrap long lines                        ☑
Soft-wrap instead of scrolling

☑ Follow output

Theme                       Light ▐Dark▌
```

```text
Callouts (40x6, 0-based):
1. r0-r1 c0-c39  Default -- fills the width
2. r3 c0-c14  Compact -- as wide as its content
3. r5 c0-c39  Segment -- `Dark` chosen
```

```text
── chars ──
Wrap long lines                        ☑
Soft-wrap instead of scrolling

☑ Follow output

Theme                       Light ▐Dark▌
── style ──
pppp.pppp.ppppp........................a
ddddddddd.ddddddd.dd.ddddddddd

a.pppppp.pppppp

ppppp......................ssssssscAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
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
d  fg=secondary -- a hint, an off mark
f  fg=focus bold -- a mark or word with no label of its own, the label of its field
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
d  fg=secondary -- a hint, an off mark
f  fg=focus bold -- a mark or word with no label of its own, the label of its field
g  fg=success -- the word `true`
p  fg=primary -- a label
x  fg=disabled -- disabled
```

### ASCII

```wireframe 40x10 id=ascii-40
Wrap text                            [x]
Fold lines to fit the pane

Clock on lines                       [ ]

[x] Auto-scroll

[ ] Show dotfiles

Theme                       Light [Dark]
```

```text
Callouts (40x10, 0-based):
1. r0 c37-c39  Mark -- `[x]` while on, `[ ]` while off: three cells
2. r5 c0-c14  Compact -- the mark, one blank, the label
3. r9 c27-c39  Segments -- the caps become `[` and `]`
```

```text
── chars ──
Wrap text                            [x]
Fold lines to fit the pane

Clock on lines                       [ ]

[x] Auto-scroll

[ ] Show dotfiles

Theme                       Light [Dark]
── style ──
pppp.pppp............................aaa
dddd.ddddd.dd.ddd.ddd.dddd

ppppp.pp.ppppp.......................d.d

aaa.ppppppppppp

d.d.pppp.pppppppp

ppppp......................ssssssscAAAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- the chosen side, `solid(accent)`
a  fg=accent -- an on mark
c  fg=accent -- the chosen side's caps
d  fg=secondary -- a hint, an off mark
p  fg=primary -- a label
s  fg=secondary bg=surface -- the other side, on the well
```

### No colour

With `NO_COLOR` the marks are the same. The first switch has focus.

```wireframe 40x8 id=no-colour-40
Wrap text                              ☑
Fold lines to fit the pane

Clock on lines                         ☐

Theme                       Light ▐Dark▌

Sync preferences                       ☑
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c8  Label -- focused: bold and underlined
2. r5 c27-c39  Segments -- the chosen side is reversed and bold; the other is dim
3. r7 c0-c39  Disabled -- all dim
```

```text
── chars ──
Wrap text                              ☑
Fold lines to fit the pane

Clock on lines                         ☐

Theme                       Light ▐Dark▌

Sync preferences                       ☑
── style ──
FFFFFFFFF
dddd.ddddd.dd.ddd.ddd.dddd

.......................................d

............................ddddd..AAAA

dddd.ddddddddddd.......................d
── legend ──
.  default
A  reverse bold -- the chosen side
d  dim -- a hint, an off mark, the other side, a disabled switch
F  bold underline -- the focused control's label
```

## Key table

A focused switch sees a key before the program does. It never opens an editor or a menu, so in a form Enter flips it, as it does in the form's bool row.

| Key            | Precondition                             | Effect                                         | Consumed |
| -------------- | ---------------------------------------- | ---------------------------------------------- | -------- |
| Space, Enter   | focused                                  | sends `change` with the other state            | yes      |
| ←              | focused, `segment`, on                   | sends `change` with `false`                    | yes      |
| →              | focused, `segment`, off                  | sends `change` with `true`                     | yes      |
| ← →            | focused, `segment`, already on that side | none                                           | yes      |
| ← →            | focused, any other look                  | none                                           | no       |
| Tab, Shift-Tab | always                                   | none; focus moves to the next or previous view | no       |
| any other key  | always                                   | none                                           | no       |

A disabled switch takes no focus, so no key reaches it. The left and right arrows do not wrap: on the last side they do nothing.

## Mouse table

| Event | Region                             | Precondition | Effect                                                                | Consumed |
| ----- | ---------------------------------- | ------------ | --------------------------------------------------------------------- | -------- |
| click | Switch                             | enabled      | moves focus to it, then sends `change` with the other state           | yes      |
| click | a side                             | enabled      | moves focus; sends `change` with that side, nothing when it is chosen | yes      |
| click | the label of the `Field` around it | enabled      | the same as on the switch                                             | yes      |
| click | Switch                             | disabled     | none; the click falls through to the views behind                     | no       |
| drag  | Switch                             | pressed      | off the switch and let go there: sends nothing                        | yes      |

- A click is a press and its release on the same switch, as on a [button](../guide.md#letting-go-on-a-button), so a drag off it takes the press back.
- **A side alone.** Where the row draws one side, a click on it is a click on the switch: it asks for the other side.
- **Touch.** The mark is one cell wide and never the target: every cell of the switch answers, the blank cells between label and mark and the hint's row included. A `compact` switch is as wide as its label, so give it a label where a finger is to reach it. On `segment` a press on the label or the blank cells flips it, so a side a few cells wide need not be hit.
- Two switches one row apart leave a blank row between them that answers to neither.

## Events

| Event    | Payload                      | When                                       |
| -------- | ---------------------------- | ------------------------------------------ |
| `change` | `value`, the state asked for | a click or a key asked for the other state |

The program sets `on` in answer, or leaves it to refuse. Nothing is sent when the program sets `on` itself.

## Sizing

| Proposal                              | Result | Rule                                                                        |
| ------------------------------------- | ------ | --------------------------------------------------------------------------- |
| 80 x nil, `Wrap text` with a hint     | 80x2   | `default` fills the width it is given                                       |
| nil x nil, `Wrap text`                | 12x1   | label, two blanks, mark                                                     |
| nil x nil, `Auto-scroll`, `compact`   | 13x1   | mark, one blank, label; ASCII is 15x1                                       |
| 80 x nil, `Auto-scroll`, `compact`    | 13x1   | hugs its content                                                            |
| 20 x nil, `Send telemetry`, `segment` | 20x2   | the sides go under the label when the row does not hold both and two blanks |
| 9 x nil, `segment`, no label          | 9x1    | `Off` and `On` with their blanks: the floor of the look                     |
| 40 x nil, `segment`, two long names   | 40x1   | the row does not hold both: the chosen side alone, cut where too wide       |
| 1 x 1, no label                       | 1x1    | the mark alone; ASCII needs three columns                                   |

## Colour

| Part         | Normal                   | Focused                                  | Disabled                | `NO_COLOR`                                                     |
| ------------ | ------------------------ | ---------------------------------------- | ----------------------- | -------------------------------------------------------------- |
| Label        | `primary`                | `focus`, bold and underlined             | `disabled`              | plain; bold and underlined; dim                                |
| Mark, on     | `accent`                 | `accent`; with no label `focus`, bold    | `disabled`              | plain, the glyph says it; bold when focused with no label; dim |
| Mark, off    | `secondary`              | `secondary`; with no label `focus`, bold | `disabled`              | dim; bold when focused with no label                           |
| Hint         | `secondary`              | `secondary`                              | `disabled`              | dim                                                            |
| Chosen side  | `solid(accent)`          | `solid(accent)`                          | `disabled` reversed     | reversed and bold; dim when disabled                           |
| Other side   | `secondary` on `surface` | `primary` on `surface`                   | `disabled` on `surface` | dim; plain when focused                                        |
| Word `true`  | `success`                | `focus`, bold                            | `disabled`              | plain, the word says it; bold; dim                             |
| Word `false` | `secondary`              | `focus`, bold                            | `disabled`              | dim; bold when focused                                         |

## Degradation

- **`NO_COLOR`.** Marks and words keep their shapes. The chosen side is reversed and stands between its caps. A disabled switch that is off looks like an enabled one in its mark alone; its dim label tells them apart.
- **ASCII.** The mark is `[x]` or `[ ]`, two cells wider, and the caps are `[` and `]`. The words `true` and `false` need no other form.
- **Narrow.** Labels and hints wrap; segments drop under their label. A `segment` whose row does not hold both names draws the chosen one alone, cut with `…` (`~` in ASCII) where that is still too wide; below nine columns it draws the mark instead.

## Open questions

- **The mark's glyph.** Proposed: `☑` and `☐`, one cell, a shape every terminal font holds, and the same mark a list's multiple selection reads as. The first alternative is a track with a thumb, which looks like a switch but takes four cells and tells on from off by the thumb's side alone; the second is the word, wider but readable at arm's length. (owner to weigh)

```text
mark      Wrap text                      ☑     Clock on lines                 ☐
track     Wrap text                   ━━━●     Clock on lines              ○───
```

- **Where the mark sits.** Proposed: at the right edge, so a column of settings lines its marks up with the other controls' values. In a row 80 columns wide it is far from its label, so a page keeps a settings column to about 60 columns. The alternative puts it before the label at every width, as `compact` does. (owner to weigh)

```text
right     Wrap text                                                  ☑
          Fold lines to fit the pane
left      ☑ Wrap text
            Fold lines to fit the pane
```

- **The reason a switch is disabled.** Proposed: a tooltip only, as a button's. A phone has no pointer to hover with, so the alternative draws the reason in the hint's place while the switch is disabled. (owner to weigh)

```text
tooltip   Sync preferences                                           ☑
drawn     Sync preferences                                           ☑
          Managed by your team
```
