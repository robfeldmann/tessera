---
kind: view
status: implemented
wire: calendar
swift: CalendarControl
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
- preset
- presets
- range
- today
- value
- variant
- weekStart
---

# CalendarControl

Picks one day, or the first and last of a span, on a month grid or on one week with named shortcuts beside it.

TSP reference: `elements/input.md#calendar`.

A program writes it as a [`DatePicker`](../../../Sources/TesseraWidgets/TesseraWidgets.docc/Extensions/DatePicker.md) with the style `.calendar`. The week form, its presets, `cursor` and `weekStart` are not in the public API.

It suits a screen that is about dates, such as a filter or a schedule. Where a date is one answer among many in a form, a [`DateControl`](date.md) is the better choice: it is one row high until opened, and then shows this same month above the page.

## Anatomy

| Part       | Drawing                                                                          | Where                                               |
| ---------- | -------------------------------------------------------------------------------- | --------------------------------------------------- |
| Title      | `October 2026`, or the range in the week form; the years too when it crosses one | the first row, one cell in                          |
| Steps      | `◂` and `▸`, to the previous and next month                                      | the last two columns of the title's row             |
| Weekdays   | at most three cells each, from `weekStart`                                       | the second row                                      |
| Day        | four cells: a lead, two digits, a trail                                          | six weeks always, one row each, so nothing moves    |
| Note       | one line in `secondary`                                                          | under the weeks, wrapped                            |
| Presets    | one to a row                                                                     | the week form: beside the strip, or above it        |
| Week strip | a title, the weekdays and seven days                                             | the week form; it ends on the last day of the value |

What a day is shows in its lead and trail as well as in its colour:

| A day is            | Lead and trail | Digits                                       |
| ------------------- | -------------- | -------------------------------------------- |
| plain               | `21`           | `primary`                                    |
| chosen              | `▐21▌`         | `solid(accent)`                              |
| the ends of a range | `▐12` … `16▌`  | `solid(accent)`                              |
| inside a range      | `13`           | on `faint(accent)`, which runs without a gap |
| today               | `(30)`         | underlined                                   |
| under the cursor    | `❯21`          | `focus`, bold                                |
| marked              | `8•`, `14⚠`    | the mark's own colour, on the trail          |
| outside the limits  | `28`           | `disabled`                                   |

- **What wins.** On the lead the cursor comes first, then the cap. On the trail a mark comes first, then the cap. The parens of today come last and draw as a pair or not at all: under the cursor, at an end of the value and beside a mark, today has none, and its underline says which day it is. The digits keep their style in every case, so a chosen day with a mark is still solid and today is still underlined.
- **Marks.** A mark without a tone is `•` in `accent`. One with a tone is the tone's own mark: `ℹ`, `✔`, `⚠` or `✘`.
- **The words are the program's.** The names of months and weekdays, the order of a title, and the day a week starts on without a `weekStart` come from `Wording.dates`, in English until the program sets them. The `TesseraLocales` product fills them for a `Locale`. What the calendar counts stays the same: the Gregorian calendar in the digits 0 to 9, from left to right.
- **A weekday's heading** is its very short name, cut to three cells so that a blank keeps it from the next one. Where two of those seven would read alike, as in Portuguese (`S T Q Q S S D`), the headings are the short names, without a beginning all seven share and cut to three cells: `seg ter qua qui sex sáb dom`. Names that come out of the cut alike end with the first character that tells them apart: Thursday and Friday in Urdu, `جمعرات` and `جمعہ`, are `جمر` and `جمہ`. A cut falls between whole characters, so a wide one that does not fit is left out. In a few languages, such as Swahili, two headings still repeat; the program sets others.
- **A long title never moves the days.** Over a month it has the 19 cells before the steps: a whole name that does not fit gives way to the short one, and a title still too wide is cut in the middle, `2026 оной…гаар һара`, so that the year stays on either end. Over a week it has 27 cells and is cut the same way: `28. Dez. 2026… 3. Jan. 2027`.
- **Any day can head the first column.** A Tern host knows only Monday and Sunday; it is sent `sun` for a Sunday and `mon` for every other day, and draws its own names.
- **Weekends** draw as other days. A quieter weekend would look like a day that cannot be picked.
- **Other months.** Days before the first and after the last are blank.
- **A range with one end** draws it as a single chosen day. The next pick is its other end, unless the limits exclude that day.
- **Steps.** A step is `disabled` when `min` and `max` leave no day to pick anywhere that way, in the month it leads to or past it.
- **Turning the page moves the cursor** to the same day of the new month, or to its last day when it has no such day: from October 31 to November 30. The limits then clamp it. It does so for a step, a key and a month the program sets, so the cursor is always in the month shown.
- **The cursor follows the value.** When the program changes `value`, the cursor stays if it is on one of its ends, else goes to the last end in the month shown. A value with no end there turns the page to its last one, unless the program sets `month`. A value the calendar sent, coming back, moves neither the cursor, the page nor a first end. The calendar remembers the last eight values it sent and has had no answer to, so a late answer does not undo the person's next step. A value it sent that the program refused, and sets on its own later, counts as that answer.
- **Hover.** The day under the pointer, and a preset's row, take the `hover` fill; without colour the day's digits or the preset's label are underlined. A chosen day, a day inside a range and the active preset keep their own fill and take no hover look, as a selected row takes none, and nor does a day outside the limits. A step is only a glyph, so it looks the same under the pointer, as such a [Button](button.md) does. While a press is held, nothing outside the calendar that holds it is hovered. A read-only calendar lights nothing and asks the terminal for no movements. (owner to weigh)
- **A week with no day.** A week given only a `month` or limits stays blank until a day arrives. A week shows the seven days around its cursor; when its value lies outside the limits, none of them may be allowed, and there is nothing to pick.
- **Disabled.** A `DatePicker` in this style that is disabled draws every day and both steps as those outside the limits and keeps the value's fill, with its reason in italics under the note. A host is sent a calendar without a `change` handler.
- **Off.** The kind itself has no disabled prop: `min` and `max` close days one by one, and a calendar with no `change` handler is read-only and takes no focus. A read-only calendar draws the ring only where the program passes `cursor`, and draws it without focus. A program closes only the days before `min` and after `max`; it cannot close single days in between, such as holidays.

