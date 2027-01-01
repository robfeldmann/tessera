---
kind: view
status: implemented
wire: slider
swift: Slider
page: Input
group: choices
milestone: 3
cells: drawn
described: true
props:
- disabled
- format
- label
- max
- min
- step
- ticks
- unit
- value
- variant
---

# Slider

A value, or a range of two, set by moving a thumb along a track.

TSP reference: `elements/input.md#slider`.

A slider suits a number the user judges by eye or feel, such as a volume, a zoom level or a range of response times. Where they already know the figure and would rather type it, use an [`Input`](input.md).

How a program writes it is in the documentation of [`Slider`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/Slider.md).

## Anatomy

A slider draws the program's `value` and asks for another with `change`. The value it draws is the program's, except while a thumb is held.

The look is a style, set by `.sliderStyle(_:)` on one slider or on every slider in a view. The default, `.automatic`, is one row and sends no `variant`; `.accent` sends `accent`.

- **`automatic`:** one row. The label in a column at least 12 wide, two blanks, the track, two blanks, and the value right-aligned in a column as wide as its longest value and at least seven. Sliders in a column therefore line up their tracks.
- **`accent`:** three rows, meant for a view's single most important setting. On top, the label and the value; below them the track, stopping a cell short of each edge; at the bottom the least and greatest values, under the track's two ends, or in the outer columns where the two numbers would touch there.
- **Track.** `━` up to the thumb, `─` past it. The fill differs from the rest by weight, so it reads without colour. A cell is the smallest move the pointer can make: the thumb stands on the cell nearest its value, and the value beside it is exact. The track has no arrow buttons: a press or a drag on it sets the value, and the keys step it.
- **Thumb.** `●`. On a focused range the thumb the keys move is `●` and the other `○`. A held thumb is `◉`.
- **Range.** Two thumbs, the fill between them, and both values joined by `–`. A thumb stops at the other and never crosses it. When both values fall on one cell, one thumb draws there: the active one while focused.
- **Focus.** A focused slider's track stands between the two bars of a focused [field](input.md): `▌` and `▐` in `focus`, bold, and `>` and `<` in ASCII. The cell on each side of a track is the slider's at all times and blank at rest, so the thumb stays where it is when focus comes or goes. A label's blanks give the leading cell; without a label the track gives up a column for it. Between the bars the track is brighter than one at rest: the fill in `focus`, bold, and the empty track and its ticks in `secondary` instead of `border`. An `accent` slider's fill stays `accent` and turns bold. Where `secondary` looks as `border` does, at 16 colours, the empty track is plain ink. The label is bold and underlined, and the active thumb is in `focus`, bold, so a held or a hovered thumb looks as it does on any focused slider. A stacked slider cut to its first row shows no sign of focus, since drawing cannot tell which rows are cut off.
- **Ticks** stand on the track, `╋` on the fill and `┼` past it, so they cost no row. `ticks` chooses where: every step, the bounds of that many equal parts, or the listed values. When any two would stand closer than two cells, none draw. Left unset, an `accent` slider marks its steps when there are 40 or fewer, and an `automatic` one has no ticks.
- **Value.** `format` and `unit` say how it reads: `72%`, `13 px`, `90%` for a fraction, `1.2 s` for milliseconds. A number shows the decimals of `step`, trailing zeros dropped, and two significant digits of a `step` with no short writing, as 1/3. `min` adds its own where it has up to two more, so `min` 0.5 with `step` 1 reads `0.5` and `1.5`, and `-π` reads `-3.14`. The lowest and highest value of an `accent` slider keep their own decimals within the same limit. (owner to weigh) The rounding can show a number just past a limit, such as `100` for a maximum of 99.999.
- **Too narrow for one row.** When the label and the value leave the track fewer than 16 cells, the track takes the row under them, a cell in from each edge. The label and the value share a row only with a blank between them. Below 10 columns there is no track and so no bars: the label alone shows focus, and a focused slider without one draws its value bold and underlined.
- **Disabled.** Every cell is in `disabled`. A reason draws in italic on a row under the label, above a track that has its own row, and wraps where it must. Without a label it stands under the track, and under the end values of an `accent` slider. A slider has no hint.
- **Too short for every row.** A place with fewer rows than the slider needs cuts it off from the bottom. Under a label the reason stands above a track that has its own row, so it pushes that track out: with a reason of one row, such a slider shows no track in two rows, and an `accent` slider, which then needs four, shows no end values in three and no track in two. Without a label, and on a slider drawn in one row, the reason is cut first. A focused slider without a label whose track is cut off shows no focus of its own. (owner to weigh)
- **Hover.** While the pointer is over the track, the thumb a press there would move draws in `accent`: the only thumb of one value, and on a range the one the Mouse table names, or the active one where a press would leave the two to a drag. A disabled slider and one with no `onChange` do not answer, and a held thumb keeps its held look. An `accent` slider's thumb rests in `accent`, so there the pointer shows on a focused thumb alone. Without colour nothing changes. A key or a paste takes the hover away until the pointer is next reported ([Hover](../../spec/phase-4/slice-05-mouse-and-hit-testing.md#hover)).
- **Invalid.** A slider holds no value outside `min` and `max` and none between steps, so it has no invalid look. A message about it belongs to the [field](field.md) that holds it.

