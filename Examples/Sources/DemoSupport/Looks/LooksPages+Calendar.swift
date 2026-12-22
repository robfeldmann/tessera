import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the calendar kind.
  static let calendarPages: [LooksPage] = [
    LooksPage(
      id: "calendarEnds", \.calendarEnds, kind: "calendar",
      title: "Today and chosen days",
      sentence: "A caps a chosen range outside its ends and puts today in parens. "
        + "B brackets each end of the range and only underlines today.",
      showsModes: true
    ) {
      CalendarView(.range("2026-10-12", "2026-10-16"))
        .range()
        .month("2026-10")
        .today("2026-10-30")
    },
    LooksPage(
      id: "calendarWeek", \.calendarWeek, kind: "calendar", title: "How tall a week is",
      sentence: "A week of the month is one row, or takes a blank row under it that a "
        + "finger can hit too."
    ) {
      CalendarView(.day("2026-10-21"))
        .month("2026-10")
        .marks([CalendarMark("2026-10-08")])
    },
  ]
}