## State model

| State                                | Owner   | Type                                       | Reset or clamp rule                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ------------------------------------ | ------- | ------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| value                                | program | a day, or a range whose ends may be absent | moves only when the program answers `change`                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| month shown                          | view    | year and month                             | `month` when the program sets it and each time that changes. Else, when the calendar first shows, the month of the value's last day, also when that lies outside the limits, else of `cursor`, else of today, both moved inside the limits first, else that of `min`, else of `max`; with none of them, chosen when one arrives. A [date](date.md) field chooses the same way each time it opens, but moves the value inside the limits too, and does not open with none of them |
| today                                | program | a day                                      | read on every draw; without one no day is today                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| limits, marks, note, presets, preset | program | optional                                   | read on every draw                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| cursor                               | view    | a day                                      | the value's last day, else today, else the 1st; `cursor` wins when it changes; follows the month shown and a new value; clamped to the limits where the month shown has a day there, on a week's strip too, and moved by a key to the nearest day inside them; drawn only while focused, or, read-only, only where the program passes it                                                                                                                                         |
| first end                            | view    | a day or none                              | set by the first pick of a range; cleared by the second, by Escape, when focus leaves, when the program changes `value` on its own account, and when the limits exclude it                                                                                                                                                                                                                                                                                                       |
| focused                              | library | `Bool`                                     | one stop for Tab                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |

## States

### default

A range at rest, and beside it a single day with limits, marks and a note, which has the focus.

```wireframe 80x9 id=default-80
 October 2026         ◂   ▸      October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo  Tu  We  Th  Fr  Sa
              1   2   3   4                       1   2   3
  5   6   7   8   9  10  11       4   5   6   7   8•  9  10
▐12  13  14  15  16▌ 17  18      11  12  13  14⚠ 15  16  17
 19  20  21  22  23  24  25      18  19  20 ❯21▌ 22  23  24
 26  27  28  29 (30) 31          25  26  27  28  29  30  31

                                 Builds run Mon–Wed · 3 queued
```

```text
Callouts (80x9, 0-based):
1. r0 c1-c12  Title -- `primary`, bold
2. r0 c20-c27  Steps -- `◂` and `▸`, `secondary`; each takes a press on four cells
3. r1 c0-c27  Weekdays -- `secondary`
4. r4 c0-c19  Range -- both ends are `solid(accent)` with a cap outside; the days between are `faint(accent)`
5. r6 c16-c19  Today -- `(30)`, underlined
6. r0-r8 c32-c79  Second calendar -- limits, marks, a note and the focus
7. r0 c52-c59  Steps -- `disabled`: no allowed day before October 6 or after October 27
8. r2 c48-c59  Outside the limits -- `disabled`
9. r3 c51  Plain mark -- `•` in `accent`, on the cell after its day
10. r4 c47  Warning mark -- the tone's own mark
11. r5 c44-c47  Chosen, under the cursor -- `❯` in `focus` takes the left cap's place
12. r8 c33-c61  Note -- `secondary`; one cell past the days here, so it needs a width of 30
```

```text
── chars ──
 October 2026         ◂   ▸      October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo  Tu  We  Th  Fr  Sa
              1   2   3   4                       1   2   3
  5   6   7   8   9  10  11       4   5   6   7   8•  9  10
▐12  13  14  15  16▌ 17  18      11  12  13  14⚠ 15  16  17
 19  20  21  22  23  24  25      18  19  20 ❯21▌ 22  23  24
 26  27  28  29 (30) 31          25  26  27  28  29  30  31

                                 Builds run Mon–Wed · 3 queued
── style ──
.PPPPPPP.PPPP.........d...d......PPPPPPP.PPPP.........x...x
.dd..dd..dd..dd..dd..dd..dd......dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p.......................x...x...x
..p...p...p...p...p..pp..pp.......x...x...p...p...pa..p..pp
cAArrrrrrrrrrrrrrAAc.pp..pp......pp..pp..pp..ppw.pp..pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp..pp.fAAc.pp..pp..pp
.pp..pp..pp..pp.pttp.pp..........pp..pp..pp..xx..xx..xx..xx

.................................dddddd.ddd.ddddddd.d.d.dddddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
f  fg=focus bold -- the cursor
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
w  fg=warning -- a warning mark
x  fg=disabled -- a day outside the limits, a step to no allowed day
```