## State model

| State        | Owner   | Type               | Reset or clamp rule                                                                                                                                                                                         |
| ------------ | ------- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| value        | program | a number or a pair | drawn held within `min` and `max`, snapped to a step, a pair sorted low to high; never written                                                                                                              |
| held value   | view    | a number or a pair | from a press to its release, within `min`, `max` and `step` as they are now; dropped on release, when disabled, when the slider loses focus, and when the program sets a `value` the slider did not ask for |
| active thumb | view    | low or high        | low at first; the thumb last pressed; Space swaps it                                                                                                                                                        |
| focused      | library | `Bool`             | a disabled slider takes no focus                                                                                                                                                                            |

## States

### default

Units, formats, every setting of `ticks`, two disabled sliders and a range, one row apart.

```wireframe 80x18 id=default-80
Opacity       ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────      72%

Font size     ━━━━━━━━━━━━━━━●─────────────────────────────────────────    13 px

Row spacing   ╋━━━━━━━━━━━━━╋━━━━━━━━━━●──┼─────────────┼─────────────┼     1.45

Steps         ╋━━━━━━━━━━━━━╋━━━━━━━━━━━━━●─────────────┼─────────────┼      0.5

Ticks         ╋━━━━━╋━━━━╋━━━━━●────┼─────┼─────┼────┼─────┼────┼─────┼        3

Volume        ━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────       40
Muted by your admin

Locked        ━━━━━━━━━━━●─────────────────────────────────────────────       20

Sepia         ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●──────      90%

Latency       ─────●━━━━━━━━━━━━━━━━━━━━━━━●───────────────────   200 ms – 1.2 s
```

```text
Callouts (80x18, 0-based):
1. r0 c0-c6  Label -- `primary`, in a column at least 12 wide
2. r0 c14-c70  Track -- the fill `━` in `secondary`, the thumb `●` in `primary`, the rest `─` in `border`; all of it is the hit target, with the cell on each side
3. r0 c73-c79  Value -- `secondary`, right-aligned in a column at least seven wide, so tracks line up
4. r4 c14-c70  Ticks -- four parts: `╋` on the fill, `┼` past it; the thumb covers one it stands on
5. r8 c14-c70  Ticks -- one at every step, 0 to 10
6. r10-r13 c0-c79  Disabled -- all in `disabled`
7. r11 c0-c18  Reason -- `disabled` in italic, under the label
8. r17 c14-c62  Range -- two thumbs, the fill between them; its value column is wider, so its track is shorter
```

```text
── chars ──
Opacity       ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────      72%

Font size     ━━━━━━━━━━━━━━━●─────────────────────────────────────────    13 px

Row spacing   ╋━━━━━━━━━━━━━╋━━━━━━━━━━●──┼─────────────┼─────────────┼     1.45

Steps         ╋━━━━━━━━━━━━━╋━━━━━━━━━━━━━●─────────────┼─────────────┼      0.5

Ticks         ╋━━━━━╋━━━━╋━━━━━●────┼─────┼─────┼────┼─────┼────┼─────┼        3

Volume        ━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────       40
Muted by your admin

Locked        ━━━━━━━━━━━●─────────────────────────────────────────────       20

Sepia         ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●──────      90%

Latency       ─────●━━━━━━━━━━━━━━━━━━━━━━━●───────────────────   200 ms – 1.2 s
── style ──
ppppppp.......ddddddddddddddddddddddddddddddddddddddddpLLLLLLLLLLLLLLLL......ddd

ppppppppp.....dddddddddddddddpLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL....dd.dd

ppppppppppp...dddddddddddddddddddddddddpLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.....dddd

ppppp.........ddddddddddddddddddddddddddddpLLLLLLLLLLLLLLLLLLLLLLLLLLLL......ddd

ppppp.........dddddddddddddddddpLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL........d

xxxxxx........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.......xx
iiiii.ii.iiii.iiiii

xxxxxx........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.......xx

ppppp.........ddddddddddddddddddddddddddddddddddddddddddddddddddpLLLLLL......ddd

ppppppp.......LLLLLpdddddddddddddddddddddddpLLLLLLLLLLLLLLLLLLL...ddd.dd.d.ddd.d
── legend ──
.  default
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

```wireframe 40x19 id=default-40
Opacity       ━━━━━━━━━━━━●────      72%

