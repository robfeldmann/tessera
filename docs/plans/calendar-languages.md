---
type: plan
stage: proposed
created: 2026-12-27
order: 46
description: The calendar and the date field show months, days, and the first day of the week in the person's own language and region.
---

# The calendar speaks other languages

A program can show the calendar and the date field in its user's language: names of months and days, the written date, and the day a week starts on. Today all of it is English, and a week starts on Sunday or Monday only. The owner requires this before the first release anyone can depend on, because the names of the values involved become public with it.

## Steps

- [ ] A week starts on any of the seven days
- [ ] Owner: choose where the names come from, from the four ways below (5 minutes)
- [ ] Names, written dates, and titles come from the environment and no longer from the library's source
- [ ] Every name fits its column, in the 20 most spoken languages and the widest ones found
- [ ] A demo switches languages, and its scenarios play in five of them

## Done when

- No English month or weekday name is drawn unless the program or the person's language asks for English.
- A test holds that the seven weekday headings differ from each other in every language tested.
- The same words and date draw the same screen on macOS, Linux, and Windows.
- The library still reads no clock and no system setting while it draws.

## Not doing

- Right-to-left layout, calendars other than the Gregorian one, and digits other than 0 to 9.
- Decimal points and number suffixes: a [known issue](../known-issues.md) of its own, for after the first release.

## Approach

[Languages and regions for the calendar](../research/calendar-languages-and-regions.md) has the measurements. Words travel in the environment as the rest of the library's do, through `Wording`, so a program can replace any of them and a test can fix them.

A newcomer opens `Sources/TesseraWidgets/Input/{CalendarDay,CalendarDrawing,CalendarView,DateDrawing,DateView}.swift` and `Sources/TesseraCore/Environment/Wording.swift`.

The calendar and the date field become public only after this plan, so [the public views](public-views.md) waits for it with those two.

## Step notes

### A week starts on any of the seven days

`CalendarWeekStart` gains five days. Tern is sent `mon` or `sun` today; settle what it is sent for the others, and list it with the emitter's differences.

### Owner: choose where the names come from, from the four ways below (5 minutes)

- **A. The program supplies the words.** Any language, the same on every platform. Each program has to bring about 40 strings.
- **B. The program names a language, and Foundation fills the words in; any word can still be replaced.** Recommended. 259 languages without work by the program, and no added size today, because a program that imports Tessera links that data already. It ties the library to that data, 43 to 50 MB in a static program, which two lines of Tessera pull in today and could stop pulling in. The words of the key legend are not in Foundation, so a program still supplies those. 47 further languages get English names, and names can differ slightly between systems. On Linux and Windows Foundation does not report the person's language, so the program names it or Tessera reads `LC_ALL`, `LC_TIME`, and `LANG`.
- **C. Tessera ships its own tables.** The same names everywhere without Foundation. It needs a generator, updates, and the Unicode license.
- **D. As A, with an optional module that fills the words from Foundation.** The core does not depend on Foundation's language data, and each program chooses. It costs a second module with its tests.

### Every name fits its column, in the 20 most spoken languages and the widest ones found

A day takes four cells. Cutting names to two cells makes two weekdays look alike in Chinese, Portuguese, Vietnamese, Hebrew, and others. Foundation's very short names fit three cells in nearly every language, but in only 66 of 306 are all seven different. The rule that did best on paper takes the very short name when all seven differ, else cuts the short name to three cells, after removing a beginning they share. The headings then need a gap, so look at it before settling. Decide as well what happens to a title wider than the grid.