```wireframe 40x9 id=default-40
 October 2026         ◂   ▸      October
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo
              1   2   3   4
  5   6   7   8   9  10  11       4   5
▐12  13  14  15  16▌ 17  18      11  12
 19  20  21  22  23  24  25      18  19
 26  27  28  29 (30) 31          25  26

                                 Builds
```

```text
Callouts (40x9, 0-based):
1. r0 c1-c12  Title -- `primary`, bold
2. r0 c20-c27  Steps -- `◂` and `▸`, `secondary`; each takes a press on four cells
3. r1 c0-c27  Weekdays -- `secondary`
4. r4 c0-c19  Range -- both ends are `solid(accent)` with a cap outside; the days between are `faint(accent)`
5. r6 c16-c19  Today -- `(30)`, underlined
6. r0-r8 c32-c39  Second calendar -- cut at the edge: a program stacks two calendars below 60 columns
```

```text
── chars ──
 October 2026         ◂   ▸      October
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo
              1   2   3   4
  5   6   7   8   9  10  11       4   5
▐12  13  14  15  16▌ 17  18      11  12
 19  20  21  22  23  24  25      18  19
 26  27  28  29 (30) 31          25  26

                                 Builds
── style ──
.PPPPPPP.PPPP.........d...d......PPPPPPP
.dd..dd..dd..dd..dd..dd..dd......dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp.......x...x
cAArrrrrrrrrrrrrrAAc.pp..pp......pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp
.pp..pp..pp..pp.pttp.pp..........pp..pp

.................................dddddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
x  fg=disabled -- a day outside the limits, a step to no allowed day
```

### default-step-1

The program turned the first calendar to November and moved the second one's day. Neither has focus.

```wireframe 80x9 id=default-step-1-80
 November 2026        ◂   ▸      October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo  Tu  We  Th  Fr  Sa
                          1                       1   2   3
▐ 2   3   4   5   6▌  7   8       4   5   6   7   8•  9  10
  9  10  11  12  13  14  15      11  12  13  14⚠ 15  16  17
 16  17  18  19  20  21  22      18  19  20  21 ▐22▌ 23  24
 23  24  25  26  27  28  29      25  26  27  28  29  30  31
 30
                                 Builds run Mon–Wed · 3 queued
```

```text
Callouts (80x9, 0-based):
1. r3 c0-c19  Range -- November 2 to 6
2. r0 c1-c13  Title -- the program moved the month
3. r5 c48-c51  Chosen -- October 22; no cursor, since the calendar is at rest
```

```text
── chars ──
 November 2026        ◂   ▸      October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo  Tu  We  Th  Fr  Sa
                          1                       1   2   3
▐ 2   3   4   5   6▌  7   8       4   5   6   7   8•  9  10
  9  10  11  12  13  14  15      11  12  13  14⚠ 15  16  17
 16  17  18  19  20  21  22      18  19  20  21 ▐22▌ 23  24
 23  24  25  26  27  28  29      25  26  27  28  29  30  31
 30
                                 Builds run Mon–Wed · 3 queued
── style ──
.PPPPPPPP.PPPP........d...d......PPPPPPP.PPPP.........x...x
.dd..dd..dd..dd..dd..dd..dd......dd..dd..dd..dd..dd..dd..dd
..........................p.......................x...x...x
cAArrrrrrrrrrrrrrAAc..p...p.......x...x...p...p...pa..p..pp
..p..pp..pp..pp..pp..pp..pp......pp..pp..pp..ppw.pp..pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp..pp..pp.cAAc.pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp..pp..xx..xx..xx..xx
.pp
.................................dddddd.ddd.ddddddd.d.d.dddddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
w  fg=warning -- a warning mark
x  fg=disabled -- a day outside the limits, a step to no allowed day
```

```wireframe 40x9 id=default-step-1-40
 November 2026        ◂   ▸      October
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo
                          1
▐ 2   3   4   5   6▌  7   8       4   5
  9  10  11  12  13  14  15      11  12
 16  17  18  19  20  21  22      18  19
 23  24  25  26  27  28  29      25  26
 30
                                 Builds
```

```text
Callouts (40x9, 0-based):
1. r3 c0-c19  Range -- November 2 to 6
2. r0 c1-c13  Title -- the program moved the month
3. r0-r8 c32-c39  Second calendar -- cut at the edge
```