Font size     ━━━━●────────────    13 px

Row spacing   ╋━━━╋━━●┼───┼───┼     1.45

Steps         ╋━━━╋━━━●───┼───┼      0.5

Ticks         ━━━━━●───────────        3

Volume        ━━━━━━●──────────       40
Muted by your admin

Locked        ━━━●─────────────       20

Sepia         ━━━━━━━━━━━━━━●──      90%

Latency                   200 ms – 1.2 s
 ────●━━━━━━━━━━━━━━━━━●───────────────
```

```text
Callouts (40x19, 0-based):
1. r0 c0-c6  Label -- `primary`, in a column at least 12 wide
2. r0 c14-c30  Track -- the fill `━` in `secondary`, the thumb `●` in `primary`, the rest `─` in `border`; all of it is the hit target, with the cell on each side
3. r0 c33-c39  Value -- `secondary`, right-aligned in a column at least seven wide, so tracks line up
4. r4 c14-c30  Ticks -- four parts: `╋` on the fill, `┼` past it; the thumb covers one it stands on
5. r8 c14-c30  Ticks -- at every step they would stand closer than two cells, so none draw
6. r10-r13 c0-c39  Disabled -- all in `disabled`
7. r11 c0-c18  Reason -- `disabled` in italic, under the label
8. r17-r18 c0-c39  Range -- its value leaves the track fewer than 16 cells, so the track takes the row under them, a cell in from each edge
```

```text
── chars ──
Opacity       ━━━━━━━━━━━━●────      72%

Font size     ━━━━●────────────    13 px

Row spacing   ╋━━━╋━━●┼───┼───┼     1.45

Steps         ╋━━━╋━━━●───┼───┼      0.5

Ticks         ━━━━━●───────────        3

Volume        ━━━━━━●──────────       40
Muted by your admin

Locked        ━━━●─────────────       20

Sepia         ━━━━━━━━━━━━━━●──      90%

Latency                   200 ms – 1.2 s
 ────●━━━━━━━━━━━━━━━━━●───────────────
── style ──
ppppppp.......ddddddddddddpLLLL......ddd

ppppppppp.....ddddpLLLLLLLLLLLL....dd.dd

ppppppppppp...dddddddpLLLLLLLLL.....dddd

ppppp.........ddddddddpLLLLLLLL......ddd

ppppp.........dddddpLLLLLLLLLLL........d

xxxxxx........xxxxxxxxxxxxxxxxx.......xx
iiiii.ii.iiii.iiiii

xxxxxx........xxxxxxxxxxxxxxxxx.......xx

ppppp.........ddddddddddddddpLL......ddd

ppppppp...................ddd.dd.d.ddd.d
.LLLLpdddddddddddddddddpLLLLLLLLLLLLLLL
── legend ──
.  default
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

### accent

```wireframe 80x16 id=accent-80
Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1

Budget                                                                       90%
 ╋━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━╋━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●───────┼
 0%                                                                        100%

Window                                                            200 ms – 1.2 s
 ┼───────●━━━━━━━━━━╋━━━━━━━━━━━━━━━━━━╋━━━━━━━●───────────┼──────────────────┼
 0                                                                          2 s

Fixed                                                                        0.3
Set by the model
 ━━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────────────────────────
 0                                                                            1
```

```text
Callouts (80x16, 0-based):
1. r0 c0-c10  Label -- `primary`
2. r0 c77-c79  Value -- `secondary`
3. r1 c1-c78  Track -- a cell in from each edge; fill and thumb in `accent`, a tick at every step
4. r2 c1-c78  Ends -- the lowest and highest value, `secondary`, under the track's ends
5. r9 c9-c47  Range -- the fill runs from thumb to thumb
6. r12-r15 c0-c79  Disabled -- all in `disabled`
7. r13 c0-c15  Reason -- `disabled` in italic, under the label
```

```text
── chars ──
Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1

Budget                                                                       90%
 ╋━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━╋━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●───────┼
 0%                                                                        100%

Window                                                            200 ms – 1.2 s
 ┼───────●━━━━━━━━━━╋━━━━━━━━━━━━━━━━━━╋━━━━━━━●───────────┼──────────────────┼
 0                                                                          2 s

Fixed                                                                        0.3
Set by the model
 ━━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────────────────────────
 0                                                                            1
── style ──
ppppppppppp..................................................................ddd
.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.d............................................................................d

pppppp.......................................................................ddd
.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLLLLLL
.dd........................................................................dddd

pppppp............................................................ddd.dd.d.ddd.d
.LLLLLLLLaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.d..........................................................................d.d

xxxxx........................................................................xxx
iii.ii.iii.iiiii
.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
.x............................................................................x
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

```wireframe 40x16 id=accent-40
Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1

