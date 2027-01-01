---
type: plan
stage: proposed
created: 2026-12-27
order: 46
description: The calendar and the date field show months, days, and the first day of the week in the person's own language and region.
---

# The calendar speaks other languages

A program can show the calendar and the date field in its user's language: names of months and days, the written date, and the day a week starts on. `Wording.dates` holds all of it, in English until a program sets it, and nothing fills it for a language yet. The owner requires this before the first release anyone can depend on, because the names of the values involved become public with it.

## Steps

- [x] A week starts on any of the seven days
- [x] Owner: choose where the names come from
- [x] Names, written dates, and titles come from the environment and no longer from the library's source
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

[Languages and regions for the calendar](../research/calendar-languages-and-regions.md) has the measurements. Words travel in the environment as the rest of the library's do, through `Wording`, so a program can replace any of them and a test can fix them. An optional module fills them from Foundation for a locale, and the library itself does not depend on Foundation's language data.

A newcomer opens `Sources/TesseraWidgets/Input/{CalendarDay,CalendarDrawing,CalendarView,DateDrawing,DateView}.swift` and `Sources/TesseraCore/Environment/Wording.swift`.

The calendar and the date field become public only after this plan, so [the public views](public-views.md) waits for it with those two.

## Step notes

### Every name fits its column, in the 20 most spoken languages and the widest ones found

A day takes four cells. Cutting names to two cells makes two weekdays look alike in Chinese, Portuguese, Vietnamese, Hebrew, and others. Foundation's very short names fit three cells in nearly every language, but in only 66 of 306 are all seven different. The rule that did best on paper takes the very short name when all seven differ, else cuts the short name to three cells, after removing a beginning they share. [The calendar's page](../design/kinds/calendar.md#anatomy) has this rule and the one for a title wider than the grid. Six languages hold both in a test; the rest of the 20 and the widest ones are left.