```text
── chars ──
 November 2026        ◂   ▸      October
 Mo  Tu  We  Th  Fr  Sa  Su      Su  Mo
                          1
▐ 2   3   4   5   6▌  7   8       4   5
  9  10  11  12  13  14  15      11  12
 16  17  18  19  20  21  22      18  19
 23  24  25  26  27  28  29      25  26
 30
                                 Builds
── style ──
.PPPPPPPP.PPPP........d...d......PPPPPPP
.dd..dd..dd..dd..dd..dd..dd......dd..dd
..........................p
cAArrrrrrrrrrrrrrAAc..p...p.......x...x
..p..pp..pp..pp..pp..pp..pp......pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp
.pp..pp..pp..pp..pp..pp..pp......pp..pp
.pp
.................................dddddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
x  fg=disabled -- a day outside the limits, a step to no allowed day
```

### week

A range still waiting for its last day, the presets with their strip, and a strip alone.

```wireframe 80x18 id=week-80
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12▌ 13  14  15  16  17  18
 19✔ 20  21  22  23  24  25
 26  27  28  29  30  31


 Today          Oct 24 – 30
 Yesterday      Sa  Su  Mo  Tu  We  Th  Fr
▌Past week     ▐24  25  26  27  28  29  30▌
 Past month     7 days · 1,052 jobs
 Custom…

 Oct 27
 We  Th  Fr  Sa  Su  Mo  Tu
 21  22  23  24  25  26 ▐27▌
```

```text
Callouts (80x18, 0-based):
1. r4 c0-c3  Waiting -- a range with one end draws it as a single day; it is today too, so it is underlined
2. r5 c3  Success mark -- the tone's own mark
3. r9-r13 c0-c11  Presets -- one to a row; the active one has the bar and the fill of a list's selection
4. r9 c16-c26  Title -- the range
5. r10-r11 c15-c42  Strip -- the week that closes on the range's last day
6. r12 c16-c34  Note -- `secondary`
7. r15-r17 c0-c27  Without presets -- the strip alone, ending on the chosen day
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12▌ 13  14  15  16  17  18
 19✔ 20  21  22  23  24  25
 26  27  28  29  30  31


 Today          Oct 24 – 30
 Yesterday      Sa  Su  Mo  Tu  We  Th  Fr
▌Past week     ▐24  25  26  27  28  29  30▌
 Past month     7 days · 1,052 jobs
 Custom…

 Oct 27
 We  Th  Fr  Sa  Su  Mo  Tu
 21  22  23  24  25  26 ▐27▌
── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
cUUc.pp..pp..pp..pp..pp..pp
.ppg.pp..pp..pp..pp..pp..pp
.pp..pp..pp..pp..pp..pp


.ppppp..........PPP.PP.P.PP
.ppppppppp......dd..dd..dd..dd..dd..dd..dd
jnnnnnnnnnnn...cAArrrrrrrrrrrrrrrrrrrrrrAAc
.pppp.ppppp.....d.dddd.d.ddddd.dddd
.ppppppp

.PPP.PP
.dd..dd..dd..dd..dd..dd..dd
.pp..pp..pp..pp..pp..pp.cAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
g  fg=success -- a success mark
j  fg=secondary bg=selection.inactive -- its bar at rest
n  fg=primary bg=selection.inactive -- the active preset while the calendar is at rest
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
U  fg=contrast bg=accent bold underline -- a chosen day that is today
```

```wireframe 40x23 id=week-40
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12▌ 13  14  15  16  17  18
 19✔ 20  21  22  23  24  25
 26  27  28  29  30  31


 Today
 Yesterday
▌Past week
 Past month
 Custom…

 Oct 24 – 30
 Sa  Su  Mo  Tu  We  Th  Fr
▐24  25  26  27  28  29  30▌
 7 days · 1,052 jobs

 Oct 27
 We  Th  Fr  Sa  Su  Mo  Tu
 21  22  23  24  25  26 ▐27▌
```

```text
Callouts (40x23, 0-based):
1. r4 c0-c3  Waiting -- a range with one end draws it as a single day; it is today too, so it is underlined
2. r5 c3  Success mark -- the tone's own mark
3. r9-r13 c0-c11  Presets -- one to a row; the active one has the bar and the fill of a list's selection
4. r15 c1-c11  Title -- the range
5. r16-r17 c0-c27  Strip -- the week that closes on the range's last day
6. r18 c1-c19  Note -- `secondary`
7. r20-r22 c0-c27  Without presets -- the strip alone, ending on the chosen day
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12▌ 13  14  15  16  17  18
 19✔ 20  21  22  23  24  25
 26  27  28  29  30  31


 Today
 Yesterday
▌Past week
 Past month
 Custom…

 Oct 24 – 30
 Sa  Su  Mo  Tu  We  Th  Fr
▐24  25  26  27  28  29  30▌
 7 days · 1,052 jobs

 Oct 27
 We  Th  Fr  Sa  Su  Mo  Tu
 21  22  23  24  25  26 ▐27▌
── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
cUUc.pp..pp..pp..pp..pp..pp
.ppg.pp..pp..pp..pp..pp..pp
.pp..pp..pp..pp..pp..pp


.ppppp
.ppppppppp
jnnnnnnnnnnn
.pppp.ppppp
.ppppppp

.PPP.PP.P.PP
.dd..dd..dd..dd..dd..dd..dd
cAArrrrrrrrrrrrrrrrrrrrrrAAc
.d.dddd.d.ddddd.dddd

.PPP.PP
.dd..dd..dd..dd..dd..dd..dd
.pp..pp..pp..pp..pp..pp.cAAc
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
g  fg=success -- a success mark
j  fg=secondary bg=selection.inactive -- its bar at rest
n  fg=primary bg=selection.inactive -- the active preset while the calendar is at rest
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
U  fg=contrast bg=accent bold underline -- a chosen day that is today
```