Budget                               90%
 ╋━━━━━━━━━━━━━━━━━╋━━━━━━━━━━━━━━●───┼
 0%                                100%

Window                    200 ms – 1.2 s
 ┼───●━━━━╋━━━━━━━━╋━━━●─────┼────────┼
 0                                  2 s

Fixed                                0.3
Set by the model
 ━━━━━━━━━━━●──────────────────────────
 0                                    1
```

```text
Callouts (40x16, 0-based):
1. r0 c0-c10  Label -- `primary`
2. r0 c37-c39  Value -- `secondary`
3. r1 c1-c38  Track -- a cell in from each edge; fill and thumb in `accent`, a tick at every step
4. r2 c1-c38  Ends -- the lowest and highest value, `secondary`, under the track's ends
5. r9 c5-c23  Range -- the fill runs from thumb to thumb
6. r12-r15 c0-c39  Disabled -- all in `disabled`
7. r13 c0-c15  Reason -- `disabled` in italic, under the label
```

```text
── chars ──
Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1

Budget                               90%
 ╋━━━━━━━━━━━━━━━━━╋━━━━━━━━━━━━━━●───┼
 0%                                100%

Window                    200 ms – 1.2 s
 ┼───●━━━━╋━━━━━━━━╋━━━●─────┼────────┼
 0                                  2 s

Fixed                                0.3
Set by the model
 ━━━━━━━━━━━●──────────────────────────
 0                                    1
── style ──
ppppppppppp..........................ddd
.aaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLL
.d....................................d

pppppp...............................ddd
.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLL
.dd................................dddd

pppppp....................ddd.dd.d.ddd.d
.LLLLaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLL
.d..................................d.d

xxxxx................................xxx
iii.ii.iii.iiiii
.xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
.x....................................x
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

### drag

Before the drag.

```wireframe 80x3 id=drag-80
Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1
```

```text
Callouts (80x3, 0-based):
1. r1 c47  Thumb -- at rest
2. r0 c77-c79  Value -- the program's value
```

```text
── chars ──
Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1
── style ──
ppppppppppp..................................................................ddd
.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.d............................................................................d
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
```

```wireframe 40x3 id=drag-40
Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1
```

```text
Callouts (40x3, 0-based):
1. r1 c23  Thumb -- at rest
2. r0 c37-c39  Value -- the program's value
```

```text
── chars ──
Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1
── style ──
ppppppppppp..........................ddd
.aaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLL
.d....................................d
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
```

### drag-step-1

The thumb is held one step on.

```wireframe 80x3 id=drag-step-1-80
Temperature                                                                  0.7
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━◉───────┼──────┼───────┼▐
 0                                                                            1
```

```text
Callouts (80x3, 0-based):
1. r1 c55  Thumb -- held: `◉` in `focus`, bold; it stands on the step nearest the pointer
2. r0 c77-c79  Value -- follows the thumb; the program has heard nothing yet
```

```text
── chars ──
Temperature                                                                  0.7
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━◉───────┼──────┼───────┼▐
 0                                                                            1
── style ──
FFFFFFFFFFF..................................................................ddd
fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAfdddddddddddddddddddddddf
.d............................................................................d
── legend ──
.  default
A  fg=accent bold -- the fill of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
```

```wireframe 40x3 id=drag-step-1-40
Temperature                          0.7
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━╋━━━◉───┼──┼───┼▐
 0                                    1
```

```text
Callouts (40x3, 0-based):
1. r1 c27  Thumb -- held: `◉` in `focus`, bold; it stands on the step nearest the pointer
2. r0 c37-c39  Value -- follows the thumb; the program has heard nothing yet
```

```text
── chars ──
Temperature                          0.7
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━╋━━━◉───┼──┼───┼▐
 0                                    1
── style ──
FFFFFFFFFFF..........................ddd
fAAAAAAAAAAAAAAAAAAAAAAAAAAfdddddddddddf
.d....................................d
── legend ──
.  default
A  fg=accent bold -- the fill of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
```

### drag-step-2

Let go another step on. The slider keeps the focus the press gave it.

```wireframe 80x3 id=drag-step-2-80
Temperature                                                                  0.8
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━━●──────┼───────┼▐
 0                                                                            1
```

```text
Callouts (80x3, 0-based):
1. r1 c63  Thumb -- let go: at rest again, focused
2. r0 c77-c79  Value -- the program answered `change` with the new value
```

```text
── chars ──
Temperature                                                                  0.8
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━━●──────┼───────┼▐
 0                                                                            1
── style ──
FFFFFFFFFFF..................................................................ddd
fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAfdddddddddddddddf
.d............................................................................d
── legend ──
.  default
A  fg=accent bold -- the fill of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
```

