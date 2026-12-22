---
kind: view
status: wireframed
wire: date
swift: DateView
page: Input
group: choices
milestone: 3
cells: fallback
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

# DateView

A date field that opens a month calendar under it.

TSP reference: `elements/input.md#date`.

Closed it is one row of a form. Its calendar is the month of [CalendarView](calendar.md), with the same drawing, keys and presses.

## Anatomy

| Part        | Drawing                                                                                               |
| ----------- | ----------------------------------------------------------------------------------------------------- |
| Field       | one row, 24 wide, a fill in `surface`; the well of an [`Input`](input.md) and a [`Select`](select.md) |
| Value       | one cell in, `primary`: `Oct 30, 2026`, or `Oct 19 – 30, 2026`                                        |
| Placeholder | in the value's place, `secondary`: the program's words, else `Pick a date` or `Pick dates`            |
| Chevron     | `▾` in `secondary`, on the last column but one                                                        |
| Layer       | a rounded ring in `border` around the month, 30 wide, 10 rows, 11 with a note                         |

- **Dates.** The month is cut to three letters. A range names a month and a year once when both ends share it: `Oct 28 – Nov 3, 2026`, `Dec 28, 2026 – Jan 3, 2027`. A range with one end is `Oct 19, 2026 – …`.
- **Focused.** Both edges are `┃` in `focus`, the value is bold and the fill goes.
- **Invalid.** Both edges are `│` in `error`; a [`Field`](field.md) around it draws the message and its mark.
- **Disabled.** The edges are `[` and `]`, and all of it is `disabled`.
- **Read-only.** A date with no `change` handler draws its value in `primary` with no fill, edges or chevron. It opens nothing and takes no focus.
- **No typing.** The field is not a text field, so it brings up no keyboard on a phone.

## The calendar's layer

The calendar opens in a layer above the page, as an [`Overlay`](overlay.md) does. The page behind keeps its colours and nothing on it moves.

1. **Where.** On the row after the field, left edges in line. It moves left until its right edge is in the window. Without room below it opens above, its last row on the row before the field.
2. **Keys.** While it is up it has every key but Ctrl-C, and Tab does nothing. The field keeps the edges of focus.
3. **Closing.** Picking a day closes it, and so does the last day of a range. Escape and a press outside close it with nothing picked, and that press goes no further. Focus is on the field again.
4. **One at a time.** A second calendar that the program opens lies over the first and has the keys.

## State model