### preview

```wireframe 80x23 id=preview-80
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20  21  22  23  24  25
 26  27  28  29 (30) 31


 October 2026         ◂   ▸
 Su  Mo  Tu  We  Th  Fr  Sa
                  1   2   3
  4   5   6   7   8•  9  10
 11  12  13  14⚠ 15  16  17
 18  19  20 ▐21▌ 22  23  24
 25  26  27  28  29 (30) 31

 3 pickups booked, Tue to Thursday

 Today            Oct 24 – 30
▌Last 7 days      Sa  Su  Mo  Tu  We  Th  Fr
 Last 30 days    ▐24  25  26  27  28  29  30▌
                  7 days · 1,284 jobs
```

```text
Callouts (80x23, 0-based):
1. r0-r7 c0-c27  A range -- October 12 to 16
2. r9-r17 c0-c33  A day -- limits, marks and a note; today is outside the limits
3. r19-r22 c0-c44  A week -- three presets and the strip; today is the range's last day
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20  21  22  23  24  25
 26  27  28  29 (30) 31


 October 2026         ◂   ▸
 Su  Mo  Tu  We  Th  Fr  Sa
                  1   2   3
  4   5   6   7   8•  9  10
 11  12  13  14⚠ 15  16  17
 18  19  20 ▐21▌ 22  23  24
 25  26  27  28  29 (30) 31

 3 pickups booked, Tue to Thursday

 Today            Oct 24 – 30
▌Last 7 days      Sa  Su  Mo  Tu  We  Th  Fr
 Last 30 days    ▐24  25  26  27  28  29  30▌
                  7 days · 1,284 jobs
── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
cAArrrrrrrrrrrrrrAAc.pp..pp
.pp..pp..pp..pp..pp..pp..pp
.pp..pp..pp..pp.pttp.pp


.PPPPPPP.PPPP.........x...x
.dd..dd..dd..dd..dd..dd..dd
..................x...x...x
..x...x...p...p...pa..p..pp
.pp..pp..pp..ppw.pp..pp..pp
.pp..pp..pp.cAAc.pp..pp..pp
.pp..pp..pp..xx..xx.xzzx.xx

.d.ddddddd.ddddddd.ddd.dd.dddddddd

.ppppp............PPP.PP.P.PP
jnnnnnnnnnnnnn....dd..dd..dd..dd..dd..dd..dd
.pppp.pp.pppp....cAArrrrrrrrrrrrrrrrrrrrrrUUc
..................d.dddd.d.ddddd.dddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
j  fg=secondary bg=selection.inactive -- its bar at rest
n  fg=primary bg=selection.inactive -- the active preset while the calendar is at rest
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
U  fg=contrast bg=accent bold underline -- a chosen day that is today
w  fg=warning -- a warning mark
x  fg=disabled -- a day outside the limits, a step to no allowed day
z  fg=disabled underline -- today, outside the limits
```

```wireframe 40x27 id=preview-40
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20  21  22  23  24  25
 26  27  28  29 (30) 31


 October 2026         ◂   ▸
 Su  Mo  Tu  We  Th  Fr  Sa
                  1   2   3
  4   5   6   7   8•  9  10
 11  12  13  14⚠ 15  16  17
 18  19  20 ▐21▌ 22  23  24
 25  26  27  28  29 (30) 31

 3 pickups booked, Tue to Thursday

 Today
▌Last 7 days
 Last 30 days

 Oct 24 – 30
 Sa  Su  Mo  Tu  We  Th  Fr
▐24  25  26  27  28  29  30▌
 7 days · 1,284 jobs
```