```wireframe 40x3 id=drag-step-2-40
Temperature                          0.8
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━╋━━━╋━━━●──┼───┼▐
 0                                    1
```

```text
Callouts (40x3, 0-based):
1. r1 c31  Thumb -- let go: at rest again, focused
2. r0 c37-c39  Value -- the program answered `change` with the new value
```

```text
── chars ──
Temperature                          0.8
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━╋━━━╋━━━●──┼───┼▐
 0                                    1
── style ──
FFFFFFFFFFF..........................ddd
fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAfdddddddf
.d....................................d
── legend ──
.  default
A  fg=accent bold -- the fill of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
```

### focused

One slider has focus at a time; three are drawn together to compare the looks.

```wireframe 80x7 id=focused-80
Opacity      ▌━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────▐     72%

Latency      ▌─────○━━━━━━━━━━━━━━━━━━━━━━━●───────────────────▐  200 ms – 1.2 s

Temperature                                                                  0.6
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼▐
 0                                                                            1
```

```text
Callouts (80x7, 0-based):
1. r0 c0-c6  Label -- `focus`, bold and underlined
2. r0 c54  Thumb -- `focus`, bold
3. r2 c43  Active thumb -- `●`: the arrows move this one
4. r2 c19  Other thumb -- `○`: Space makes it the active one
5. r0 c13 and c71, r5 c0 and c79  Bars -- `focus`, bold: a focused slider's track stands between them
```

```text
── chars ──
Opacity      ▌━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────▐     72%

Latency      ▌─────○━━━━━━━━━━━━━━━━━━━━━━━●───────────────────▐  200 ms – 1.2 s

Temperature                                                                  0.6
▌╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼▐
 0                                                                            1
── style ──
FFFFFFF......ffffffffffffffffffffffffffffffffffffffffffddddddddddddddddf.....ddd

FFFFFFF......fdddddpffffffffffffffffffffffffdddddddddddddddddddf..ddd.dd.d.ddd.d

FFFFFFFFFFF..................................................................ddd
fAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAfdddddddddddddddddddddddddddddddf
.d............................................................................d
── legend ──
.  default
A  fg=accent bold -- the fill and the thumb of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
p  fg=primary -- a label, a thumb
```

```wireframe 40x8 id=focused-40
Opacity      ▌━━━━━━━━━━━━●────▐     72%

Latency                   200 ms – 1.2 s
▌────○━━━━━━━━━━━━━━━━━●───────────────▐

Temperature                          0.6
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼▐
 0                                    1
```

```text
Callouts (40x8, 0-based):
1. r0 c0-c6  Label -- `focus`, bold and underlined
2. r0 c26  Thumb -- `focus`, bold
3. r3 c23  Active thumb -- `●`: the arrows move this one
4. r3 c4  Other thumb -- `○`: Space makes it the active one
5. r0 c13 and c31, r6 c0 and c39  Bars -- `focus`, bold: a focused slider's track stands between them
```

```text
── chars ──
Opacity      ▌━━━━━━━━━━━━●────▐     72%

Latency                   200 ms – 1.2 s
▌────○━━━━━━━━━━━━━━━━━●───────────────▐

Temperature                          0.6
▌╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼▐
 0                                    1
── style ──
FFFFFFF......ffffffffffffffddddf.....ddd

FFFFFFF...................ddd.dd.d.ddd.d
fddddpffffffffffffffffffdddddddddddddddf

FFFFFFFFFFF..........................ddd
fAAAAAAAAAAAAAAAAAAAAAAfdddddddddddddddf
.d....................................d
── legend ──
.  default
A  fg=accent bold -- the fill and the thumb of a focused `accent` slider
d  fg=secondary -- a value, an end value, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars, the fill and the thumb of a focused slider
p  fg=primary -- a label, a thumb
```

### preview

```wireframe 80x10 id=preview-80
Opacity       ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────      72%

Latency       ─────●━━━━━━━━━━━━━━━━━━━━━━━●───────────────────   200 ms – 1.2 s

Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1

Volume        ━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────       40
Muted by your admin
```

```text
Callouts (80x10, 0-based):
1. r0 c0-c79  Default -- one row
2. r2 c0-c79  Range -- two thumbs
3. r4-r6 c0-c79  Accent -- three rows
4. r8-r9 c0-c79  Disabled -- all in `disabled`
5. r9 c0-c18  Reason -- `disabled` in italic, under the label
```