| State                    | Owner   | Type                                          | Reset or clamp rule                                                                     |
| ------------------------ | ------- | --------------------------------------------- | --------------------------------------------------------------------------------------- |
| value                    | program | a day, or a range whose ends may be absent    | moves only when the program answers `change`                                            |
| calendar shown           | view    | `Bool`                                        | takes the program's `open` whenever that changes; else a key, a press or a pick sets it |
| month, cursor, first end | view    | as in [CalendarView](calendar.md#state-model) | start afresh each time the calendar opens                                               |
| invalid                  | program | through the `Field` around it                 | read on every draw                                                                      |
| focused                  | library | `Bool`                                        | a disabled or read-only field takes none                                                |

A range that holds only its first day opens with that day picked, so one more pick completes it.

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

┃Oct 30, 2026         ▾┃

│Pick a date          ▾│

┃Oct 30, 2026         ▾┃

[Oct 30, 2026         ▾]

 Oct 30, 2026
```

```text
Callouts (80x11, 0-based):
1. r0 c0-c23  At rest -- the fill alone
2. r2 c0-c23  Focused -- heavy edges in `focus`, the value bold, no fill
3. r4 c0-c23  Invalid -- `│` in `error`; the field around it draws the message
4. r6 c0-c23  Invalid, focused -- heavy edges in `error`
5. r8 c0-c23  Disabled -- brackets, all in `disabled`
6. r10 c0-c23  Read-only -- the value alone
```

```text
── chars ──
 Oct 30, 2026         ▾

┃Oct 30, 2026         ▾┃

│Pick a date          ▾│

┃Oct 30, 2026         ▾┃

[Oct 30, 2026         ▾]

 Oct 30, 2026
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

fPPP.PPP.PPPP.........df

esssssssssssqqqqqqqqqqse

EPPP.PPP.PPPP.........dE

xxxx.xxx.xxxx.........xx

.ppp.ppp.pppp
── legend ──
.  default
d  fg=secondary -- `▾`, a weekday, a step, the note
E  fg=error bold -- edges of an invalid field with focus
e  fg=error bg=surface -- edges of an invalid field
f  fg=focus bold -- the edges of the field with focus, the cursor
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 40x11 id=states-40
 Oct 30, 2026         ▾

┃Oct 30, 2026         ▾┃

│Pick a date          ▾│

┃Oct 30, 2026         ▾┃

[Oct 30, 2026         ▾]

 Oct 30, 2026
```

```text
Callouts (40x11, 0-based):
1. r0 c0-c23  At rest -- the fill alone
2. r2 c0-c23  Focused -- heavy edges in `focus`, the value bold, no fill
3. r4 c0-c23  Invalid -- `│` in `error`; the field around it draws the message
4. r6 c0-c23  Invalid, focused -- heavy edges in `error`
5. r8 c0-c23  Disabled -- brackets, all in `disabled`
6. r10 c0-c23  Read-only -- the value alone
```

```text
── chars ──
 Oct 30, 2026         ▾

┃Oct 30, 2026         ▾┃

│Pick a date          ▾│

┃Oct 30, 2026         ▾┃

[Oct 30, 2026         ▾]

 Oct 30, 2026
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

fPPP.PPP.PPPP.........df

esssssssssssqqqqqqqqqqse

EPPP.PPP.PPPP.........dE

xxxx.xxx.xxxx.........xx

.ppp.ppp.pppp
── legend ──
.  default
d  fg=secondary -- `▾`, a weekday, a step, the note
E  fg=error bold -- edges of an invalid field with focus
e  fg=error bg=surface -- edges of an invalid field
f  fg=focus bold -- the edges of the field with focus, the cursor
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

### open

The cursor starts on the day the field holds. The field below is covered.

```wireframe 80x12 id=open-80
┃Oct 30, 2026         ▾┃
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
┃Oct 30, 2026         ▾┃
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
fPPP.PPP.PPPP.........df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
i  fg=info -- an info mark
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 40x12 id=open-40
┃Oct 30, 2026         ▾┃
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
┃Oct 30, 2026         ▾┃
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
fPPP.PPP.PPPP.........df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
i  fg=info -- an info mark
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

The range waits for its last day.

```wireframe 80x13 id=open-range-80
 Oct 30, 2026         ▾

┃Oct 19, 2026 – …     ▾┃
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

┃Oct 19, 2026 – …     ▾┃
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

fPPP.PPP.PPPP.P.P.....df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 40x13 id=open-range-40
 Oct 30, 2026         ▾

┃Oct 19, 2026 – …     ▾┃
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

┃Oct 19, 2026 – …     ▾┃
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

fPPP.PPP.PPPP.P.P.....df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

### open-step-1

The last day is picked: the calendar is gone and focus is on the field.

```wireframe 80x3 id=open-step-1-80
 Oct 30, 2026         ▾

┃Oct 19 – 27, 2026    ▾┃
```

```text
Callouts (80x3, 0-based):
1. r2 c0-c23  Range -- both ends; focus is back on the field
```

```text
── chars ──
 Oct 30, 2026         ▾

┃Oct 19 – 27, 2026    ▾┃
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

fPPP.PP.P.PPP.PPPP....df
── legend ──
.  default
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
P  fg=primary bold -- a title, the value of the field with focus
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
```

```wireframe 40x3 id=open-step-1-40
 Oct 30, 2026         ▾

┃Oct 19 – 27, 2026    ▾┃
```

```text
Callouts (40x3, 0-based):
1. r2 c0-c23  Range -- both ends; focus is back on the field
```

```text
── chars ──
 Oct 30, 2026         ▾

┃Oct 19 – 27, 2026    ▾┃
── style ──
qqqqqqqqqqqqqqqqqqqqqqsq

fPPP.PP.P.PPP.PPPP....df
── legend ──
.  default
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
P  fg=primary bold -- a title, the value of the field with focus
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
```

### preview

```wireframe 80x17 id=preview-80
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

┃Oct 30, 2026         ▾┃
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

┃Oct 30, 2026         ▾┃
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

fPPP.PPP.PPPP.........df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
```

```wireframe 40x17 id=preview-40
 Oct 30, 2026         ▾

 Oct 19 – 30, 2026    ▾

 Start date           ▾

┃Oct 30, 2026         ▾┃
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

┃Oct 30, 2026         ▾┃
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

fPPP.PPP.PPPP.........df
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
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
```

### Over a form

A settings form with the calendar of its third row up.

```wireframe 80x17 id=form-80
Settings  acme-api

Name         acme-api

Region       eu-west-1            ▾

Expires     ┃Oct 30, 2026         ▾┃
            ╭────────────────────────────╮
Owner       │ October 2026         ◂   ▸ │
            │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout     │              1   2   3   4 │
            │  5   6   7   8   9  10  11 │
Notify      │(12) 13  14  15  16  17  18 │
            │ 19  20  21  22  23  24  25 │
Log level   │ 26  27  28  29 ❯30▌ 31     │
            │                            │
▐Save▌   Dis╰────────────────────────────╯
```

```text
Callouts (80x17, 0-based):
1. r7-r16 c12-c41  Layer -- under the field, left edges in line
2. r6 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r8-r14 c0-c11  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  acme-api

Name         acme-api

Region       eu-west-1            ▾

Expires     ┃Oct 30, 2026         ▾┃
            ╭────────────────────────────╮
Owner       │ October 2026         ◂   ▸ │
            │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout     │              1   2   3   4 │
            │  5   6   7   8   9  10  11 │
Notify      │(12) 13  14  15  16  17  18 │
            │ 19  20  21  22  23  24  25 │
Log level   │ 26  27  28  29 ❯30▌ 31     │
            │                            │
▐Save▌   Dis╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

pppp........qqqqqqqqqqqqqqqqqqqqqqqq

pppppp......qqqqqqqqqqqqqqqqqqqqqqsq

ppppppp.....fPPP.PPP.PPPP.........df
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppp.......L.PPPPPPP.PPPP.........x...d.L
............L.dd..dd..dd..dd..dd..dd..dd.L
ppppppp.....L..............x...x...x...x.L
............L..x...p...p...p...p..pp..pp.L
pppppp......Lpttp.pp..pp..pp..pp..pp..pp.L
............L.pp..pp..pp..pp..pp..pp..pp.L
ppp.ppppp...L.pp..pp..pp..pp.fAAc.pp.....L
............L............................L
cAAAAc...pppLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 40x17 id=form-40
Settings  acme-api

Name         acme-api

Region       eu-west-1            ▾

Expires     ┃Oct 30, 2026         ▾┃
          ╭────────────────────────────╮
Owner     │ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout   │              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
Notify    │(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
Log level │ 26  27  28  29 ❯30▌ 31     │
          │                            │
▐Save▌   D╰────────────────────────────╯
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  acme-api

Name         acme-api

Region       eu-west-1            ▾

Expires     ┃Oct 30, 2026         ▾┃
          ╭────────────────────────────╮
Owner     │ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout   │              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
Notify    │(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
Log level │ 26  27  28  29 ❯30▌ 31     │
          │                            │
▐Save▌   D╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

pppp........qqqqqqqqqqqqqqqqqqqqqqqq

pppppp......qqqqqqqqqqqqqqqqqqqqqqsq

ppppppp.....fPPP.PPP.PPPP.........df
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppp.....L.PPPPPPP.PPPP.........x...d.L
..........L.dd..dd..dd..dd..dd..dd..dd.L
ppppppp...L..............x...x...x...x.L
..........L..x...p...p...p...p..pp..pp.L
pppppp....Lpttp.pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp..pp..pp..pp.L
ppp.ppppp.L.pp..pp..pp..pp.fAAc.pp.....L
..........L............................L
cAAAAc...pLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 34x17 id=form-34
Settings  acme-api

Name         acme-api

Region       eu-west-1          ▾

Expires     ┃Oct 30, 2026       ▾┃
    ╭────────────────────────────╮
Owne│ October 2026         ◂   ▸ │
    │ Mo  Tu  We  Th  Fr  Sa  Su │
Time│              1   2   3   4 │
    │  5   6   7   8   9  10  11 │
Noti│(12) 13  14  15  16  17  18 │
    │ 19  20  21  22  23  24  25 │
Log │ 26  27  28  29 ❯30▌ 31     │
    │                            │
▐Sav╰────────────────────────────╯
```

```text
Callouts (34x17, 0-based):
1. r7-r16 c4-c33  Layer -- moved left until its right edge is in the window
2. r6 c12-c33  Field -- keeps the edges of focus, which tie it to the layer
3. r8-r14 c0-c3  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  acme-api

Name         acme-api

Region       eu-west-1          ▾

Expires     ┃Oct 30, 2026       ▾┃
    ╭────────────────────────────╮
Owne│ October 2026         ◂   ▸ │
    │ Mo  Tu  We  Th  Fr  Sa  Su │
Time│              1   2   3   4 │
    │  5   6   7   8   9  10  11 │
Noti│(12) 13  14  15  16  17  18 │
    │ 19  20  21  22  23  24  25 │
Log │ 26  27  28  29 ❯30▌ 31     │
    │                            │
▐Sav╰────────────────────────────╯
── style ──
PPPPPPPP..dddddddd

pppp........qqqqqqqqqqqqqqqqqqqqqq

pppppp......qqqqqqqqqqqqqqqqqqqqsq

ppppppp.....fPPP.PPP.PPPP.......df
....LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppL.PPPPPPP.PPPP.........x...d.L
....L.dd..dd..dd..dd..dd..dd..dd.L
ppppL..............x...x...x...x.L
....L..x...p...p...p...p..pp..pp.L
ppppLpttp.pp..pp..pp..pp..pp..pp.L
....L.pp..pp..pp..pp..pp..pp..pp.L
ppp.L.pp..pp..pp..pp.fAAc.pp.....L
....L............................L
cAAALLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

### No room below

The field is on the window's last row.

```wireframe 80x15 id=above-80
Settings  acme-api

Name         acme-api

Region      ╭────────────────────────────╮
            │ October 2026         ◂   ▸ │
Owner       │ Mo  Tu  We  Th  Fr  Sa  Su │
            │              1   2   3   4 │
Timeout     │  5   6   7   8   9  10  11 │
            │(12) 13  14  15  16  17  18 │
Notify      │ 19  20  21  22  23  24  25 │
            │ 26  27  28  29 ❯30▌ 31     │
Log level   │                            │
            ╰────────────────────────────╯
Expires     ┃Oct 30, 2026         ▾┃
```

```text
Callouts (80x15, 0-based):
1. r4-r13 c12-c41  Layer -- its last row on the row before the field
2. r14 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r4-r12 c0-c11  Page behind -- as it was
```

```text
── chars ──
Settings  acme-api

Name         acme-api

Region      ╭────────────────────────────╮
            │ October 2026         ◂   ▸ │
Owner       │ Mo  Tu  We  Th  Fr  Sa  Su │
            │              1   2   3   4 │
Timeout     │  5   6   7   8   9  10  11 │
            │(12) 13  14  15  16  17  18 │
Notify      │ 19  20  21  22  23  24  25 │
            │ 26  27  28  29 ❯30▌ 31     │
Log level   │                            │
            ╰────────────────────────────╯
Expires     ┃Oct 30, 2026         ▾┃
── style ──
PPPPPPPP..dddddddd

pppp........qqqqqqqqqqqqqqqqqqqqqqqq

pppppp......LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
............L.PPPPPPP.PPPP.........x...d.L
ppppp.......L.dd..dd..dd..dd..dd..dd..dd.L
............L..............x...x...x...x.L
ppppppp.....L..x...p...p...p...p..pp..pp.L
............Lpttp.pp..pp..pp..pp..pp..pp.L
pppppp......L.pp..pp..pp..pp..pp..pp..pp.L
............L.pp..pp..pp..pp.fAAc.pp.....L
ppp.ppppp...L............................L
............LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppppp.....fPPP.PPP.PPPP.........df
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

```wireframe 40x15 id=above-40
Settings  acme-api

Name         acme-api

Region    ╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
Owner     │ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
Timeout   │  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
Notify    │ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
Log level │                            │
          ╰────────────────────────────╯
Expires     ┃Oct 30, 2026         ▾┃
```

```text
Callouts (40x15, 0-based):
1. r4-r13 c10-c39  Layer -- its last row on the row before the field
2. r14 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r4-r12 c0-c11  Page behind -- as it was
```

```text
── chars ──
Settings  acme-api

Name         acme-api

Region    ╭────────────────────────────╮
          │ October 2026         ◂   ▸ │
Owner     │ Mo  Tu  We  Th  Fr  Sa  Su │
          │              1   2   3   4 │
Timeout   │  5   6   7   8   9  10  11 │
          │(12) 13  14  15  16  17  18 │
Notify    │ 19  20  21  22  23  24  25 │
          │ 26  27  28  29 ❯30▌ 31     │
Log level │                            │
          ╰────────────────────────────╯
Expires     ┃Oct 30, 2026         ▾┃
── style ──
PPPPPPPP..dddddddd

pppp........qqqqqqqqqqqqqqqqqqqqqqqq

pppppp....LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
..........L.PPPPPPP.PPPP.........x...d.L
ppppp.....L.dd..dd..dd..dd..dd..dd..dd.L
..........L..............x...x...x...x.L
ppppppp...L..x...p...p...p...p..pp..pp.L
..........Lpttp.pp..pp..pp..pp..pp..pp.L
pppppp....L.pp..pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp.fAAc.pp.....L
ppp.ppppp.L............................L
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppppp.....fPPP.PPP.PPPP.........df
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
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
Settings  acme-api

Name        |acme-api              |

Region      |eu-west-1            v|

Expires     |Oct 30, 2026         v|
          +----------------------------+
Owner     | October 2026         <   > |
          | Mo  Tu  We  Th  Fr  Sa  Su |
Timeout   |              1   2   3   4 |
          |  5   6   7   8   9  10  11 |
Notify    |(12) 13  14  15  16  17  18 |
          | 19  20  21  22  23  24  25 |
Log level | 26  27  28  29 >30] 31     |
          |                            |
[Save]   D+----------------------------+
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  acme-api

Name        |acme-api              |

Region      |eu-west-1            v|

Expires     |Oct 30, 2026         v|
          +----------------------------+
Owner     | October 2026         <   > |
          | Mo  Tu  We  Th  Fr  Sa  Su |
Timeout   |              1   2   3   4 |
          |  5   6   7   8   9  10  11 |
Notify    |(12) 13  14  15  16  17  18 |
          | 19  20  21  22  23  24  25 |
Log level | 26  27  28  29 >30] 31     |
          |                            |
[Save]   D+----------------------------+
── style ──
PPPPPPPP..dddddddd

pppp........LqqqqqqqqqqqqqqqqqqqqqqL

pppppp......LqqqqqqqqqqqqqqqqqqqqqsL

ppppppp.....fPPP.PPP.PPPP.........df
..........LLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
ppppp.....L.PPPPPPP.PPPP.........x...d.L
..........L.dd..dd..dd..dd..dd..dd..dd.L
ppppppp...L..............x...x...x...x.L
..........L..x...p...p...p...p..pp..pp.L
pppppp....Lpttp.pp..pp..pp..pp..pp..pp.L
..........L.pp..pp..pp..pp..pp..pp..pp.L
ppp.ppppp.L.pp..pp..pp..pp.fAAc.pp.....L
..........L............................L
cAAAAc...pLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- `▾`, a weekday, a step, the note
f  fg=focus bold -- the edges of the field with focus, the cursor
L  fg=border -- the ring of the layer
P  fg=primary bold -- a title, the value of the field with focus
p  fg=primary -- a label, a value, a day
q  fg=primary bg=surface -- the value, on `surface`
s  fg=secondary bg=surface -- a placeholder and `▾`, on `surface`
t  fg=primary underline -- today
x  fg=disabled -- a field that is disabled; a day outside the limits, a step to no allowed day
```

### No colour

A closed field has its edges here, since there is no fill to show it.

```wireframe 40x17 id=no-colour-40
Settings  acme-api

Name        │acme-api              │

Region      │eu-west-1            ▾│

Expires     ┃Oct 30, 2026         ▾┃
          ╭────────────────────────────╮
Owner     │ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout   │              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
Notify    │(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
Log level │ 26  27  28  29 ❯30▌ 31     │
          │                            │
▐Save▌   D╰────────────────────────────╯
```

```text
Callouts (40x17, 0-based):
1. r7-r16 c10-c39  Layer -- moved left until its right edge is in the window
2. r6 c12-c35  Field -- keeps the edges of focus, which tie it to the layer
3. r8-r14 c0-c9  Page behind -- as it was: not dimmed, and nothing moved
```

```text
── chars ──
Settings  acme-api

Name        │acme-api              │

Region      │eu-west-1            ▾│

Expires     ┃Oct 30, 2026         ▾┃
          ╭────────────────────────────╮
Owner     │ October 2026         ◂   ▸ │
          │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout   │              1   2   3   4 │
          │  5   6   7   8   9  10  11 │
Notify    │(12) 13  14  15  16  17  18 │
          │ 19  20  21  22  23  24  25 │
Log level │ 26  27  28  29 ❯30▌ 31     │
          │                            │
▐Save▌   D╰────────────────────────────╯
── style ──
ffffffff..dddddddd



..................................d

............ffff.fff.ffff.........df

............fffffff.ffff.........d...d
............dd..dd..dd..dd..dd..dd..dd
.........................d...d...d...d
.............d
............tt

...........................fAA

.AAAA
── legend ──
.  default
A  reverse bold -- a chosen day
d  dim -- `▾`, a weekday, a step, the note, a day outside the limits, disabled
f  bold -- the edges and value of the field with focus, the cursor
t  underline -- today
```

## Key table

| Key                                 | Precondition         | Effect                                                                                   | Consumed |
| ----------------------------------- | -------------------- | ---------------------------------------------------------------------------------------- | -------- |
| Enter, Space, ↓                     | focused, closed      | shows the calendar; sends `toggle`                                                       | yes      |
| Tab, Shift-Tab                      | closed               | none; focus moves to the next or previous view                                           | no       |
| any other key                       | closed               | none                                                                                     | no       |
| Enter, Space                        | calendar up, a day   | sends `change`, then `toggle`; the calendar closes                                       | yes      |
| Enter, Space                        | calendar up, a range | the first press sets the first day; the second sends `change`, then `toggle`, and closes | yes      |
| arrows, Home, End, PageUp, PageDown | calendar up          | as in [CalendarView](calendar.md#key-table)                                              | yes      |
| Escape                              | calendar up          | closes it and forgets a first day; sends `toggle`                                        | yes      |
| any other key                       | calendar up          | none; it stays up                                                                        | yes      |

## Mouse table

| Event                | Region                             | Precondition          | Effect                                               | Consumed |
| -------------------- | ---------------------------------- | --------------------- | ---------------------------------------------------- | -------- |
| click                | field, its whole width             | enabled               | moves focus and shows the calendar; sends `toggle`   | yes      |
| click                | the label of the `Field` around it | enabled               | the same as on the field                             | yes      |
| click                | field                              | disabled or read-only | none; the press falls through to the views behind    | no       |
| press, drag, release | a day                              | calendar up           | the cursor follows; the release picks, as Enter does | yes      |
| press                | a step, four cells                 | calendar up           | turns the page; sends `action`                       | yes      |
| press                | elsewhere in the layer             | calendar up           | none; it stays up                                    | yes      |
| press                | outside, the field included        | calendar up           | closes it; sends `toggle`; the press goes no further | yes      |
| wheel                | anywhere                           | calendar up           | none                                                 | yes      |

**Touch.** The field is a target 24 cells wide and one row tall. In the calendar a finger lands, slides to the right day and lifts; lifting off the weeks picks nothing. At 34 columns the layer leaves four columns of the page beside it and rows of it above the layer, so there is always somewhere to tap to close it.

## Events

| Event    | Payload                                                   | When                                                                   |
| -------- | --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `change` | `value`: a day, or both ends of the range, earlier first  | a day was picked, or the last day of a range                           |
| `toggle` | `collapsed`: `false` when it opens, `true` when it closes | a key, a press or a pick showed or closed the calendar; after `change` |
| `action` | `act: "month"`, `value`: the month now shown              | the page turned                                                        |

The kind shows and closes its calendar itself, so a program that ignores `toggle` has a field that works.

## Sizing

| Proposal                                | Result | Rule                                                     |
| --------------------------------------- | ------ | -------------------------------------------------------- |
| nil x nil                               | 24x1   | the same width empty or filled, so picking moves nothing |
| 80 x nil                                | 24x1   | never stretches                                          |
| nil x nil, `Dec 28, 2026 – Jan 3, 2027` | 30x1   | a longer range widens it                                 |
| 22 x nil                                | 22x1   | the value keeps its place; the blank before `▾` shrinks  |
| 16 x nil                                | 16x1   | the floor: a day is whole, a range is cut with `…`       |

The layer takes no part in the layout. It is 30 by 10, or 11 with a note, and needs a window at least 30 wide.

## Colour

| Part                 | At rest     | Focused              | Invalid                               | Disabled              | `NO_COLOR`                 |
| -------------------- | ----------- | -------------------- | ------------------------------------- | --------------------- | -------------------------- |
| Fill                 | `surface`   | none                 | `surface`; none when focused          | none                  | none                       |
| Edges                | blank       | `┃` in `focus`, bold | `│` in `error`; `┃` bold when focused | `[` `]` in `disabled` | `│`; `┃` bold; `[` `]` dim |
| Value                | `primary`   | `primary`, bold      | as without the error                  | `disabled`            | plain; bold; dim           |
| Placeholder, chevron | `secondary` | `secondary`          | `secondary`                           | `disabled`            | dim                        |
| Ring of the layer    | `border`    |                      |                                       |                       | plain                      |

The month in the layer takes the roles of [CalendarView](calendar.md#colour).

## Degradation

- **`NO_COLOR`.** The field shows its edges at rest. An invalid field looks like one at rest, so the mark and message of the `Field` around it carry the error.
- **ASCII.** Edges are `|`, bold when focused, and `[` `]` when disabled. The chevron is `v`, the ring `+`, `-` and `|`, and the dash of a range `-`.
- **Narrow.** The field shrinks to 16 columns. The layer keeps its 30 and moves left.

## Open questions

- **Where the calendar opens on a phone.** Proposed: beside its field at every width, so the eye stays on the row. The alternative at 40 columns and below puts it at the bottom of the window at the full width, near the thumb and always in one place, over whatever is there. (owner to weigh)

```text
beside the field                       at the bottom
Region       eu-west-1            ▾    Region       eu-west-1            ▾

Expires     ┃Oct 30, 2026         ▾┃   Expires     ┃Oct 30, 2026         ▾┃
          ╭────────────────────────────╮
Owner     │ October 2026         ◂   ▸ │ Owner        platform
          │ Mo  Tu  We  Th  Fr  Sa  Su │
Timeout   │              1   2   3   4 │ ╭──────────────────────────────────────╮
          │  5   6   7   8   9  10  11 │ │      October 2026         ◂   ▸      │
```

- **When the calendar closes.** Proposed: as soon as the day is picked, which is one press fewer in a form. The alternative leaves it up with the new day chosen until Escape or a press outside, so a wrong day is put right without opening it again. (owner to weigh)

```text
closes on the pick                     stays until closed
┃Oct 21, 2026         ▾┃               ┃Oct 21, 2026         ▾┃
                                       ╭────────────────────────────╮
Owner        platform                  │ 19  20 ❯21▌ 22  23  24  25 │
```