```text
Callouts (40x27, 0-based):
1. r0-r7 c0-c27  A range -- October 12 to 16
2. r9-r17 c0-c33  A day -- limits, marks and a note; today is outside the limits
3. r19-r26 c0-c39  A week -- three presets and the strip; today is the range's last day
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20  21  22  23  24  25
 26  27  28  29 (30) 31


 October 2026         ◂   ▸
 Su  Mo  Tu  We  Th  Fr  Sa
                  1   2   3
  4   5   6   7   8•  9  10
 11  12  13  14⚠ 15  16  17
 18  19  20 ▐21▌ 22  23  24
 25  26  27  28  29 (30) 31

 3 pickups booked, Tue to Thursday

 Today
▌Last 7 days
 Last 30 days

 Oct 24 – 30
 Sa  Su  Mo  Tu  We  Th  Fr
▐24  25  26  27  28  29  30▌
 7 days · 1,284 jobs
── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
cAArrrrrrrrrrrrrrAAc.pp..pp
.pp..pp..pp..pp..pp..pp..pp
.pp..pp..pp..pp.pttp.pp


.PPPPPPP.PPPP.........x...x
.dd..dd..dd..dd..dd..dd..dd
..................x...x...x
..x...x...p...p...pa..p..pp
.pp..pp..pp..ppw.pp..pp..pp
.pp..pp..pp.cAAc.pp..pp..pp
.pp..pp..pp..xx..xx.xzzx.xx

.d.ddddddd.ddddddd.ddd.dd.dddddddd

.ppppp
jnnnnnnnnnnnnn
.pppp.pp.pppp

.PPP.PP.P.PP
.dd..dd..dd..dd..dd..dd..dd
cAArrrrrrrrrrrrrrrrrrrrrrUUc
.d.dddd.d.ddddd.dddd
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
j  fg=secondary bg=selection.inactive -- its bar at rest
n  fg=primary bg=selection.inactive -- the active preset while the calendar is at rest
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
U  fg=contrast bg=accent bold underline -- a chosen day that is today
w  fg=warning -- a warning mark
x  fg=disabled -- a day outside the limits, a step to no allowed day
z  fg=disabled underline -- today, outside the limits
```

### focused

The cursor has moved off the range; the range stays until a day is picked.

```wireframe 28x8 id=focused-28
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20 ❯21  22  23  24  25
 26  27  28  29 (30) 31

```

```text
Callouts (28x8, 0-based):
1. r5 c8-c11  Cursor -- `❯` and the day in `focus`, bold
2. r4 c0-c19  Range -- unchanged until a day is picked
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
▐12  13  14  15  16▌ 17  18
 19  20 ❯21  22  23  24  25
 26  27  28  29 (30) 31

── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
cAArrrrrrrrrrrrrrAAc.pp..pp
.pp..pp.fff..pp..pp..pp..pp
.pp..pp..pp..pp.pttp.pp

── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
f  fg=focus bold -- the cursor
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
```

```wireframe 80x5 id=focused-week-80
 Today          Oct 24 – 30
 Yesterday      Sa  Su  Mo  Tu  We  Th  Fr
▌Past week     ▐24  25  26  27  28  29 ❯30▌
 Past month     7 days · 1,052 jobs
 Custom…
```

```text
Callouts (80x5, 0-based):
1. r2 c0-c11  Active preset -- the bar turns `accent` and the fill is the focused one
2. r2 c39-c42  Cursor -- takes the lead cell of its day
```

```text
── chars ──
 Today          Oct 24 – 30
 Yesterday      Sa  Su  Mo  Tu  We  Th  Fr
▌Past week     ▐24  25  26  27  28  29 ❯30▌
 Past month     7 days · 1,052 jobs
 Custom…
── style ──
.ppppp..........PPP.PP.P.PP
.ppppppppp......dd..dd..dd..dd..dd..dd..dd
bSSSSSSSSSSS...cAArrrrrrrrrrrrrrrrrrrrrhAAc
.pppp.ppppp.....d.dddd.d.ddddd.dddd
.ppppppp
── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
b  fg=accent bg=selection.fill -- its bar
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
h  fg=focus bg=faint(accent) bold -- the cursor inside a range
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
S  fg=primary bg=selection.fill -- the active preset
```

### Picking a range

The first end is picked and the cursor is on its way to the second.

```wireframe 28x8 id=picking-28
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
 12  13  14  15  16  17  18
 19 ▐20  21  22  23  24  25
 26  27  28 ❯29 (30) 31

```

```text
Callouts (28x8, 0-based):
1. r5 c4-c7  First end -- picked with Enter, `solid(accent)`
2. r5-r6 c8-c27  Band -- runs from the first end to the cursor, over the end of the week
3. r6 c12-c15  Cursor -- Enter here sends `change` with October 20 and 29
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
 12  13  14  15  16  17  18
 19 ▐20  21  22  23  24  25
 26  27  28 ❯29 (30) 31

── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
.pp..pp..pp..pp..pp..pp..pp
.pp.cAArrrrrrrrrrrrrrrrrrrrr
rrrrrrrrrrrrhhhrpttp.pp

── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
h  fg=focus bg=faint(accent) bold -- the cursor inside a range
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
```

### narrow

28 columns hold a month. The page around it needs at least that.

```wireframe 28x8 id=narrow-28
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
 12  13  14  15  16  17  18
 19  20 ▐21▌ 22  23  24  25
 26  27  28  29 (30) 31

```

```text
Callouts (28x8, 0-based):
1. r0 c1-c12  Title -- `primary`, bold
2. r0 c20-c27  Steps -- `◂` and `▸`, `secondary`; each takes a press on four cells
3. r1 c0-c27  Weekdays -- `secondary`
4. r5 c8-c11  Chosen -- one day
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8   9  10  11
 12  13  14  15  16  17  18
 19  20 ▐21▌ 22  23  24  25
 26  27  28  29 (30) 31

── style ──
.PPPPPPP.PPPP.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............p...p...p...p
..p...p...p...p...p..pp..pp
.pp..pp..pp..pp..pp..pp..pp
.pp..pp.cAAc.pp..pp..pp..pp
.pp..pp..pp..pp.pttp.pp

── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
t  fg=primary underline -- today
```

