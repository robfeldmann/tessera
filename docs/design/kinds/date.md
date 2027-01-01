---
kind: view
status: implemented
wire: date
swift: DateControl
component: DatePicker
page: Input
group: choices
milestone: 3
cells: drawn
described: true
props:
- cursor
- marks
- max
- min
- month
- note
- open
- placeholder
- range
- today
- value
- weekStart
---

# DateControl

One row that holds a date; opening it lays a month to choose from beneath the row.

TSP reference: `elements/input.md#date`.

A program writes it as a [`DatePicker`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/DatePicker.md) in its default style.

Closed it is one row of a form. Its calendar is the month of [CalendarControl](calendar.md), with the same drawing, keys and presses.

## Anatomy

| Part        | Drawing                                                                                                               |
| ----------- | --------------------------------------------------------------------------------------------------------------------- |
| Field       | one row, 24 wide, a fill in `surface`; the well of an [`Input`](input.md) and a [`Picker`](../widgets/picker.md) menu |
| Value       | one cell in, `primary`: `Oct 30, 2026`, or `Oct 19 – 30, 2026`                                                        |
| Placeholder | in the value's place, `secondary`: the program's words, else the wording's `Pick a date` or `Pick dates`              |
| Chevron     | `▾` in `secondary`, on the last column but one                                                                        |
| Layer       | a rounded ring in `border` around the month, 30 wide, 10 rows, 11 with a note                                         |

- **Dates.** A date is written by the patterns of `Wording.dates`, so a program sets the names, their order and the marks between them. In English the month has three letters. A range names a month and a year once when both ends share it: `Oct 28 – Nov 3, 2026`, `Dec 28, 2026 – Jan 3, 2027`. A range with one end is `Oct 19, 2026 – …`. A longer language widens the field, and one in a narrow place is cut at its end.
- **Focused.** The fill stays, and the edges are `▌` and `▐` in `focus` on it. The value stays `primary`.
- **Invalid.** Both edges are `│` in `error` and the fill stays; focused, they are `▌` and `▐` in `error`. A [`Field`](field.md) around it draws the message and its mark.
- **Disabled.** The fill stays, the value and the chevron are `disabled` and the edges are blank. In ASCII and without colour, where the grey alone does not tell it from a field at rest, it stands between `[` and `]`; on the light `slots` tier, which has no `surface`, the edges are `│` in `disabled`. It opens nothing and takes no focus.
- **A reason.** `.disabled(reason:)` draws the reason in italics on the rows under the field, wrapped within the field's width, so nothing beside the field moves. An empty reason draws no line. A press on the reason does nothing.
- **Hover.** The field has no hover look; the days and steps of its calendar have those of [CalendarControl](calendar.md). (owner to weigh)
- **Read-only.** A date with no `change` handler draws its value in `primary` with no fill, edges or chevron. It opens nothing and takes no focus.
- **No typing.** The field is not a text field, so it brings up no keyboard on a phone.

## The calendar's layer

The calendar opens in a layer above the page, as an [`Overlay`](overlay.md) does. The page behind keeps its colours and nothing on it moves.

1. **Where.** On the row after the field, left edges in line, moved left until its right edge is in the window. Without room below it opens above, its last row on the row before the field.
2. **In a short window**, with room neither below nor above, it lies over its field: it starts under the field and moves up until its last row is in the window. It is never cut shorter, so every week can be reached with a finger. In a window of fewer rows than the layer the note goes first, then the ring; under eight rows the weeks scroll with the cursor, and a finger held on the last week in sight brings up the next.
3. **Keys.** While it is up it has every key but Ctrl-C, and Tab does nothing. The field keeps the edges of focus.
4. **Closing.** Picking a day closes it, and so does the last day of a range. Escape and a press outside close it with nothing picked, and that press goes no further. Focus is on the field again. A field disabled while it is up, or left with no `change` handler, closes it for good and sends no `toggle`; an `open` the program sends such a field shows nothing.
5. **One at a time.** A second calendar that the program opens lies over the first and has the keys.

## State model