```text
── chars ──
Opacity       ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━●────────────────      72%

Latency       ─────●━━━━━━━━━━━━━━━━━━━━━━━●───────────────────   200 ms – 1.2 s

Temperature                                                                  0.6
 ╋━━━━━━━╋━━━━━━╋━━━━━━━╋━━━━━━━╋━━━━━━╋━━━━━━━●───────┼───────┼──────┼───────┼
 0                                                                            1

Volume        ━━━━━━━━━━━━━━━━━━━━━━●──────────────────────────────────       40
Muted by your admin
── style ──
ppppppp.......ddddddddddddddddddddddddddddddddddddddddpLLLLLLLLLLLLLLLL......ddd

ppppppp.......LLLLLpdddddddddddddddddddddddpLLLLLLLLLLLLLLLLLLL...ddd.dd.d.ddd.d

ppppppppppp..................................................................ddd
.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.d............................................................................d

xxxxxx........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.......xx
iiiii.ii.iiii.iiiii
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

```wireframe 40x11 id=preview-40
Opacity       ━━━━━━━━━━━━●────      72%

Latency                   200 ms – 1.2 s
 ────●━━━━━━━━━━━━━━━━━●───────────────

Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1

Volume        ━━━━━━●──────────       40
Muted by your admin
```

```text
Callouts (40x11, 0-based):
1. r0 c0-c39  Default -- one row
2. r2-r3 c0-c39  Range -- two thumbs
3. r5-r7 c0-c39  Accent -- three rows
4. r9-r10 c0-c39  Disabled -- all in `disabled`
5. r10 c0-c18  Reason -- `disabled` in italic, under the label
```

```text
── chars ──
Opacity       ━━━━━━━━━━━━●────      72%

Latency                   200 ms – 1.2 s
 ────●━━━━━━━━━━━━━━━━━●───────────────

Temperature                          0.6
 ╋━━━╋━━╋━━━╋━━━╋━━╋━━━●───┼───┼──┼───┼
 0                                    1

Volume        ━━━━━━●──────────       40
Muted by your admin
── style ──
ppppppp.......ddddddddddddpLLLL......ddd

ppppppp...................ddd.dd.d.ddd.d
.LLLLpdddddddddddddddddpLLLLLLLLLLLLLLL

ppppppppppp..........................ddd
.aaaaaaaaaaaaaaaaaaaaaaaLLLLLLLLLLLLLLL
.d....................................d

xxxxxx........xxxxxxxxxxxxxxxxx.......xx
iiiii.ii.iiii.iiiii
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
i  fg=disabled italic -- the reason a slider is disabled
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

### narrow

At 34 columns every `automatic` slider stacks.

```wireframe 34x8 id=narrow-34
Opacity                        72%
 ━━━━━━━━━━━━━━━━━━━━━━●─────────

Row spacing                   1.45
 ╋━━━━━━━╋━━━━━●─┼──────┼───────┼

Latency             200 ms – 1.2 s
 ───●━━━━━━━━━━━━━━━●────────────
```

```text
Callouts (34x8, 0-based):
1. r0-r1 c0-c33  Stacked -- label and value on one row, the track under them, a cell in from each edge
2. r7 c0-c33  Range -- both thumbs keep a cell each
```

```text
── chars ──
Opacity                        72%
 ━━━━━━━━━━━━━━━━━━━━━━●─────────

Row spacing                   1.45
 ╋━━━━━━━╋━━━━━●─┼──────┼───────┼

Latency             200 ms – 1.2 s
 ───●━━━━━━━━━━━━━━━●────────────
── style ──
ppppppp........................ddd
.ddddddddddddddddddddddpLLLLLLLLL

ppppppppppp...................dddd
.ddddddddddddddpLLLLLLLLLLLLLLLLL

ppppppp.............ddd.dd.d.ddd.d
.LLLpdddddddddddddddpLLLLLLLLLLLL
── legend ──
.  default
d  fg=secondary -- a value, an end value, the fill
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
```

```wireframe 20x6 id=narrow-20
Opacity          72%
 ━━━━━━━━━━━━●─────

Temperature      0.6
 ━━━━━━━━━━●───────
 0                1
```

```text
Callouts (20x6, 0-based):
1. r0-r1 c0-c19  Stacked -- the same drawing down to 10 columns
```

```text
── chars ──
Opacity          72%
 ━━━━━━━━━━━━●─────

Temperature      0.6
 ━━━━━━━━━━●───────
 0                1
── style ──
ppppppp..........ddd
.ddddddddddddpLLLLL

ppppppppppp......ddd
.aaaaaaaaaaaLLLLLLL
.d................d
── legend ──
.  default
a  fg=accent -- the fill and the thumb in the `accent` look
d  fg=secondary -- a value, an end value, the fill
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
```

### ASCII

```wireframe 40x8 id=ascii-40
Opacity       ============*----      72%

Row spacing   +===+==*+---+---+     1.45

Latency                   200 ms - 1.2 s
>----o=================*---------------<

Volume        ======*----------       40
```