### ASCII

```wireframe 28x8 id=ascii-28
 October 2026         <   >
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8*  9  10  11
[12  13  14! 15  16] 17  18
 19  20 >21  22  23  24  25
 26  27  28  29 (30) 31

```

```text
Callouts (28x8, 0-based):
1. r0 c20-c27  Steps -- `<` and `>`
2. r3 c15  Marks -- `*` plain, `!` warning, `+` success, `x` error, `i` info
3. r4 c0-c19  Range -- `[` and `]` outside its ends, the fill between
4. r5 c8-c11  Cursor -- `>`
5. r6 c16-c19  Today -- `(30)`
```

```text
── chars ──
 October 2026         <   >
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8*  9  10  11
[12  13  14! 15  16] 17  18
 19  20 >21  22  23  24  25
 26  27  28  29 (30) 31

── style ──
.PPPPPPP.PPPP.........x...d
.dd..dd..dd..dd..dd..dd..dd
..............x...x...x...x
..x...p...p...pa..p..pp..pp
cAArrrrrrrrWrrrrrAAc.pp..pp
.pp..pp.fff..pp..pp..pp..pp
.pp..pp..pp..pp.pttp.pp

── legend ──
.  default
A  fg=contrast bg=accent bold -- a chosen day, `solid(accent)`
a  fg=accent -- a plain mark
c  fg=accent -- caps of a chosen day
d  fg=secondary -- a weekday, a step, the note
f  fg=focus bold -- the cursor
P  fg=primary bold -- the title
p  fg=primary -- a day, a preset
r  fg=accent bg=faint(accent) -- the days inside a range
t  fg=primary underline -- today
W  fg=warning bg=faint(accent) -- a warning mark inside a range
x  fg=disabled -- a day outside the limits, a step to no allowed day
```

### No colour

```wireframe 28x8 id=no-colour-28
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8•  9  10  11
▐12  13  14⚠ 15  16▌ 17  18
 19  20 ❯21  22  23  24  25
 26  27  28  29 (30) 31

```

```text
Callouts (28x8, 0-based):
1. r2 c16-c27  Outside the limits -- dim
2. r4 c0-c19  Range -- the ends are reversed and bold, the days between reversed
3. r5 c8-c11  Cursor -- `❯` and bold
4. r6 c16-c19  Today -- `(30)` and underlined
```

```text
── chars ──
 October 2026         ◂   ▸
 Mo  Tu  We  Th  Fr  Sa  Su
              1   2   3   4
  5   6   7   8•  9  10  11
▐12  13  14⚠ 15  16▌ 17  18
 19  20 ❯21  22  23  24  25
 26  27  28  29 (30) 31

── style ──
.fffffff.ffff.........d...d
.dd..dd..dd..dd..dd..dd..dd
..............d...d...d...d
..d
.AArrrrrrrrrrrrrrAA
........fff
.................tt

── legend ──
.  default
A  reverse bold -- a chosen day
d  dim -- a weekday, a step, the note, a day outside the limits
f  bold -- the cursor
r  reverse -- the days inside a range, the active preset
t  underline -- today
```

## Key table

| Key              | Precondition              | Effect                                                                                                   | Consumed |
| ---------------- | ------------------------- | -------------------------------------------------------------------------------------------------------- | -------- |
| ← →              | focused                   | moves the cursor a day; past the end of a month it turns the page and sends `action`                     | yes      |
| ↑ ↓              | focused, month            | moves the cursor a week, turning the page the same way                                                   | yes      |
| ↑ ↓              | focused, week, presets    | the previous or next preset; sends `select`                                                              | yes      |
| PageUp, PageDown | focused, month            | turns the page, the cursor with it, to the same day or the month's last day; sends `action`              | yes      |
| Home, End        | focused                   | moves the cursor to the first or last day of its week                                                    | yes      |
| t                | focused, a today to go to | moves the cursor to today, turning the page as an arrow does; in the week form only a today on the strip | yes      |
| Enter, Space     | focused, a day            | picks the day under the cursor; sends `change`                                                           | yes      |
| Enter, Space     | focused, a range          | the first press sets the first end, the second sends `change` with both in order                         | yes      |
| Escape           | focused, a first end set  | forgets it; the range of the program draws again                                                         | yes      |
| Escape           | focused, no first end     | none                                                                                                     | no       |
| Tab, Shift-Tab   | always                    | none; focus moves to the next or previous view                                                           | no       |
| any other key    | always                    | none                                                                                                     | no       |

The legend lists `t` at priority 510, so it is the first of the calendar's keys to go where room is short.

`h` `j` `k` `l` are ← ↓ ↑ →, and `g` and `G` are Home and End, wherever those are listed here. An arrow at a limit stops there and is still consumed. In the week form ← and → stay inside the strip.