| State                    | Owner   | Type                                                                             | Reset or clamp rule                                                                                                                                                               |
| ------------------------ | ------- | -------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| value                    | program | a day, or a range whose ends may be absent                                       | moves only when the program answers `change`                                                                                                                                      |
| calendar shown           | view    | `Bool`                                                                           | takes the program's `open` whenever that changes, once there is a month to open on; over a binding it is the binding's value on every pass; else a key, a press or a pick sets it |
| month, cursor, first end | view    | as in [CalendarControl](calendar.md#state-model), the cursor following the month | start afresh each time the calendar opens; a late answer to `change` moves none of them                                                                                           |
| invalid                  | program | through the `Field` around it                                                    | read on every draw                                                                                                                                                                |
| focused                  | library | `Bool`                                                                           | a disabled or read-only field takes none                                                                                                                                          |

A range that holds only its first day opens with that day picked, so one more pick completes it.

**The month it opens on** is `month`, else the value's, else the `cursor`'s, else today's, else that of `min`, else of `max`. With none of them there is nothing to show, so the field does not open: it sends no `toggle`, takes no Enter, Space or `↓` (a press focuses it and opens nothing), and holds an `open` from the program until there is a month. What today is belongs to the program, so a field that can be empty and has no `month`, `min` or `max` needs `today`. (owner to weigh) The alternative opens on the machine's date.

## States

### default

A day, an empty field, a range and an empty range.

```wireframe 80x7 id=default-80
 Oct 30, 2026         ▾

 Start day            ▾

 Oct 19 – 30, 2026    ▾

 Choose days          ▾
```

```text
Callouts (80x7, 0-based):
1. r0 c0-c23  Field -- one row on `surface`, 24 wide
2. r0 c22  Chevron -- `▾`, `secondary`
3. r2 c1-c9  Placeholder -- `secondary`; the program's words
4. r4 c1-c17  Range -- the month and the year once
```

```text
── chars ──
 Oct 30, 2026         ▾

 Start day            ▾

 Oct 19 – 30, 2026    ▾

 Choose days          ▾
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

qsssssssssqqqqqqqqqqqqsq

qqqqqqqqqqqqqqqqqqqqqqsq

qsssssssssssqqqqqqqqqqsq
── legend ──
.  default
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
```

```wireframe 40x7 id=default-40
 Oct 30, 2026         ▾

 Start day            ▾

 Oct 19 – 30, 2026    ▾

 Choose days          ▾
```

```text
Callouts (40x7, 0-based):
1. r0 c0-c23  Field -- one row on `surface`, 24 wide
2. r0 c22  Chevron -- `▾`, `secondary`
3. r2 c1-c9  Placeholder -- `secondary`; the program's words
4. r4 c1-c17  Range -- the month and the year once
```

```text
── chars ──
 Oct 30, 2026         ▾

 Start day            ▾

 Oct 19 – 30, 2026    ▾

 Choose days          ▾
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

qsssssssssqqqqqqqqqqqqsq

qqqqqqqqqqqqqqqqqqqqqqsq

qsssssssssssqqqqqqqqqqsq
── legend ──
.  default
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
```

### States of the field

```wireframe 80x11 id=states-80
 Oct 30, 2026         ▾

▌Oct 30, 2026         ▾▐

│Pick a date          ▾│

▌Oct 30, 2026         ▾▐

 Oct 30, 2026         ▾

 Oct 30, 2026
```

```text
Callouts (80x11, 0-based):
1. r0 c0-c23  At rest -- the fill alone
2. r2 c0-c23  Focused -- half-block edges in `focus`, on the fill
3. r4 c0-c23  Invalid -- `│` in `error`; the field around it draws the message
4. r6 c0-c23  Invalid, focused -- half-block edges in `error`
5. r8 c0-c23  Disabled -- the fill stays, the value and `▾` in `disabled`
6. r10 c0-c23  Read-only -- the value alone
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 30, 2026         ▾▐

│Pick a date          ▾│

▌Oct 30, 2026         ▾▐

 Oct 30, 2026         ▾

 Oct 30, 2026
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqqrqqqqrrrrrrrrrsF

esssssssssssqqqqqqqqqqse

GqqqrqqqrqqqqrrrrrrrrrsG

yyyyyyyyyyyyyyyyyyyyyyyy

.ppp.ppp.pppp
── legend ──
.  default
e  fg=error bg=surface -- edges of an invalid field
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
y  fg=disabled bg=surface -- a disabled field, on its fill
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
G  fg=error bg=surface bold -- focused and invalid
```

```wireframe 40x11 id=states-40
 Oct 30, 2026         ▾

▌Oct 30, 2026         ▾▐

│Pick a date          ▾│

▌Oct 30, 2026         ▾▐

 Oct 30, 2026         ▾

 Oct 30, 2026
```

```text
Callouts (40x11, 0-based):
1. r0 c0-c23  At rest -- the fill alone
2. r2 c0-c23  Focused -- half-block edges in `focus`, on the fill
3. r4 c0-c23  Invalid -- `│` in `error`; the field around it draws the message
4. r6 c0-c23  Invalid, focused -- half-block edges in `error`
5. r8 c0-c23  Disabled -- the fill stays, the value and `▾` in `disabled`
6. r10 c0-c23  Read-only -- the value alone
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 30, 2026         ▾▐

│Pick a date          ▾│

▌Oct 30, 2026         ▾▐

 Oct 30, 2026         ▾

 Oct 30, 2026
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqqrqqqqrrrrrrrrrsF

esssssssssssqqqqqqqqqqse

GqqqrqqqrqqqqrrrrrrrrrsG

yyyyyyyyyyyyyyyyyyyyyyyy

.ppp.ppp.pppp
── legend ──
.  default
e  fg=error bg=surface -- edges of an invalid field
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
y  fg=disabled bg=surface -- a disabled field, on its fill
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
G  fg=error bg=surface bold -- focused and invalid
```

### open

The cursor starts on the day the field holds. The field below is covered.

```wireframe 80x12 id=open-80
▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8•  9  10  11 │
│ 12  13  14ℹ 15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
│ Due on Friday              │
╰────────────────────────────╯
```

```text
Callouts (80x12, 0-based):
1. r0 c0-c23  Field -- keeps the edges of focus while its calendar is up
2. r1-r11 c0-c29  Layer -- a ring in `border`, on the row after the field
3. r2 c27  Step -- `disabled`: October 31 is the last day
4. r8 c17-c20  Cursor -- starts on the day the field holds
5. r10 c2-c14  Note -- `secondary`
```

```text
── chars ──
▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8•  9  10  11 │
│ 12  13  14ℹ 15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
│ Due on Friday              │
╰────────────────────────────╯
── style ──
FrrrsrrrsrrrrssssssssstF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........d...x.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............p...p...p...p.L
L..p...p...p...pa..p..pp..pp.L
L.pp..pp..ppi.pp..pp..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp.fAAc.pp.....L
L............................L
L.ddd.dd.dddddd..............L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
i  fg=info -- an info mark
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  fg=primary bg=surface -- the value
s  bg=surface -- the well
t  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

```wireframe 40x12 id=open-40
▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8•  9  10  11 │
│ 12  13  14ℹ 15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
│ Due on Friday              │
╰────────────────────────────╯
```

```text
Callouts (40x12, 0-based):
1. r0 c0-c23  Field -- keeps the edges of focus while its calendar is up
2. r1-r11 c0-c29  Layer -- a ring in `border`, on the row after the field
3. r2 c27  Step -- `disabled`: October 31 is the last day
4. r8 c17-c20  Cursor -- starts on the day the field holds
5. r10 c2-c14  Note -- `secondary`
```

```text
── chars ──
▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8•  9  10  11 │
│ 12  13  14ℹ 15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
│ Due on Friday              │
╰────────────────────────────╯
── style ──
FrrrsrrrsrrrrssssssssstF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........d...x.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............p...p...p...p.L
L..p...p...p...pa..p..pp..pp.L
L.pp..pp..ppi.pp..pp..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp.fAAc.pp.....L
L............................L
L.ddd.dd.dddddd..............L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
i  fg=info -- an info mark
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  fg=primary bg=surface -- the value
s  bg=surface -- the well
t  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

The range waits for its last day.

```wireframe 80x13 id=open-range-80
 Oct 30, 2026         ▾

▌Oct 19, 2026 – …     ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│ 12  13  14  15  16  17  18 │
│❯19▌ 20  21  22  23  24  25 │
│ 26  27  28  29  30  31     │
│                            │
╰────────────────────────────╯
```

```text
Callouts (80x13, 0-based):
1. r2 c1-c16  Half a range -- the first day and `…`
2. r8 c1-c4  First day -- picked; the next pick is the last day
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 19, 2026 – …     ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│ 12  13  14  15  16  17  18 │
│❯19▌ 20  21  22  23  24  25 │
│ 26  27  28  29  30  31     │
│                            │
╰────────────────────────────╯
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqqrqqqqrqrqrrrrrsF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........x...x.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............x...x...x...x.L
L..x...p...p...p...p..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
LfAAc.pp..pp..pp..pp..pp..pp.L
L.pp..pp..xx..xx..xx..xx.....L
L............................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 40x13 id=open-range-40
 Oct 30, 2026         ▾

▌Oct 19, 2026 – …     ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│ 12  13  14  15  16  17  18 │
│❯19▌ 20  21  22  23  24  25 │
│ 26  27  28  29  30  31     │
│                            │
╰────────────────────────────╯
```

```text
Callouts (40x13, 0-based):
1. r2 c1-c16  Half a range -- the first day and `…`
2. r8 c1-c4  First day -- picked; the next pick is the last day
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 19, 2026 – …     ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│ 12  13  14  15  16  17  18 │
│❯19▌ 20  21  22  23  24  25 │
│ 26  27  28  29  30  31     │
│                            │
╰────────────────────────────╯
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqqrqqqqrqrqrrrrrsF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........x...x.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............x...x...x...x.L
L..x...p...p...p...p..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
LfAAc.pp..pp..pp..pp..pp..pp.L
L.pp..pp..xx..xx..xx..xx.....L
L............................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

### open-step-1

The last day is picked: the calendar is gone and focus is on the field.

```wireframe 80x3 id=open-step-1-80
 Oct 30, 2026         ▾

▌Oct 19 – 27, 2026    ▾▐
```

```text
Callouts (80x3, 0-based):
1. r2 c0-c23  Range -- both ends; focus is back on the field
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 19 – 27, 2026    ▾▐
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqrqrqqqrqqqqrrrrsF
── legend ──
.  default
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 40x3 id=open-step-1-40
 Oct 30, 2026         ▾

▌Oct 19 – 27, 2026    ▾▐
```

```text
Callouts (40x3, 0-based):
1. r2 c0-c23  Range -- both ends; focus is back on the field
```

```text
── chars ──
 Oct 30, 2026         ▾

▌Oct 19 – 27, 2026    ▾▐
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

FqqqrqqrqrqqqrqqqqrrrrsF
── legend ──
.  default
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

### preview

```wireframe 80x17 id=preview-80
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│(12) 13  14  15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
╰────────────────────────────╯
```

```text
Callouts (80x17, 0-based):
1. r7-r16 c0-c29  Layer -- ten rows without a note
2. r11 c1-c4  Today -- `(12)`
```

```text
── chars ──
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│(12) 13  14  15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
╰────────────────────────────╯
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

qqqqqqqqqqqqqqqqqqqqqqsq

qssssssssssqqqqqqqqqqqsq

FqqqrqqqrqqqqrrrrrrrrrsF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........d...d.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............p...p...p...p.L
L..p...p...p...p...p..pp..pp.L
Lpttp.pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp.fAAc.pp.....L
L............................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 40x17 id=preview-40
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│(12) 13  14  15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
╰────────────────────────────╯
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c0-c29  Layer -- ten rows without a note
2. r11 c1-c4  Today -- `(12)`
```

```text
── chars ──
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

▌Oct 30, 2026         ▾▐
╭────────────────────────────╮
│ October 2026         ◂   ▸ │
│ Mo  Tu  We  Th  Fr  Sa  Su │
│              1   2   3   4 │
│  5   6   7   8   9  10  11 │
│(12) 13  14  15  16  17  18 │
│ 19  20  21  22  23  24  25 │
│ 26  27  28  29 ❯30▌ 31     │
│                            │
╰────────────────────────────╯
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

qqqqqqqqqqqqqqqqqqqqqqsq

qssssssssssqqqqqqqqqqqsq

FqqqrqqqrqqqqrrrrrrrrrsF
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
L.PPPPPPP.PPPP.........d...d.L
L.dd..dd..dd..dd..dd..dd..dd.L
L..............p...p...p...p.L
L..p...p...p...p...p..pp..pp.L
Lpttp.pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp..pp..pp..pp.L
L.pp..pp..pp..pp.fAAc.pp.....L
L............................L
LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

### Over a form

A settings form with the calendar of its third field up. Every label is right-aligned in 12 cells and every control starts at the 15th column. The third field takes no day before October 6, 2026.

```wireframe 80x17 id=form-80
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

     Expires  ▌Oct 30, 2026         ▾▐
              ╭────────────────────────────╮
       Owner  │ October 2026         ◂   ▸ │
              │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeout  │              1   2   3   4 │
              │  5   6   7   8   9  10  11 │
      Notify  │(12) 13  14  15  16  17  18 │                                  ▾
              │ 19  20  21  22  23  24  25 │
   Log level  │ 26  27  28  29 ❯30▌ 31     │                                  ▾
              │                            │
              ╰────────────────────────────╯
```

```text
Callouts (80x17, 0-based):
1. r7-r16 c14-c43  Layer -- under the field, left edges in line
2. r6 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r6 c5-c11  Label -- `focus`, bold: focus is in its control
4. r8-r14 c0-c13  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1                                                      ▾

     Expires  ▌Oct 30, 2026         ▾▐
              ╭────────────────────────────╮
       Owner  │ October 2026         ◂   ▸ │
              │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeout  │              1   2   3   4 │
              │  5   6   7   8   9  10  11 │
      Notify  │(12) 13  14  15  16  17  18 │                                  ▾
              │ 19  20  21  22  23  24  25 │
   Log level  │ 26  27  28  29 ❯30▌ 31     │                                  ▾
              │                            │
              ╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq

......pppppp..qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq

.....fffffff..FqqqrqqqrqqqqrrrrrrrrrsF
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.......ppppp..L.PPPPPPP.PPPP.........x...d.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............L.dd..dd..dd..dd..dd..dd..dd.L
.....ppppppp..L..............x...x...x...x.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............L..x...p...p...p...p..pp..pp.L
......pppppp..Lpttp.pp..pp..pp..pp..pp..pp.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq
..............L.pp..pp..pp..pp..pp..pp..pp.L
...ppp.ppppp..L.pp..pp..pp..pp.fAAc.pp.....Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq
..............L............................L
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 40x17 id=form-40
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

     Expires  ▌Oct 30, 2026         ▾▐
          ╭────────────────────────────╮
       Own│ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
      Noti│(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
   Log lev│ 26  27  28  29 ❯30▌ 31     │
          │                            │
          ╰────────────────────────────╯
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r6 c5-c11  Label -- `focus`, bold: focus is in its control
4. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1              ▾

     Expires  ▌Oct 30, 2026         ▾▐
          ╭────────────────────────────╮
       Own│ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
      Noti│(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
   Log lev│ 26  27  28  29 ❯30▌ 31     │
          │                            │
          ╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqqqqqqqq

......pppppp..qqqqqqqqqqqqqqqqqqqqqqqqsq

.....fffffff..FqqqrqqqrqqqqrrrrrrrrrsF
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.......pppL.PPPPPPP.PPPP.........x...d.L
..........L.dd..dd..dd..dd..dd..dd..dd.L
.....pppppL..............x...x...x...x.L
..........L..x...p...p...p...p..pp..pp.L
......ppppLpttp.pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp..pp..pp..pp.L
...ppp.pppL.pp..pp..pp..pp.fAAc.pp.....L
..........L............................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 34x17 id=form-34
Settings  vale-api

        Name   vale-api

      Region   eu-west-1        ▾

     Expires  ▌Oct 30, 2026     ▾▐
    ╭────────────────────────────╮
    │ October 2026         ◂   ▸ │
    │ Mo  Tu  We  Th  Fr  Sa  Su │
    │              1   2   3   4 │
    │  5   6   7   8   9  10  11 │
    │(12) 13  14  15  16  17  18 │
    │ 19  20  21  22  23  24  25 │
   L│ 26  27  28  29 ❯30▌ 31     │
    │                            │
    ╰────────────────────────────╯
```

```text
Callouts (34x17, 0-based):
1. r7-r16 c4-c33  Layer -- moved left until its right edge is in the window
2. r6 c14-c33  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r6 c5-c11  Label -- `focus`, bold: focus is in its control
4. r8-r14 c0-c3  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region   eu-west-1        ▾

     Expires  ▌Oct 30, 2026     ▾▐
    ╭────────────────────────────╮
    │ October 2026         ◂   ▸ │
    │ Mo  Tu  We  Th  Fr  Sa  Su │
    │              1   2   3   4 │
    │  5   6   7   8   9  10  11 │
    │(12) 13  14  15  16  17  18 │
    │ 19  20  21  22  23  24  25 │
   L│ 26  27  28  29 ❯30▌ 31     │
    │                            │
    ╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqq

......pppppp..qqqqqqqqqqqqqqqqqqsq

.....fffffff..FqqqrqqqrqqqqrrrrrsF
....LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
....L.PPPPPPP.PPPP.........x...d.L
....L.dd..dd..dd..dd..dd..dd..dd.L
....L..............x...x...x...x.L
....L..x...p...p...p...p..pp..pp.L
....Lpttp.pp..pp..pp..pp..pp..pp.L
....L.pp..pp..pp..pp..pp..pp..pp.L
...pL.pp..pp..pp..pp.fAAc.pp.....L
....L............................L
....LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

### No room below

The field is on the window's last row.

```wireframe 80x15 id=above-80
Settings  vale-api

        Name   vale-api

      Region  ╭────────────────────────────╮                                  ▾
              │ October 2026         ◂   ▸ │
       Owner  │ Mo  Tu  We  Th  Fr  Sa  Su │
              │              1   2   3   4 │
     Timeout  │  5   6   7   8   9  10  11 │
              │(12) 13  14  15  16  17  18 │
      Notify  │ 19  20  21  22  23  24  25 │                                  ▾
              │ 26  27  28  29 ❯30▌ 31     │
   Log level  │                            │                                  ▾
              ╰────────────────────────────╯
     Expires  ▌Oct 30, 2026         ▾▐
```

```text
Callouts (80x15, 0-based):
1. r4-r13 c14-c43  Layer -- its last row on the row before the field
2. r14 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r14 c5-c11  Label -- `focus`, bold: focus is in its control
4. r4-r12 c0-c13  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Region  ╭────────────────────────────╮                                  ▾
              │ October 2026         ◂   ▸ │
       Owner  │ Mo  Tu  We  Th  Fr  Sa  Su │
              │              1   2   3   4 │
     Timeout  │  5   6   7   8   9  10  11 │
              │(12) 13  14  15  16  17  18 │
      Notify  │ 19  20  21  22  23  24  25 │                                  ▾
              │ 26  27  28  29 ❯30▌ 31     │
   Log level  │                            │                                  ▾
              ╰────────────────────────────╯
     Expires  ▌Oct 30, 2026         ▾▐
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq

......pppppp..LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq
..............L.PPPPPPP.PPPP.........x...d.L
.......ppppp..L.dd..dd..dd..dd..dd..dd..dd.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............L..............x...x...x...x.L
.....ppppppp..L..x...p...p...p...p..pp..pp.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq
..............Lpttp.pp..pp..pp..pp..pp..pp.L
......pppppp..L.pp..pp..pp..pp..pp..pp..pp.Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq
..............L.pp..pp..pp..pp.fAAc.pp.....L
...ppp.ppppp..L............................Lqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqsq
..............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.....fffffff..FqqqrqqqrqqqqrrrrrrrrrsF
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
r  bg=surface -- the well
```

```wireframe 40x15 id=above-40
Settings  vale-api

        Name   vale-api

      Regi╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
       Own│ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
     Timeo│  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
      Noti│ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
   Log lev│                            │
          ╰────────────────────────────╯
     Expires  ▌Oct 30, 2026         ▾▐
```

```text
Callouts (40x15, 0-based):
1. r4-r13 c10-c39  Layer -- its last row on the row before the field
2. r14 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r14 c5-c11  Label -- `focus`, bold: focus is in its control
4. r4-r12 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Regi╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
       Own│ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
     Timeo│  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
      Noti│ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
   Log lev│                            │
          ╰────────────────────────────╯
     Expires  ▌Oct 30, 2026         ▾▐
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqqqqqqqq

......ppppLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.PPPPPPP.PPPP.........x...d.L
.......pppL.dd..dd..dd..dd..dd..dd..dd.L
..........L..............x...x...x...x.L
.....pppppL..x...p...p...p...p..pp..pp.L
..........Lpttp.pp..pp..pp..pp..pp..pp.L
......ppppL.pp..pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp.fAAc.pp.....L
...ppp.pppL............................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.....fffffff..FqqqsqqqsqqqqsssssssssrF
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
s  bg=surface -- the well
r  fg=secondary bg=surface -- placeholder, prompt, affix or mark in the well
```

### A short window

Fourteen rows, and the field has six above it and seven below, so the calendar lies over it with all its weeks.

```wireframe 40x14 id=short-40
Settings  vale-api

        Name   vale-api

      Regi╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
     Expir│ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
       Own│  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
     Timeo│ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
      Noti│                            │
          ╰────────────────────────────╯
```

```text
Callouts (40x14, 0-based):
1. r4-r13 c10-c39  Layer -- whole, moved up until its last row is in the window; it covers its field
2. r6 c5-c9  Label -- `focus`, bold: focus is in its control
3. r0-r3 c0-c39  Outside -- a tap here, or left of the layer, closes it
```

```text
── chars ──
Settings  vale-api

        Name   vale-api

      Regi╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
     Expir│ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
       Own│  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
     Timeo│ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
      Noti│                            │
          ╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

........pppp..qqqqqqqqqqqqqqqqqqqqqqqqqq

......ppppLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.PPPPPPP.PPPP.........x...d.L
.....fffffL.dd..dd..dd..dd..dd..dd..dd.L
..........L..............x...x...x...x.L
.......pppL..x...p...p...p...p..pp..pp.L
..........Lpttp.pp..pp..pp..pp..pp..pp.L
.....pppppL.pp..pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp.fAAc.pp.....L
......ppppL............................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

### narrow

Sixteen columns still hold a day. A range is cut.

```wireframe 16x3 id=narrow-16
 Oct 30, 2026 ▾

 Oct 19 – 30… ▾
```

```text
Callouts (16x3, 0-based):
1. r0 c0-c15  One day -- whole
2. r2 c12  Range -- cut with `…`
```

```text
── chars ──
 Oct 30, 2026 ▾

 Oct 19 – 30… ▾
── style ──
qqqqqqqqqqqqqqsq

qqqqqqqqqqqqqqsq
── legend ──
.  default
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
```

### ASCII

```wireframe 40x17 id=ascii-40
Settings  vale-api

        Name  |vale-api                |

      Region  |eu-west-1              v|

     Expires  >Oct 30, 2026         v<
          +----------------------------+
       Own| October 2026         <   > |
          | Mo  Tu  We  Th  Fr  Sa  Su |
     Timeo|              1   2   3   4 |
          |  5   6   7   8   9  10  11 |
      Noti|(12) 13  14  15  16  17  18 |
          | 19  20  21  22  23  24  25 |
   Log lev| 26  27  28  29 >30] 31     |
          |                            |
          +----------------------------+
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r6 c5-c11  Label -- `focus`, bold: focus is in its control
4. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name  |vale-api                |

      Region  |eu-west-1              v|

     Expires  >Oct 30, 2026         v<
          +----------------------------+
       Own| October 2026         <   > |
          | Mo  Tu  We  Th  Fr  Sa  Su |
     Timeo|              1   2   3   4 |
          |  5   6   7   8   9  10  11 |
      Noti|(12) 13  14  15  16  17  18 |
          | 19  20  21  22  23  24  25 |
   Log lev| 26  27  28  29 >30] 31     |
          |                            |
          +----------------------------+
── style ──
PPPPPPPP..dddddddd

........pppp..LqqqqqqqqqqqqqqqqqqqqqqqqL

......pppppp..LqqqqqqqqqqqqqqqqqqqqqqqsL

.....fffffff..FqqqwqqqwqqqqwwwwwwwwwsF
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
.......pppL.PPPPPPP.PPPP.........x...d.L
..........L.dd..dd..dd..dd..dd..dd..dd.L
.....pppppL..............x...x...x...x.L
..........L..x...p...p...p...p..pp..pp.L
......ppppLpttp.pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp..pp..pp..pp.L
...ppp.pppL.pp..pp..pp..pp.fAAc.pp.....L
..........L............................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the label and edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
F  fg=focus bg=surface bold -- the focused edge
w  bg=surface -- the well
```

### No colour

A closed field has its edges here, since there is no fill to show it, and the field with focus has `▌` and `▐`.

```wireframe 40x17 id=no-colour-40
Settings  vale-api

        Name  │vale-api                │

      Region  │eu-west-1              ▾│

     Expires  ▌Oct 30, 2026         ▾▐
          ╭────────────────────────────╮
       Own│ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
      Noti│(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
   Log lev│ 26  27  28  29 ❯30▌ 31     │
          │                            │
          ╰────────────────────────────╯
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c14-c37  Field -- 24 wide, or as wide as the room; the edges of focus tie it to the layer
3. r6 c5-c11  Label -- `focus`, bold: focus is in its control
4. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  vale-api

        Name  │vale-api                │

      Region  │eu-west-1              ▾│

     Expires  ▌Oct 30, 2026         ▾▐
          ╭────────────────────────────╮
       Own│ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
      Noti│(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
   Log lev│ 26  27  28  29 ❯30▌ 31     │
          │                            │
          ╰────────────────────────────╯
── style ──
ffffffff..dddddddd



......................................d

.....fffffff..f.....................df
..........dddddddddddddddddddddddddddddd
..........d.fffffff.ffff.........d...d.d
..........d.dd..dd..dd..dd..dd..dd..dd.d
..........d..............d...d...d...d.d
..........d..d.........................d
..........d.tt.........................d
..........d............................d
..........d................fAA.........d
..........d............................d
..........dddddddddddddddddddddddddddddd
── legend ──
.  default
A  reverse bold -- a chosen day
d  dim -- `▾`, a weekday, a step, the note, a day outside the limits, disabled, the ring of the layer
f  bold -- a title, the label and edges of the field with focus, the cursor
t  underline -- today
```

## Key table

| Key                                                             | Precondition                             | Effect                                                                                   | Consumed |
| --------------------------------------------------------------- | ---------------------------------------- | ---------------------------------------------------------------------------------------- | -------- |
| Enter, Space, ↓                                                 | focused, closed, with a month to open on | shows the calendar; sends `toggle`                                                       | yes      |
| Tab, Shift-Tab                                                  | closed                                   | none; focus moves to the next or previous view                                           | no       |
| any other key                                                   | closed                                   | none                                                                                     | no       |
| Enter, Space                                                    | calendar up, a day                       | sends `change`, then `toggle`; the calendar closes                                       | yes      |
| Enter, Space                                                    | calendar up, a range                     | the first press sets the first day; the second sends `change`, then `toggle`, and closes | yes      |
| arrows and their letters, Home, End, `g`, `G`, PageUp, PageDown | calendar up                              | as in [CalendarControl](calendar.md#key-table)                                           | yes      |
| t                                                               | calendar up, a today to go to            | as in [CalendarControl](calendar.md#key-table): goes to today                            | yes      |
| Escape                                                          | calendar up                              | closes it and forgets a first day; sends `toggle`                                        | yes      |
| any other key                                                   | calendar up                              | none; it stays up                                                                        | yes      |

## Mouse table

| Event                | Region                             | Precondition                      | Effect                                               | Consumed |
| -------------------- | ---------------------------------- | --------------------------------- | ---------------------------------------------------- | -------- |
| click                | field, its whole width             | enabled, with a month to open on  | moves focus and shows the calendar; sends `toggle`   | yes      |
| click                | field                              | enabled, with no month to open on | moves focus; opens nothing and sends no `toggle`     | yes      |
| click                | the label of the `Field` around it | enabled                           | moves focus; opens nothing and sends no `toggle`     | yes      |
| click                | field                              | disabled or read-only             | none; the press falls through to the views behind    | no       |
| press, drag, release | a day                              | calendar up                       | the cursor follows; the release picks, as Enter does | yes      |
| press                | a step, four cells                 | calendar up                       | turns the page, the cursor with it; sends `action`   | yes      |
| press                | elsewhere in the layer             | calendar up                       | none; it stays up                                    | yes      |
| press                | outside, the field included        | calendar up                       | closes it; sends `toggle`; the press goes no further | yes      |
| wheel                | anywhere                           | calendar up                       | none                                                 | yes      |

**Touch.** The field is a target 24 cells wide and one row tall. In the calendar a finger lands, slides to the right day and lifts; lifting off the weeks picks nothing. At 34 columns the layer leaves four columns of the page beside it and rows of it above the layer, so there is always somewhere to tap to close it.

## Events

| Event    | Payload                                                   | When                                                                   |
| -------- | --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `change` | `value`: a day, or both ends of the range, earlier first  | a day was picked, or the last day of a range                           |
| `toggle` | `collapsed`: `false` when it opens, `true` when it closes | a key, a press or a pick showed or closed the calendar; after `change` |
| `action` | `act: "month"`, `value`: the month now shown              | the page turned                                                        |

The kind shows and closes its calendar itself, so a program that ignores `toggle` has a field that works.

## Sizing

| Proposal                                | Result | Rule                                                                        |
| --------------------------------------- | ------ | --------------------------------------------------------------------------- |
| nil x nil                               | 24x1   | the same width empty or filled, so picking moves nothing                    |
| 80 x nil                                | 24x1   | never stretches                                                             |
| nil x nil, `Dec 28, 2026 – Jan 3, 2027` | 30x1   | a longer range widens it, and keeps it wide while a new first day is picked |
| 22 x nil                                | 22x1   | the value keeps its place; the blank before `▾` shrinks                     |
| 16 x nil                                | 16x1   | the floor: a day is whole, a range is cut with `…`                          |

The layer takes no part in the layout. It is 30 by 10, or 11 with a note, and needs a window at least 30 wide and 8 tall to show every week.

## Colour

| Part                 | At rest     | Focused                  | Invalid                                   | Disabled   | `NO_COLOR`                     |
| -------------------- | ----------- | ------------------------ | ----------------------------------------- | ---------- | ------------------------------ |
| Fill                 | `surface`   | `surface`                | `surface`                                 | `surface`  | none                           |
| Edges                | blank       | `▌` `▐` in `focus`, bold | `│` in `error`; `▌` `▐` bold when focused | blank      | `│`; `▌` `▐` bold; `[` `]` dim |
| Value                | `primary`   | `primary`                | `primary`                                 | `disabled` | plain; dim when disabled       |
| Placeholder, chevron | `secondary` | `secondary`              | `secondary`                               | `disabled` | dim                            |
| Ring of the layer    | `border`    |                          |                                           |            | dim                            |

The month in the layer takes the roles of [CalendarControl](calendar.md#colour).

## Degradation

- **`NO_COLOR`.** The field shows its edges at rest. An invalid field looks like one at rest, so the mark and message of the `Field` around it carry the error.
- **ASCII.** Edges are `|` where there is no fill, `>` and `<`, bold, when focused, and `[` `]` when disabled; a disabled field keeps its fill. The chevron is `v`, the ring `+`, `-` and `|`, and the dash of a range `-`, whatever pattern writes it.
- **Narrow.** The field shrinks to 16 columns. The layer keeps its 30 and moves left.

## Open questions

- **Where the calendar opens on a phone.** Proposed: beside its field at every width, so the eye stays on the row. The alternative at 40 columns and below puts it at the bottom of the window at the full width, near the thumb and always in one place, over whatever is there. (owner to weigh)

```text
beside the field                          at the bottom
      Region   eu-west-1             ▾          Region   eu-west-1             ▾

     Expires  ▌Oct 30, 2026         ▾▐         Expires  ▌Oct 30, 2026         ▾▐
          ╭────────────────────────────╮
       Own│ October 2026         ◂   ▸ │         Owner   platform
          │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│              1   2   3   4 │  ╭──────────────────────────────────────╮
          │  5   6   7   8   9  10  11 │  │      October 2026         ◂   ▸      │
```

- **In a short window.** Proposed: it lies over its field with every week in sight, since its title and chosen day say what the field says. The alternative keeps the field in sight and cuts the layer to the room beside it, as other layers are: in a window of 14 rows three weeks show and the others scroll. (owner to weigh)

```text
over the field, every week                under it, three weeks at a time
Settings  vale-api                        Settings  vale-api

        Name   vale-api                           Name   vale-api

      Regi╭────────────────────────────╮        Region   eu-west-1             ▾
          │ October 2026         ◂   ▸ │
     Expir│ Mo  Tu  We  Th  Fr  Sa  Su │       Expires  ▌Oct 30, 2026         ▾▐
          │              1   2   3   4 │            ╭────────────────────────────╮
       Own│  5   6   7   8   9  10  11 │         Own│ October 2026         ◂   ▸ │
          │(12) 13  14  15  16  17  18 │            │ Mo  Tu  We  Th  Fr  Sa  Su │
     Timeo│ 19  20  21  22  23  24  25 │       Timeo│(12) 13  14  15  16  17  18 │
          │ 26  27  28  29 ❯30▌ 31     │            │ 19  20  21  22  23  24  25 │
      Noti│                            │        Noti│ 26  27  28  29 ❯30▌ 31     │
          ╰────────────────────────────╯            ╰────────────────────────────╯
```

- **When the calendar closes.** Proposed: as soon as the day is picked, which is one press fewer in a form. The alternative leaves it up with the new day chosen until Escape or a press outside, so a wrong day is put right without opening it again. (owner to weigh)

```text
closes on the pick                        stays until closed
     Expires  ▌Oct 21, 2026         ▾▐         Expires  ▌Oct 21, 2026         ▾▐
                                                    ╭────────────────────────────╮
       Owner   platform                          Own│ October 2026         ◂   ▸ │
```
