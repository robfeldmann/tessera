---
kind: view
status: implemented
wire: select
swift: Picker
page: Input
group: choices
milestone: 3
cells: drawn
described: true
props:
- active
- cursor
- disabled
- empty
- label
- open
- options
- placeholder
- query
- search
- size
- total
- value
- variant
---

# Select

Opens a menu to choose one value: a well, a quiet trigger, or a well that searches.

TSP reference: `elements/input.md#select`.

This page records the kind `select`, which a terminal that draws itself receives, and the menu in cells. [`Picker`](../widgets/picker.md) is the view a program writes, and its style says whether it draws one of these triggers. The menu is its default style.

How a program writes it is in the documentation of [`Picker`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Picker.md).

It suits more than four values. For two to four that fit on a row, a [`Picker`](../widgets/picker.md#styles) with radio buttons or segments shows them all; for many hundreds, or rows that need columns or a preview, use a [`SearchPanel`](picker.md).

## Anatomy

- **Trigger, `field`** (the default): one row, the width its [Field](field.md) gives it, which in a form is the rest of the row, else 24 columns. The `label` in `secondary`, the value, and `▾` at the right. It is the well of an [Input](input.md), so a form reads as one: a `surface` fill, with focus and without; the half blocks `▌ ▐` in `focus` on it with focus; the edges `│ │` in `error` when invalid, and `▌ ▐` in `error` when it has focus too. When it takes no input it keeps its fill, everything in it is `disabled`, and the reason for that, when it has one, stands in italic under it, from its first column, wrapping at its width, so it never widens the select. `sm` is the same row, as wide as its value.
- **Trigger, `quiet`**: as wide as its value, with no fill. Focus and errors draw the same edges, in the blank cell it keeps on each side.
- **Menu**: the menu of [MenuBar](menubar.md): one ring, `▌` and a fill for the current row. It is at least as wide as the trigger. It opens on the row after the trigger, [as every layer does](overlay.md#placement), and shows at most ten lines at a time. The menu is a ring of its own rather than joined to the field: a joined drawing would have to continue the field's solid half blocks.
- **Option**: a mark column, the label, and the `detail` at the right edge in `secondary`. The value has `✔` in the mark column in place of its icon; the trigger shows the icon of the value. A `group` draws a header over its first option. Each option has a value of its own.
- **Query line**: with `search`, the open field is a text field that keeps its name. Its `label` stays where it stood, then come the `search` icon, in `secondary`, the query and, at the right end, the count. The icon draws with a Nerd Font and as `[/]` in ASCII; plain Unicode has no glyph for it, so it is left out. (owner to weigh) The alternative gives plain Unicode `⌕` in the [icon table](../tokens.md), for every kind that draws `search`. While the query is empty, the hint `Type to search…` stands in `secondary` with the cursor on its first letter, or the program's `placeholder` when it sets one. That one text also stands in the closed field without a value, so a program with a searchable select words it for both; the `✔` in the menu keeps the chosen value in sight. As the field narrows, the count goes first, then the label, then the icon, so the query keeps at least 8 cells for as long as it can, and scrolls to its caret; the count shows wherever the parts that stay leave it room. A `quiet` or `sm` trigger, as narrow as its value, keeps its value, and the query heads the menu, over a rule, with the same icon and hint.

## The layer rule

[The rule for every layer](overlay.md#the-layer-rule), with no departure. The trigger has focus before the menu opens, so it has focus again after. A press on the trigger while the menu is open closes it and is not a press outside.

## Looks

```wireframe 80x13 id=looks-80
             field                           quiet

At rest      eu-west-1            ▾          eu-west-1 ▾

Focus       ▌eu-west-1            ▾▐        ▌eu-west-1 ▾▐

Invalid     │eu-west-1            ▾│        │eu-west-1 ▾│
             Pick another region
  focused   ▌eu-west-1            ▾▐        ▌eu-west-1 ▾▐
             Pick another region
Disabled     eu-west-1            ▾          eu-west-1 ▾

sm           eu-west-1 ▾
```

```text
── chars ──
             field                           quiet

At rest      eu-west-1            ▾          eu-west-1 ▾

Focus       ▌eu-west-1            ▾▐        ▌eu-west-1 ▾▐

Invalid     │eu-west-1            ▾│        │eu-west-1 ▾│
             Pick another region
  focused   ▌eu-west-1            ▾▐        ▌eu-west-1 ▾▐
             Pick another region
Disabled     eu-west-1            ▾          eu-west-1 ▾

sm           eu-west-1 ▾
── style ──
.............ddddd...........................ddddd

ddddddd.....uuuuuuuuuuuuuuuuuuuuuuvu...................d

ddddd.......FuuuuuuuuussssssssssssvF........Hrrrrrrrrr.tH

ddddddd.....yuuuuuuuuuuuuuuuuuuuuuvy........e..........de
.............eeeeeeeeeeeeeeeeeee
ddddddddd...GuuuuuuuuussssssssssssvG........qrrrrrrrrr.tq
.............eeeeeeeeeeeeeeeeeee
dddddddd....wwwwwwwwwwwwwwwwwwwwwwww........xxxxxxxxxx.xx

dd..........uuuuuuuuuuuvu
── legend ──
.  default
y  fg=error bg=surface -- the edges of an invalid field
d  fg=secondary -- keys, details, headers and captions
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
x  fg=disabled -- a disabled row or control
w  fg=disabled bg=surface -- a disabled field
e  fg=error -- the error tone
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
G  fg=error bg=surface bold -- focused and invalid
H  fg=focus bold -- the edges of a focused `quiet` trigger
r  fg=primary -- the value of a `quiet` trigger
t  fg=secondary -- the `▾` of a `quiet` trigger
q  fg=error bold
```

```wireframe 40x13 id=looks-40
           field

At rest    eu-west-1            ▾

Focus     ▌eu-west-1            ▾▐

Invalid   │eu-west-1            ▾│
           Pick another region
  focused ▌eu-west-1            ▾▐
           Pick another region
Disabled   eu-west-1            ▾

sm         eu-west-1 ▾
```

## States

The page is a settings form. The labels at the left are the form's; `Model` on a trigger is the kind's own `label`.

### default

A value with a label, a placeholder in `sm`, and a disabled select.

```wireframe 80x15 id=default-80
Settings  acme-api

      Review   Model  Heron 4.5                                               ▾

        Zone   Select a zone… ▾

    Fallback   haiku                                                          ▾

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review   Model  Heron 4.5                                               ▾

        Zone   Select a zone… ▾

    Fallback   haiku                                                          ▾

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uvvvvvuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uvvvvvvvvvvvvvvuvu

..............wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQQA
── legend ──
.  default
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
w  fg=disabled bg=surface -- a disabled field
```

```wireframe 40x15 id=default-40
Settings  acme-api

      Review   Model  Heron 4.5       ▾

        Zone   Select a zone… ▾

    Fallback   haiku                  ▾

     Timeout   30 s

      Notify   #deploys               ▾

   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

### menu

The `field` look, open, with the cursor on another option than the value.

```wireframe 80x15 id=menu-80
Settings  acme-api

      Review  ▌Model  Heron 4.5                                               ▾▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │  ✔ Heron 4.5                                          $3 / $15 │
       Owner  │▌   Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```text
Callouts (80x15, 0-based):
1. r2 c14-c79      Trigger -- the field, with the half-block edges of focus; it keeps the value until another is chosen
2. r3-r11 c14-c79  Menu -- on the next row, its left edge on the field's; at least as wide as the field
3. r4 c15-c78      Group -- a header: the cursor skips it
4. r5 c17          Check -- the value; the cursor is somewhere else
5. r6 c15-c78      Option -- current: label at the left, detail at the right
6. r8 c15-c78      Disabled option -- shown, never current
7. r3-r11 c0-c13   Outside -- every cell that is not the trigger's or the menu's
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  Heron 4.5                                               ▾▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │  ✔ Heron 4.5                                          $3 / $15 │
       Owner  │▌   Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..FvvvvvssuuuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssvF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L..ddddddddd.....................................................L
..............L..kk...................................................dddddddd.L
..............LBSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSTTTTTTTTTSL
..............L........................................................ddddddd.L
..............L....xxxxxxxx............................................xxxxxxx.L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L................................................................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
x  fg=disabled -- a disabled row or control
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
```

```wireframe 40x15 id=menu-40
Settings  acme-api

      Review  ▌Model  Heron 4.5       ▾▐
              ╭────────────────────────╮
      Region  │  Anthropic             │
              │  ✔ Heron 4.5  $3 / $15 │
       Owner  │▌   Opus 4.1  $15 / $75 │
              │    Haiku 4.5   $1 / $5 │
     Timeout  │    Sonnet 3    retired │
              ├────────────────────────┤
      Notify  │    auto                │
              ╰────────────────────────╯
   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

At 34 columns the menu has moved left until it fits, so its edge is no longer under the field's.

```wireframe 34x15 id=menu-34
Settings  acme-api

      Review  ▌Model  Heron 4.5 ▾▐
        ╭────────────────────────╮
      Re│  Anthropic             │
        │  ✔ Heron 4.5  $3 / $15 │
       O│▌   Opus 4.1  $15 / $75 │
        │    Haiku 4.5   $1 / $5 │
     Tim│    Sonnet 3    retired │
        ├────────────────────────┤
      No│    auto                │
        ╰────────────────────────╯
   Log level   info             ▾

▐Save  ⌃ s▌   Discard
```

The `quiet` look, open. Its menu is the same: the value has a check here too, where the reference only tints it, because a tint is lost without colour.

```wireframe 80x15 id=menu-quiet-80
Settings  acme-api

      Review  ▌Model  Heron 4.5 ▾▐
              ╭────────────────────────╮
      Region  │  Anthropic             │                                      ▾
              │  ✔ Heron 4.5  $3 / $15 │
       Owner  │    Opus 4.1  $15 / $75 │
              │▌   Haiku 4.5   $1 / $5 │
     Timeout  │    Sonnet 3    retired │
              ├────────────────────────┤
      Notify  │    auto                │                                      ▾
              ╰────────────────────────╯
   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  Heron 4.5 ▾▐
              ╭────────────────────────╮
      Region  │  Anthropic             │                                      ▾
              │  ✔ Heron 4.5  $3 / $15 │
       Owner  │    Opus 4.1  $15 / $75 │
              │▌   Haiku 4.5   $1 / $5 │
     Timeout  │    Sonnet 3    retired │
              ├────────────────────────┤
      Notify  │    auto                │                                      ▾
              ╰────────────────────────╯
   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..rttttt..qqqqqqqqq.tr
..............LLLLLLLLLLLLLLLLLLLLLLLLLL
..............L..ddddddddd.............Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
..............L..kk...........dddddddd.L
..............L..............ddddddddd.Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
..............LBSSSSSSSSSSSSSSSTTTTTTTSL
..............L....xxxxxxxx....xxxxxxx.Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
..............LLLLLLLLLLLLLLLLLLLLLLLLLL
..............L........................Luuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu
..............LLLLLLLLLLLLLLLLLLLLLLLLLL
..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
x  fg=disabled -- a disabled row or control
r  fg=focus bold -- the edges of a focused `quiet` trigger
t  fg=secondary -- the `▾` of a `quiet` trigger
q  fg=primary -- the value of a `quiet` trigger
```

```wireframe 40x15 id=menu-quiet-40
Settings  acme-api

      Review  ▌Model  Heron 4.5 ▾▐
              ╭────────────────────────╮
      Region  │  Anthropic             │
              │  ✔ Heron 4.5  $3 / $15 │
       Owner  │    Opus 4.1  $15 / $75 │
              │▌   Haiku 4.5   $1 / $5 │
     Timeout  │    Sonnet 3    retired │
              ├────────────────────────┤
      Notify  │    auto                │
              ╰────────────────────────╯
   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

### menu-step-1

`Opus 4.1` has been chosen: the menu is closed, the program has answered `change` with the new value, and the first trigger has its focus back.

```wireframe 80x15 id=menu-chosen-80
Settings  acme-api

      Review  ▌Model  Opus 4.1                                                ▾▐

       Draft   Model  Opus 4.1 ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```wireframe 40x15 id=menu-chosen-40
Settings  acme-api

      Review  ▌Model  Opus 4.1        ▾▐

       Draft   Model  Opus 4.1 ▾

       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

### search

The query is `son`, typed after the field's label. The program gives the options that match and `total`, so the count reads `3 of 24`. `Heron 4.5` is there because the program matched its id, so its label has no match to mark. Matches are bold in `accent`. `▏` stands for the terminal's own cursor.

```wireframe 80x13 id=search-80
Settings  acme-api

      Review  ▌Model  son▏                                              3 of 24▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │▌ ✔ Heron 4.5                                              200k │
       Owner  │    Sonnet 4                                               200k │
              │  Perplexity                                                    │
     Timeout  │    Sonar Pro                                              200k │
              ╰────────────────────────────────────────────────────────────────╯
      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  son▏                                              3 of 24▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │▌ ✔ Heron 4.5                                              200k │
       Owner  │    Sonnet 4                                               200k │
              │  Perplexity                                                    │
     Timeout  │    Sonar Pro                                              200k │
              ╰────────────────────────────────────────────────────────────────╯
      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..FvvvvvssuuuCssssssssssssssssssssssssssssssssssssssssssssssvvvvvvvF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L..ddddddddd.....................................................L
..............LBSBBSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSTTTTSL
..............L....mmm....................................................dddd.L
..............L..dddddddddd....................................................L
..............L....mmm....................................................dddd.L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............suuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssvs

APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
m  fg=accent bold -- a match
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
C  fg=focus bg=surface -- the caret, a stand-in for the terminal's own cursor
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
```

```wireframe 40x13 id=search-40
Settings  acme-api

      Review  ▌Model  son▏      3 of 24▐
              ╭────────────────────────╮
      Region  │  Anthropic             │
              │▌ ✔ Heron 4.5      200k │
       Owner  │    Sonnet 4       200k │
              │  Perplexity            │
     Timeout  │    Sonar Pro      200k │
              ╰────────────────────────╯
      Notify   #deploys               ▾

▐Save  ⌃ s▌   Discard
```

Just opened, the query is empty: the field keeps its label and hints at what to type, and the `✔` in the menu marks the value.

```wireframe 80x13 id=search-empty-80
Settings  acme-api

      Review  ▌Model  Type to search…                                         5▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │▌ ✔ Heron 4.5                                          $3 / $15 │
       Owner  │    Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  Type to search…                                         5▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │▌ ✔ Heron 4.5                                          $3 / $15 │
       Owner  │    Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..FvvvvvssvvvvvvvvvvvvvvvsssssssssssssssssssssssssssssssssssssssssvF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L..ddddddddd.....................................................L
..............LBSBBSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSTTTTTTTTSL
..............L......................................................ddddddddd.L
..............L........................................................ddddddd.L
..............L....xxxxxxxx............................................xxxxxxx.L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L................................................................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
T  fg=secondary bg=selection.fill -- keys and details on the current row
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
x  fg=disabled -- a disabled row or control
```

```wireframe 40x13 id=search-empty-40
Settings  acme-api

      Review  ▌Model  Type to search… 5▐
              ╭────────────────────────╮
      Region  │  Anthropic             │
              │▌ ✔ Heron 4.5  $3 / $15 │
       Owner  │    Opus 4.1  $15 / $75 │
              │    Haiku 4.5   $1 / $5 │
     Timeout  │    Sonnet 3    retired │
              ├────────────────────────┤
      Notify  │    auto                │
              ╰────────────────────────╯
▐Save  ⌃ s▌   Discard
```

A `quiet` select with an empty query: the trigger keeps its value, and the query line heads the menu and shows the program's placeholder, which wins over the hint, with the terminal's cursor on the first letter.

```wireframe 80x13 id=search-quiet-80
Settings  acme-api

     Project  ▌Repo  acme-api ▾▐
              ╭─────────────────────╮
      Region  │ Find a project…   3 │                                         ▾
              ├─────────────────────┤
       Owner  │▌ ✔ acme-api         │
              │    acme-web         │
     Timeout  │    acme-docs        │
              ╰─────────────────────╯
      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

     Project  ▌Repo  acme-api ▾▐
              ╭─────────────────────╮
      Region  │ Find a project…   3 │                                         ▾
              ├─────────────────────┤
       Owner  │▌ ✔ acme-api         │
              │    acme-web         │
     Timeout  │    acme-docs        │
              ╰─────────────────────╯
      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

.....HHHHHHH..Hdddd..qqqqqqqq.dH
..............LLLLLLLLLLLLLLLLLLLLLLL
......qqqqqq..L.ddddddddddddddd...d.Lsssssssssssssssssssssssssssssssssssssssssvs
..............LLLLLLLLLLLLLLLLLLLLLLL
.......qqqqq..LBSBBSSSSSSSSSSSSSSSSSLsssssssssssssssssssssssssssssssssssssssssss
..............L.....................L
.....qqqqqqq..L.....................Lsssssssssssssssssssssssssssssssssssssssssss
..............LLLLLLLLLLLLLLLLLLLLLLL
......qqqqqq..suuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssvs

APPPPQQQQQA...qqqqqqq
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
q  fg=primary -- the value of a `quiet` trigger
s  bg=surface -- the well
```

```wireframe 40x13 id=search-quiet-40
Settings  acme-api

     Project  ▌Repo  acme-api ▾▐
              ╭─────────────────────╮
      Region  │ Find a project…   3 │ ▾
              ├─────────────────────┤
       Owner  │▌ ✔ acme-api         │
              │    acme-web         │
     Timeout  │    acme-docs        │
              ╰─────────────────────╯
      Notify   #deploys               ▾

▐Save  ⌃ s▌   Discard
```

No matches: the menu stays, with the `empty` text in place of its options, so the form does not jump as the person types.

```wireframe 80x13 id=search-none-80
Settings  acme-api

      Review  ▌Model  gpt-9▏                                            0 of 24▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │ Nothing found                                                  │
              ╰────────────────────────────────────────────────────────────────╯
       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  gpt-9▏                                            0 of 24▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │ Nothing found                                                  │
              ╰────────────────────────────────────────────────────────────────╯
       Owner   platform

     Timeout   30 s

      Notify   #deploys                                                       ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..FvvvvvssuuuuuCssssssssssssssssssssssssssssssssssssssssssssvvvvvvvF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L.ddddddddddddd..................................................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............suuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssss

..............suuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss

..............suuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssvs

APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
C  fg=focus bg=surface -- the caret, a stand-in for the terminal's own cursor
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
```

```wireframe 40x13 id=search-none-40
Settings  acme-api

      Review  ▌Model  gpt-9▏    0 of 24▐
              ╭────────────────────────╮
      Region  │ Nothing found          │
              ╰────────────────────────╯
       Owner   platform

     Timeout   30 s

      Notify   #deploys               ▾

▐Save  ⌃ s▌   Discard
```

### states

A long value, cut with `…` before the caret when the row ends; a disabled `quiet` select with its reason under it; an icon; and a placeholder.

```wireframe 80x17 id=states-80
Settings  acme-api

      Branch   Branch  feature/very-long-branch-name-for-the-release-train ▾

      Effort   Effort  high ▾
              Locked by the
              plan

        Base   ⎇ main ▾

        Host   Pick a host ▾

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Branch   Branch  feature/very-long-branch-name-for-the-release-train ▾

      Effort   Effort  high ▾
              Locked by the
              plan

        Base   ⎇ main ▾

        Host   Pick a host ▾

      Notify   #deploys                                                       ▾

   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uvvvvvvuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............xxxxxxx..xxxx.xx
..............jjjjjj.jj.jjj
..............jjjj

...............kk.....d

...............ddddddddddd.d

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuvu

APPPPQQQQQA
── legend ──
.  default
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
v  fg=secondary bg=surface -- a key or a marker on a raised control or a field
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
x  fg=disabled -- a disabled row or control
j  fg=disabled italic -- the reason a control is disabled
```

```wireframe 40x17 id=states-40
Settings  acme-api

      Branch   Branch  feature/very-… ▾

      Effort   Effort  high ▾
              Locked by the
              plan

        Base   ⎇ main ▾

        Host   Pick a host ▾

      Notify   #deploys               ▾

   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

With no options the menu still opens, and says so.

```wireframe 80x11 id=empty-80
Settings  acme-api

        Host  ▌Pick a host ▾▐
              ╭─────────────╮
      Region  │ No options  │                                                 ▾
              ╰─────────────╯
       Owner   platform

     Timeout   30 s

▐Save  ⌃ s▌   Discard
```

```wireframe 40x11 id=empty-40
Settings  acme-api

        Host  ▌Pick a host ▾▐
              ╭─────────────╮
      Region  │ No options  │         ▾
              ╰─────────────╯
       Owner   platform

     Timeout   30 s

▐Save  ⌃ s▌   Discard
```

### preview

```wireframe 80x15 id=preview-80
Settings  acme-api

      Region   eu-west-1                                                      ▾

      Review   Model  Sonnet 4.5 ▾

       Model  ▌Sonnet 4.5                                                     ▾▐
              ╭────────────────────────────────────────────────────────────────╮
     Timeout  │  ✔ Sonnet 4.5                                          default │
              │▌   Opus 4.1                                               deep │
      Notify  │    Haiku 4.5                                              fast │
              ╰────────────────────────────────────────────────────────────────╯
   Log level   info                                                           ▾

▐Save  ⌃ s▌   Discard
```

```wireframe 40x15 id=preview-40
Settings  acme-api

      Region   eu-west-1              ▾

      Review   Model  Sonnet 4.5 ▾

       Model  ▌Sonnet 4.5             ▾▐
              ╭────────────────────────╮
     Timeout  │  ✔ Sonnet 4.5  default │
              │▌   Opus 4.1       deep │
      Notify  │    Haiku 4.5      fast │
              ╰────────────────────────╯
   Log level   info                   ▾

▐Save  ⌃ s▌   Discard
```

### More than ten options

Twenty-four regions. The menu opens with the value in sight and scrolls; the thumb replaces part of its right edge.

```wireframe 80x16 id=long-80
Settings  acme-api

      Region  ▌eu-west-1                                                      ▾▐
              ╭────────────────────────────────────────────────────────────────╮
        Zone  │    ca-central-1                                                │
              │    eu-central-1                                                │
       Owner  │    eu-north-1                                                  │
              │    eu-south-1                                                  │
     Timeout  │▌ ✔ eu-west-1                                                   █
              │    eu-west-2                                                   █
      Notify  │    eu-west-3                                                   █
              │    il-central-1                                                █
   Log level  │    me-central-1                                                │
              │    me-south-1                                                  │
              ╰────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Region  ▌eu-west-1                                                      ▾▐
              ╭────────────────────────────────────────────────────────────────╮
        Zone  │    ca-central-1                                                │
              │    eu-central-1                                                │
       Owner  │    eu-north-1                                                  │
              │    eu-south-1                                                  │
     Timeout  │▌ ✔ eu-west-1                                                   █
              │    eu-west-2                                                   █
      Notify  │    eu-west-3                                                   █
              │    il-central-1                                                █
   Log level  │    me-central-1                                                │
              │    me-south-1                                                  │
              ╰────────────────────────────────────────────────────────────────╯
▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

......HHHHHH..FpppppppppssssssssssssssssssssssssssssssssssssssssssssssssssssssrF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L................................................................L
..............L................................................................L
..............L................................................................L
..............L................................................................L
..............LBSBBSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSk
..............L................................................................k
..............L................................................................k
..............L................................................................k
..............L................................................................L
..............L................................................................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
k  fg=accent -- icons, checks and scroll thumbs
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
F  fg=focus bg=surface bold -- the focused edge
p  fg=primary bg=surface -- the value
s  bg=surface -- the well
r  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

```wireframe 40x16 id=long-40
Settings  acme-api

      Region  ▌eu-west-1              ▾▐
              ╭────────────────────────╮
        Zone  │    ca-central-1        │
              │    eu-central-1        │
       Owner  │    eu-north-1          │
              │    eu-south-1          │
     Timeout  │▌ ✔ eu-west-1           █
              │    eu-west-2           █
      Notify  │    eu-west-3           █
              │    il-central-1        █
   Log level  │    me-central-1        │
              │    me-south-1          │
              ╰────────────────────────╯
▐Save  ⌃ s▌   Discard
```

### No room below

The field stands low in the window, so the menu's last row is the row above it.

```wireframe 80x13 id=above-80
Settings  acme-api

        Name   acme-api
              ╭────────────────────────────────────────────────────────────────╮
      Region  │    #alerts                                                     │
              │▌ ✔ #deploys                                                    │
       Owner  │    #incidents                                                  │
              │    #random                                                     │
     Timeout  │    nobody                                                      │
              ╰────────────────────────────────────────────────────────────────╯
      Notify  ▌#deploys                                                       ▾▐

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

        Name   acme-api
              ╭────────────────────────────────────────────────────────────────╮
      Region  │    #alerts                                                     │
              │▌ ✔ #deploys                                                    │
       Owner  │    #incidents                                                  │
              │    #random                                                     │
     Timeout  │    nobody                                                      │
              ╰────────────────────────────────────────────────────────────────╯
      Notify  ▌#deploys                                                       ▾▐

▐Save  ⌃ s▌   Discard
── style ──
bbbbbbbb..dddddddd

..............uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..............L................................................................L
..............LBSBBSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSL
..............L................................................................L
..............L................................................................L
..............L................................................................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
......HHHHHH..FuuuuuuuusssssssssssssssssssssssssssssssssssssssssssssssssssssssrF

APPPPQQQQQA
── legend ──
.  default
L  fg=border -- rings and rules
H  fg=focus bold -- the control that has focus: its edges, and the label of its field
d  fg=secondary -- keys, details, headers and captions
b  fg=primary bold -- a title
B  fg=accent bg=selection.fill -- the selection bar, and an icon or mark on the current row
S  bg=selection.fill -- the current row: the fill runs to the ring
u  fg=primary bg=surface -- a field at rest, or the label of a raised control
A  fg=accent -- the caps of a primary button
P  fg=contrast bg=accent bold -- the label of a primary button, `solid(accent)`
Q  fg=contrast bg=accent -- the key of a primary button
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
r  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

```wireframe 40x13 id=above-40
Settings  acme-api

        Name   acme-api
              ╭────────────────────────╮
      Region  │    #alerts             │
              │▌ ✔ #deploys            │
       Owner  │    #incidents          │
              │    #random             │
     Timeout  │    nobody              │
              ╰────────────────────────╯
      Notify  ▌#deploys               ▾▐

▐Save  ⌃ s▌   Discard
```

## ASCII

```wireframe 80x15 id=ascii-closed-80
Settings  acme-api

      Review   Model  Heron 4.5                                               v

        Zone   Select a zone… v

    Fallback  [haiku                                                          v]

     Timeout   30 s

      Notify   #deploys                                                       v

   Log level   info                                                           v

[Save  ctrl-s]   Discard
```

```wireframe 40x15 id=ascii-open-40
Settings  acme-api

      Review  >Model  Heron 4.5       v<
              +------------------------+
      Region  |  Anthropic             |
              |  x Heron 4.5  $3 / $15 |
       Owner  |>   Opus 4.1  $15 / $75 |
              |    Haiku 4.5   $1 / $5 |
     Timeout  |    Sonnet 3    retired |
              +------------------------+
      Notify  |    auto                |
              +------------------------+
   Log level   info                   v

[Save  ctrl-s]   Discard
```

```wireframe 40x13 id=ascii-search-40
Settings  acme-api

      Review  >Model  [/] son|         <
              +------------------------+
      Region  |  Anthropic             |
              |> x Heron 4.5      200k |
       Owner  |    Sonnet 4       200k |
              |  Perplexity            |
     Timeout  |    Sonar Pro      200k |
              +------------------------+
      Notify   #deploys               v

[Save  ctrl-s]   Discard
```

## Without colour

A field at rest has no fill, so its edges are `│`, as [Input](input.md#degradation) draws them. Focus is the half blocks `▌` and `▐`, the current option is reverse video after its `▌`, a match is bold, and a disabled option is dim.

```wireframe 80x15 id=mono-80
Settings  acme-api

      Review  ▌Model  Heron 4.5                                               ▾▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │  ✔ Heron 4.5                                          $3 / $15 │
       Owner  │▌   Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
   Log level  │info                                                           ▾│

▐Save  ⌃ s▌   Discard
```

```text
── chars ──
Settings  acme-api

      Review  ▌Model  Heron 4.5                                               ▾▐
              ╭────────────────────────────────────────────────────────────────╮
      Region  │  Anthropic                                                     │
              │  ✔ Heron 4.5                                          $3 / $15 │
       Owner  │▌   Opus 4.1                                          $15 / $75 │
              │    Haiku 4.5                                           $1 / $5 │
     Timeout  │    Sonnet 3                                            retired │
              ├────────────────────────────────────────────────────────────────┤
      Notify  │    auto                                                        │
              ╰────────────────────────────────────────────────────────────────╯
   Log level  │info                                                           ▾│

▐Save  ⌃ s▌   Discard
── style ──
KKKKKKKK..qqqqqqqq

......KKKKKK..Kqqqqq..........................................................qK
..............qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............q..qqqqqqqqq.....................................................q
..............q..KK...................................................qqqqqqqq.q
..............qKZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZTTTTTTTTTZq
..............q........................................................qqqqqqq.q
..............q....qqqqqqqq............................................qqqqqqq.q
..............qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............q................................................................q
..............qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............q...............................................................qq

.BBBBBBBBB
── legend ──
.  default
K  bold -- the title, a match, or a focused field: its edges and its label
q  dim -- rings, rules, secondary text, and a disabled row
T  dim reverse -- details on the current row
B  bold reverse -- the label and key of the primary button
Z  reverse -- the current row after its bar, or a raised button
```

## Key table

A select takes focus, as every field does: Tab reaches it.

| Key                                       | Precondition          | Effect                                                                                                                                                                  | Consumed |
| ----------------------------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| Enter, Space, ↓                           | closed                | opens the menu, the cursor on the value or the first enabled option: `toggle`                                                                                           | yes      |
| a letter or a digit                       | closed, `search`      | opens the menu with it as the query                                                                                                                                     | yes      |
| Tab, Shift-Tab                            | closed                | next or previous field                                                                                                                                                  | yes      |
| Escape and any other key                  | closed                | goes on to the page                                                                                                                                                     | no       |
| ↓, ↑                                      | open                  | next or previous enabled option, round from the last to the first                                                                                                       | yes      |
| PgUp, PgDn                                | open                  | a page, landing on an enabled option                                                                                                                                    | yes      |
| Home, End                                 | open, no `search`     | first or last enabled option                                                                                                                                            | yes      |
| Enter                                     | open, on an option    | chooses it: `change` if the value differs, then `toggle`                                                                                                                | yes      |
| Space                                     | open, no `search`     | chooses, as Enter does                                                                                                                                                  | yes      |
| ↓, ↑, PgUp, PgDn, Home, End, Enter, Space | open, no option shows | nothing; with `search` Home, End and Space still edit the query                                                                                                         | yes      |
| a letter or a digit                       | open, no `search`     | next enabled option whose label starts with it                                                                                                                          | yes      |
| text, Backspace, ←, →, Home, End          | open, `search`        | edits the query, as in [Input](input.md); the cursor goes to the first match                                                                                            | yes      |
| Ctrl-Shift-z, Ctrl-_, Ctrl-y              | open, `search`        | [takes back](input.md#undo) an edit of the query, the letter that opened the menu too, or makes it again; the cursor goes to the first match; nothing with no such edit | yes      |
| Escape                                    | open                  | closes without choosing and drops the query: `toggle`                                                                                                                   | yes      |
| Tab and any other key                     | open                  | nothing                                                                                                                                                                 | yes      |

## Mouse table

Regions are the callouts of `menu-80`.

| Event      | Region                                         | Precondition                | Effect                                                                                                               | Consumed |
| ---------- | ---------------------------------------------- | --------------------------- | -------------------------------------------------------------------------------------------------------------------- | -------- |
| click      | Trigger, or the label of its [Field](field.md) | closed, enabled             | takes focus and opens the menu                                                                                       | yes      |
| click      | Trigger                                        | open, no query in the field | closes it without choosing                                                                                           | yes      |
| click      | Trigger                                        | open, query in the field    | puts the caret there, or on the first character that shows for a press on the label or the icon; the menu stays open | yes      |
| click      | Trigger                                        | disabled                    | nothing; focus stays where it is                                                                                     | no       |
| move       | Option                                         | enabled                     | moves the cursor to it                                                                                               | yes      |
| click      | Option                                         | enabled                     | chooses it on the press, as Enter does                                                                               | yes      |
| click      | Disabled option                                | always                      | nothing; the menu stays open                                                                                         | yes      |
| click      | Group                                          | always                      | nothing; the menu stays open                                                                                         | yes      |
| wheel-up   | Menu                                           | it scrolls                  | scrolls the options, not the cursor                                                                                  | yes      |
| wheel-down | Menu                                           | it scrolls                  | scrolls the options, not the cursor                                                                                  | yes      |
| wheel-down | Trigger                                        | closed                      | scrolls the page; a wheel never changes a value                                                                      | no       |
| click      | Outside                                        | open                        | closes without choosing; the press goes no further                                                                   | yes      |

The cursor follows the pointer, as in [MenuBar](menubar.md#mouse-table), so one option is lit and it is the one Enter chooses; a disabled option is never lit. The trigger and the query have no hover look. (owner to weigh) The alternative leaves the cursor where the keys put it and gives the option under the pointer the `hover` fill, without colour an underline on its label, so two options can be lit.

### Touch

A tap on the field opens the menu and a tap on an option chooses it. A swipe scrolls the options, which the terminal sends as wheel events, and chooses nothing. The phone's keyboard makes the window shorter; the menu is placed again, above the field if that side now has more room. With `search` the field has the terminal's cursor, so the keyboard stays up.

## What it reports

- `change` with the new `value`, when a person chooses another option. Choosing the value again sends none.
- `toggle` with `open`, when a person opens or closes the menu; after `change` when both are sent. The menu that segments become in a narrow row sends none.
- `edit` with the query's text and its caret, a character offset into that text, for each change a person makes to the query, and with the empty query when the menu drops it.

Closing the menu drops the query. When a person closes it, the empty `edit` goes before `toggle`. A menu that closes without them, as it loses focus, is disabled, changes its style or the program closes it, has nothing to send then: the empty `edit` goes as a person next opens it. A program that opens it again itself is sent nothing until then. A program that holds `query` and has set another text since the menu closed keeps it, and no empty `edit` goes.

The field shows the program's `value` and nothing else: a choice shows when the program answers `change` with it, and a program that ignores `change` keeps the old value on the screen. Moving the cursor is not reported.

## Filtering

The kind matches the query with each option's label, letter case ignored, and shows the options that hold it, in their own order. When the program sets `total` it does the matching itself: the kind shows the options it is given, marks the query in them, and counts them as `3 of 24`.

## State model

| State          | Owner                                   | Type             | Reset or clamp rule                                                                                                                                                                                                                  |
| -------------- | --------------------------------------- | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `value`        | program                                 | option value     | moves only when the program answers `change`; a value with no option shows as itself                                                                                                                                                 |
| `open`         | program, or the person until it changes | `Bool`           | [a person's close holds](overlay.md#the-layer-rule) until `open` changes; losing focus or being disabled closes it                                                                                                                   |
| cursor         | kind                                    | option value     | on opening: `active`, else the value, else the first enabled option; after a query: the first match; when its option can no longer be chosen it keeps its place among those that can; an `active` that has not arrived is waited for |
| `query`, caret | program when it sets them, else kind    | `String`, offset | empty on opening; [closing drops it](#what-it-reports), and the edits to take back with it                                                                                                                                           |
| offset         | kind                                    | lines            | keeps the cursor in sight after a key, and when its line changes while in sight; clamped when options or window change                                                                                                               |

The view [`Picker`](../widgets/picker.md#state-model) over a `.constant` binding shows its value and never changes: it takes no focus, key or click, its menu stays shut, and `open` is not sent. It is described as an enabled one.

## Sizing

| Proposal              | Result                                                                          | Rule                                                                                                                                      |
| --------------------- | ------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `field`               | the width of its Field, else 24 columns; 1 row, plus its disabled reason's rows | the menu never moves the page                                                                                                             |
| `field` `sm`, `quiet` | label, value, `▾` and a cell at each end                                        | at most the row; then the value is cut with `…`                                                                                           |
| the menu              | its widest option, at least the trigger                                         | at most the window's width: the label is cut, and a detail that would leave it no room for the `…` is dropped                             |
| the menu's height     | its lines, at most ten                                                          | fewer when neither side has room; where no option would show under the query, its rule goes and then the query                            |
| the query line        | the cells between its edges                                                     | while the query would have fewer than 8, the count goes, then the label, then the icon; the count returns where what stays leaves it room |
| 34 columns            | the same                                                                        | the menu moves left until it fits                                                                                                         |
| under 12 columns      | the value, cut, and `▾`                                                         | the label goes first                                                                                                                      |

## Colour

| Part                                                 | Role                                                    |
| ---------------------------------------------------- | ------------------------------------------------------- |
| field at rest                                        | `primary` on `surface`; `▾` and label `secondary`       |
| focus                                                | edges `▌` `▐` in `focus` bold, the `surface` fill stays |
| invalid                                              | edges `│` in `error`, the `surface` fill stays          |
| invalid with focus                                   | edges `▌` `▐` in `error` bold, the fill stays           |
| disabled                                             | `disabled`; the `surface` fill stays                    |
| the reason it is disabled                            | `disabled` italic                                       |
| placeholder, hint, search icon, count, detail, group | `secondary`                                             |
| ring, rules                                          | `border`                                                |
| current option                                       | `▌` in `accent`, `selection.fill` to the ring           |
| check, icon, thumb                                   | `accent`                                                |
| match                                                | `accent` bold                                           |
| disabled option                                      | `disabled`                                              |

An invalid `quiet` trigger has no fill at rest either, so only its edges change.

## Degradation

- ASCII and no colour: drawn above. Focus is `>` `<` in ASCII and `▌` `▐` without a fill, and a disabled trigger has `[ ]` for edges. Where `surface` has no colour, a disabled field has `│ │`.
- Provider logos have no glyph, so an option with one draws no icon and the column is there only when another option needs it.
- There is no read-only select: a value a person cannot change is a [Field](field.md) with a read-only input.
