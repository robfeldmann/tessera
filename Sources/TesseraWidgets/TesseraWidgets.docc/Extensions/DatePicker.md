# ``TesseraWidgets/DatePicker``

@Metadata {
  @DocumentationExtension(mergeBehavior: override)
  @PageImage(purpose: card, source: "date-picker-card", alt: "The month October 2026, seven days to a row, with the 16th filled and the 14th in parentheses.")
}

A choice of a day, or of a range of days, in a month.

## Overview

![The label Opens above a field that reads Oct 14, 2026, with a mark that opens it.](date-picker-field)

Use a date picker where a person answers with a date. It writes the day to a binding:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "field")

Enter, Space, the down arrow, or a click opens the month. The arrows move by a day and a week,
Home and End go to the ends of the week, and Page Up and Page Down turn the month. Enter,
Space, or a click picks a day and closes the month, and Escape closes it without a pick.

![The same field open, with October 2026 under it in a box. The 14th is filled, and the 13 days before it are dimmed.](date-picker-open)

The days outside the limits, here all before today, are dimmed and cannot be picked. Limits can
also end with a day, as `...last`, or hold both ends, as `first...last`. A date your app sets
outside them is shown as it is.

A ``CalendarDay`` is a year, a month, and a day, with no time and no time zone. The
`TesseraLocales` product makes one from Foundation's `Date`. Tessera reads no clock, so
`today(_:)` tells the date picker what today is, and the key `t` goes there.

### Show the month on the page

![October 2026 with the 16th filled, a dot beside the 8th and the 20th, a warning sign beside the 23rd, and a line under the days: The hippo is bathed on a day with a warning.](date-picker-calendar)

`datePickerStyle(.calendar)` keeps the month in sight, for a screen that is about dates.
`marks(_:)` puts a sign beside a day, a dot for the accent tone, and `note(_:)` a line under the
days:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "calendar")

The month is the same size in every month of the year, so nothing under it moves.

### Start without a date

![The label Vet above a field that reads No visit yet.](date-picker-optional)

A `Binding` to an optional day starts empty, and `placeholder(_:)` is what the field reads until
a person picks:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "optional")

Set `today(_:)` here. With no date, no limits, and no `month(_:)`, the date picker has no other
way to know which month to show, and its field does not open. Nothing in it sets the day back to
`nil`, so give a person a button for that when it makes sense.

### Choose a range of days

A `Binding` to an optional range takes two picks:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "range")

![October 2026 with the 21st filled, the cursor on the 14th, and the days between them tinted.](date-picker-first)

The first pick waits, and your app hears nothing yet. The days up to the cursor are tinted
meanwhile. The second writes both days at once. It
may be the earlier one, as here, where the 21st was picked first and then the 7th:

![October 2026 with the 7th and the 21st filled and the days between them tinted.](date-picker-range)

### Open it, and turn its month

![A button, When do the geese go?, above the field Geese, open on October 2026 with the 28th filled.](date-picker-month)

`open(_:)` opens the field while its binding is `true`, and `month(_:)` says which
``CalendarMonth`` is in sight. Both are written when a person opens, closes, or turns it:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "month")

### Disable a date picker

![The label Wakes above a dimmed field that reads Oct 30, 2026, with Nobody wakes the bear in italic under it.](date-picker-disabled)

A disabled date picker takes no focus, key, or click. `disabled(reason:)` says why:

@Snippet(path: "tessera/Snippets/TesseraWidgets/DatePickerViews", slice: "disabled")

A date picker over a constant binding shows its date and takes no input either.

### Use another language

The names of months and days, the order of a date, and the first day of the week are in
`Wording.dates`, in English until your app sets them. The `TesseraLocales` product has them for
a `Locale`.

## Topics

### Choosing a day

- ``init(_:selection:in:)-(_,Binding<CalendarDay>,ClosedRange<CalendarDay>?)``
- ``init(_:selection:in:)-(_,Binding<CalendarDay>,PartialRangeFrom<CalendarDay>)``
- ``init(_:selection:in:)-(_,Binding<CalendarDay>,PartialRangeThrough<CalendarDay>)``
- ``CalendarDay``

### Choosing a day that may be missing

- ``init(_:selection:in:)-(_,Binding<CalendarDay?>,ClosedRange<CalendarDay>?)``
- ``init(_:selection:in:)-(_,Binding<CalendarDay?>,PartialRangeFrom<CalendarDay>)``
- ``init(_:selection:in:)-(_,Binding<CalendarDay?>,PartialRangeThrough<CalendarDay>)``

### Choosing a range of days

- ``init(_:selection:in:)-(_,Binding<ClosedRange<CalendarDay>?>,ClosedRange<CalendarDay>?)``
- ``init(_:selection:in:)-(_,Binding<ClosedRange<CalendarDay>?>,PartialRangeFrom<CalendarDay>)``
- ``init(_:selection:in:)-(_,Binding<ClosedRange<CalendarDay>?>,PartialRangeThrough<CalendarDay>)``

### What its month shows

- ``today(_:)``
- ``marks(_:)``
- ``note(_:)``
- ``month(_:)``
- ``CalendarMonth``

### Its field and its state

- ``placeholder(_:)``
- ``open(_:)``
- ``disabled(_:)``
- ``disabled(reason:)``

### Changing its look

- ``TesseraCore/View/datePickerStyle(_:)``
- ``DatePickerStyle``
