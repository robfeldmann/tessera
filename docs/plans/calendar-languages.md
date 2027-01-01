---
type: plan
stage: done
created: 2026-12-27
completed: 2027-01-01
order: 46
description: The calendar and the date field show months, days, and the first day of the week in the person's own language and region.
---

# The calendar speaks other languages

A program can show the calendar and the date field in its user's language: names of months and days, the written date, and the day a week starts on. `Wording.dates` holds all of it, in English until a program sets it, and the `TesseraLocales` product fills it for a `Locale`. The owner requires this before the first release anyone can depend on, because the names of the values involved become public with it.

## Outcome

`Wording.dates` holds the names, the patterns and the first day of the week, and `Wording().locale(_:)` from `TesseraLocales` fills them, and the marks in numbers, for a `Locale`. The headings of the week differ and fit their columns in every language tested. The demo `night-train` shows a calendar, a date field and a ticket in English, German, French, Japanese and Brazilian Portuguese, and changes between them while it runs. A program that sets no words still gets English, and it translates its own words and those of the key legend itself ([known issue](../known-issues.md)).

## Steps

- [x] A week starts on any of the seven days
- [x] Owner: choose where the names come from
- [x] Names, written dates, and titles come from the environment and no longer from the library's source
- [x] Every name fits its column, in the 20 most spoken languages and the widest ones found
- [x] A demo switches languages, and its scenarios play in five of them

## Done when

- No English month or weekday name is drawn unless the program or the person's language asks for English.
- A test holds that the seven weekday headings differ from each other in every language tested.
- The same words and date draw the same screen on macOS, Linux, and Windows.
- The library still reads no clock and no system setting while it draws.

## Not doing

- Right-to-left layout, calendars other than the Gregorian one, and digits other than 0 to 9.
- The letters after short numbers, such as `1.2k`: a [known issue](../known-issues.md) of their own, for after the first release.

## Approach

[Languages and regions for the calendar](../research/calendar-languages-and-regions.md) has the measurements. Words travel in the environment as the rest of the library's do, through `Wording`, so a program can replace any of them and a test can fix them. The optional module `TesseraLocales` fills them from Foundation for a locale, and the library itself does not depend on Foundation's language data.

A newcomer opens `Sources/TesseraWidgets/Input/{CalendarDay,CalendarDrawing,CalendarControl,DateDrawing,DateControl,DatePicker}.swift` and `Sources/TesseraCore/Environment/Wording.swift`.

The calendar and the date field are public as `DatePicker`, one of [the public views](public-views.md). `TesseraLocales` also turns a `Date` into its `CalendarDay` in a time zone, and back. The demo is `night-train`: months, days, patterns and number marks come from the locale, and the rest of its words are its own.