```text
Callouts (40x8, 0-based):
1. r0 c14-c30  Track -- fill `=`, thumb `*`, the rest `-`
2. r2 c14-c30  Ticks -- `+` on the fill and past it
3. r5 c0-c39  Focused range -- the active thumb is `*`, the other `o`
4. r0 c13 and c31  Blank -- the cells that hold the bars of a focused slider; the range's are `>` and `<`
```

```text
── chars ──
Opacity       ============*----      72%

Row spacing   +===+==*+---+---+     1.45

Latency                   200 ms - 1.2 s
>----o=================*---------------<

Volume        ======*----------       40
── style ──
ppppppp.......ddddddddddddpLLLL......ddd

ppppppppppp...dddddddpLLLLLLLLL.....dddd

FFFFFFF...................ddd.dd.d.ddd.d
fddddpffffffffffffffffffdddddddddddddddf

xxxxxx........xxxxxxxxxxxxxxxxx.......xx
── legend ──
.  default
d  fg=secondary -- a value, an end value, a resting fill, the empty track of a focused slider
F  fg=focus bold underline -- the focused control's label
f  fg=focus bold -- the bars and the fill of a focused slider
L  fg=border -- the empty track and its ticks
p  fg=primary -- a label, a thumb
x  fg=disabled -- disabled
```

### No colour

```wireframe 40x5 id=no-colour-40
Opacity      ▌━━━━━━━━━━━━●────▐     72%

Row spacing   ╋━━━╋━━●┼───┼───┼     1.45

Volume        ━━━━━━●──────────       40
```

```text
Callouts (40x5, 0-based):
1. r0 c0-c6  Label -- focused: bold and underlined
2. r0 c26  Thumb -- focused: bold
3. r4 c0-c39  Disabled -- all dim; `━` against `─` still says how far
4. r0 c13 and c31  Bars -- bold: the glyphs of a focused field say which slider has focus
```

```text
── chars ──
Opacity      ▌━━━━━━━━━━━━●────▐     72%

Row spacing   ╋━━━╋━━●┼───┼───┼     1.45

Volume        ━━━━━━●──────────       40
── style ──
FFFFFFF......ffffffffffffffddddf.....ddd

......................ddddddddd.....dddd

dddddd........ddddddddddddddddd.......dd
── legend ──
.  default
d  dim -- the empty track, a value, a disabled slider
F  bold underline -- the focused control's label
f  bold -- the bars and the fill of a focused slider
```

## Key table

`h` and `l` are ← and →, and `g` and `G` are Home and End. A focused slider sees a key before the program does. A key counts from the program's value, which the slider draws, so a second press before the program answers asks for the same value again. (owner to weigh)

| Key            | Precondition               | Effect                                                                                     | Consumed |
| -------------- | -------------------------- | ------------------------------------------------------------------------------------------ | -------- |
| ←              | focused                    | sends `change` with the active thumb one `step` lower                                      | yes      |
| →              | focused                    | sends `change` with the active thumb one `step` higher                                     | yes      |
| Home           | focused                    | sends `change` with the active thumb at `min`; the high thumb stops at the low one         | yes      |
| End            | focused                    | sends `change` with the active thumb at the last step; the low thumb stops at the high one | yes      |
| ← → Home End   | a thumb is held            | none: nothing is asked while a thumb is held                                               | yes      |
| ← → Home End   | the value would not change | none                                                                                       | yes      |
| Space          | focused, a range           | makes the other thumb the active one; no event                                             | yes      |
| Space          | focused, one value         | none                                                                                       | no       |
| Esc            | a thumb is held            | puts the thumb back and ends the drag; no event                                            | yes      |
| ↑ ↓ PgUp PgDn  | always                     | none, so a list, a form or a page around the slider can use them                           | no       |
| Tab, Shift-Tab | always                     | none; focus moves to the next or previous view                                             | no       |
| any other key  | always                     | none                                                                                       | no       |

## Mouse table

| Event   | Region                             | Precondition                           | Effect                                                                                           | Consumed |
| ------- | ---------------------------------- | -------------------------------------- | ------------------------------------------------------------------------------------------------ | -------- |
| move    | Track and the cell on each side    | enabled, with an `onChange`            | the thumb a press there would move draws in `accent`; no event                                   | no       |
| press   | Track                              | enabled                                | moves focus; the nearest thumb goes to the pointer and is held                                   | yes      |
| press   | the cell on each side of the track | enabled                                | moves focus; the nearest thumb goes to the value of that end of the track and is held            | yes      |
| drag    | anywhere                           | a thumb held                           | the thumb follows the pointer's column, whatever row it is on, to the nearest step               | yes      |
| release | anywhere                           | a thumb held, no track left to land on | puts the thumb back; no event                                                                    | yes      |
| release | anywhere                           | a thumb held                           | sends `change` when the value differs from the program's, or from one asked and not yet answered | yes      |
| press   | Label, Value, Ends                 | enabled                                | moves focus; changes no value                                                                    | yes      |
| press   | the label of the `Field` around it | enabled                                | moves focus; changes no value                                                                    | yes      |
| press   | Slider                             | disabled                               | none; the press falls through to the views behind                                                | no       |
| wheel   | Slider                             | always                                 | none; the page scrolls                                                                           | no       |