## Mouse table

| Event   | Region                                                    | Precondition        | Effect                                                                        | Consumed |
| ------- | --------------------------------------------------------- | ------------------- | ----------------------------------------------------------------------------- | -------- |
| press   | a day, four cells                                         | inside the limits   | moves focus; the cursor goes to that day                                      | yes      |
| drag    | the weeks                                                 | pressed on a day    | the cursor follows the pointer                                                | yes      |
| release | a day                                                     | pressed on a day    | picks the day under the pointer, as Enter does                                | yes      |
| release | off the weeks                                             | pressed on a day    | none; the cursor stays where it was last                                      | yes      |
| press   | a day                                                     | outside the limits  | moves focus; nothing else                                                     | yes      |
| press   | a step, four cells                                        | the step is enabled | turns the page, the cursor with it, as PageUp and PageDown do; sends `action` | yes      |
| press   | a preset's row                                            | always              | moves focus; sends `select`                                                   | yes      |
| press   | title, weekdays, note, the label of the `Field` around it | any                 | moves focus                                                                   | yes      |
| move    | a day inside the limits, a preset's row                   | not read-only       | the hover look                                                                | no       |

The wheel is left to the page the calendar stands on.

**Touch.** A day is four cells by one, which a finger misses by a row now and then. So a press picks nothing yet: it shows the cursor, sliding moves it, and lifting the finger picks. Sliding off the weeks before lifting picks nothing. The steps take a press on four cells by one and undo each other, so they act at once.

## Events

| Event    | Payload                                                  | When                                            |
| -------- | -------------------------------------------------------- | ----------------------------------------------- |
| `change` | `value`: a day, or both ends of the range, earlier first | a day was picked, or the second end of a range  |
| `select` | `item`: the preset                                       | another preset was chosen                       |
| `action` | `act: "month"`, `value`: the month now shown             | the page turned, by a step, a key or the cursor |

The first end of a range is not an event. A program that ignores `action` still sees the page turn; setting `month` in answer to it is harmless.

## Sizing

| Proposal                        | Result | Rule                                                       |
| ------------------------------- | ------ | ---------------------------------------------------------- |
| nil x nil, a month              | 28x8   | seven days of four cells; a title, the weekdays, six weeks |
| 80 x nil, a month               | 28x8   | never stretches                                            |
| nil x nil, a month and a note   | 28x9   | a longer note widens the calendar where there is room      |
| 28 x nil, a note of 29 cells    | 28x10  | the note wraps                                             |
| nil x nil, a week, no presets   | 28x3   | a title, the weekdays, the strip; a note adds a row        |
| nil x nil, a week, five presets | 43x5   | presets, three blank cells, the strip                      |
| 40 x nil, a week, five presets  | 28x10  | the strip goes under the presets, one row apart            |
| 20 x nil                        | 28x8   | the floor; cut at the edge                                 |

Two calendars side by side need 60 columns. Below that a program stacks them.

## Colour

| Part                  | Role                                                                   | `NO_COLOR`            |
| --------------------- | ---------------------------------------------------------------------- | --------------------- |
| Title                 | `primary`, bold                                                        | bold                  |
| Weekdays, note, steps | `secondary`                                                            | dim                   |
| Day                   | `primary`                                                              | plain                 |
| Outside the limits    | `disabled`                                                             | dim                   |
| Chosen, range end     | `solid(accent)`, bold; caps in `accent`                                | reverse, bold         |
| Inside a range        | `accent` on `faint(accent)`                                            | reverse               |
| Today                 | `primary`, underlined, in parens                                       | underlined, in parens |
| Cursor                | `focus`, bold, with `❯`                                                | bold, with `❯`        |
| Plain mark            | `accent`                                                               | plain                 |
| Mark with a tone      | the tone                                                               | the tone's glyph      |
| Active preset         | `selection.fill` and its bar in `accent`; `selection.inactive` at rest | reverse, with its bar |

## Degradation

- **`NO_COLOR`.** Caps, parens, `❯` and the marks carry every state; the ends of a range are bold against its days, and today keeps its underline where it has no parens.
- **ASCII.** The caps are `[` and `]`, the cursor `>`, the steps `<` and `>`. A mark has one cell, so it is `*` plain, `i` info, `+` success, `!` warning and `x` error. The bar of a preset is `|`.
- **Narrow.** The presets go above the strip. A month keeps its 28 columns.

## Open questions

- **When a press picks.** Proposed: on release, under the finger. The alternative picks on press, a little faster with a mouse, and a finger that lands a row off has already picked the wrong day. (owner to weigh)
- **The cursor and a value the program changes.** Proposed: the cursor goes to the value. The alternative leaves it on its day while a day of the value is on the page, so a program that redraws the value never moves a person's cursor. (owner to weigh)
- **Arrows on presets.** Proposed: ↑ and ↓ choose at once, as `[` and `]` on a [tab bar](tab-bar.md) do. The alternative moves a cursor and waits for Enter, which suits a program that runs a slow query for each choice. (owner to weigh)