- The cell on each side of a track is part of it for the pointer, whether it holds a bar or is blank. (owner to weigh)
- On a range the nearest thumb takes the press, and the one on the pointer's side when both are as near. Where two thumbs share a cell, neither moves until the pointer leaves it, and whichever thumb faces the way the pointer went is then dragged.
- **Touch.** The thumb is one cell wide and is never the target: a tap anywhere on the track brings it there. The whole length is one row tall, and once held the thumb follows a finger that strays off the row. One cell of a 40-column track is about 2% of the span, so a finger sets a rough value and the keys the exact one.

## Events

| Event    | Payload                                  | When                                                    |
| -------- | ---------------------------------------- | ------------------------------------------------------- |
| `change` | `value`: a number, or both ends in order | a drag or a tap ended on a new value, or a key moved it |

Nothing is sent while a thumb is held. The program sets `value` in answer; when it does not, the thumb goes back. An answer to an earlier `change` that arrives during a later press or drag leaves the thumb held.

## Sizing

| Proposal                       | Result | Rule                                                                                                  |
| ------------------------------ | ------ | ----------------------------------------------------------------------------------------------------- |
| 80 x nil, `Opacity`            | 80x1   | fills the width; the track takes 57 cells                                                             |
| 40 x nil, `Opacity`            | 40x1   | the track takes 17 cells                                                                              |
| 38 x nil, `Opacity`            | 38x2   | 15 cells would be left, so the track takes its own row                                                |
| 40 x nil, a range of durations | 40x2   | its value column is 15 wide                                                                           |
| 80 x nil, `accent`             | 80x3   | always three rows                                                                                     |
| 40 x nil, `Volume`, a reason   | 40x2   | the reason takes a row of its own, and more where it wraps                                            |
| nil x nil, a long reason       | 2 rows | it widens to hold the reason on one row; wrapping it instead would keep columns (owner to weigh)      |
| nil x nil, `Opacity`           | 39x1   | the narrowest one-row drawing, a track of 16                                                          |
| nil x nil, no label            | 26x1   | a column wider than the track, the blanks and the value: the cell of the leading bar                  |
| 10 x nil, `Opacity`            | 10x3   | the floor, a track of 8; `Opacity` and `72%` leave no blank, so they take a row each (owner to weigh) |

## Colour

| Part        | `automatic` | `accent`    | Focused                       | Under the pointer | Disabled           | `NO_COLOR`                        |
| ----------- | ----------- | ----------- | ----------------------------- | ----------------- | ------------------ | --------------------------------- |
| Label       | `primary`   | `primary`   | `focus`, bold and underlined  | unchanged         | `disabled`         | plain; bold and underlined; dim   |
| Fill        | `secondary` | `accent`    | `focus`, bold; `accent`, bold | unchanged         | `disabled`         | `━` against `─`; plain; bold; dim |
| Empty track | `border`    | `border`    | `secondary`, or plain         | unchanged         | `disabled`         | dim                               |
| Thumb       | `primary`   | `accent`    | `focus`, bold                 | `accent`          | `disabled`         | plain; bold; dim                  |
| Other thumb | `primary`   | `accent`    | unchanged, `○`                | `accent`          | `disabled`         | `○` against `●`                   |
| Bars        | blank       | blank       | `focus`, bold                 | unchanged         | blank              | `▌` and `▐`, bold                 |
| Value, ends | `secondary` | `secondary` | unchanged                     | unchanged         | `disabled`         | dim                               |
| Reason      | not drawn   | not drawn   | not drawn                     | unchanged         | `disabled`, italic | dim, italic                       |

## Degradation

- **`NO_COLOR`.** The two looks differ by their rows, not their fill. The fill is plain and the empty track dim, as on the meters. A focused slider has the bars of a focused field, an underlined label and a bold fill and active thumb; without a label and too narrow for a track it underlines its value. The pointer changes nothing, and a reason stays italic.
- **ASCII.** The fill is `=`, the rest `-`, a tick `+`, a thumb `*`, the other thumb of a focused range `o`, a held thumb `@`. The bars of a focused slider are `>` and `<`, as on a field.
- **Narrow.** The track takes its own row; ticks go when they would crowd; below 10 columns the slider draws its label and value alone, without bars.

## Open questions

- **When the program hears.** Proposed: `change` on release only, as the reference has it. The alternative also sends it for each step of the drag, so a preview follows the thumb, and the program does its work many times a second. (owner to weigh)
