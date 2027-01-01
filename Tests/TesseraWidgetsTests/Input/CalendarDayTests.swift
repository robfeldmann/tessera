import TesseraCore
import Testing

@testable import TesseraWidgets

/// The day `text` names, which the test expects to exist.
private func day(_ text: String) throws -> CalendarDay {
  try #require(CalendarDay(text), "\(text) is not a day")
}

/// The month `text` names, which the test expects to exist.
private func month(_ text: String) throws -> CalendarMonth {
  try #require(CalendarMonth(text), "\(text) is not a month")
}

/// The first day of a month's grid and the rows of it that hold a day.
struct MonthShape: Sendable {
  let month: String
  let weekStart: Int
  let blanks: Int
  let rows: Int
}

@Suite
struct `Calendar days` {
  @Test(
    arguments: [
      "", "2026", "2026-10", "2026-10-1", "2026-1-01", "26-10-01", "2026/10/01",
      "2026-10-01T00:00", " 2026-10-01", "2026-10-0x", "+026-10-01", "2026--10-01",
      "0000-01-01", "2026-00-10", "2026-13-10", "2026-10-00", "2026-10-32",
      "2026-11-31", "2026-02-29", "２０２６-10-01", "tomorrow",
    ])
  func `a string that names no day parses to none`(text: String) {
    #expect(CalendarDay(text) == nil)
  }

  @Test
  func `no string parses to no day`() {
    #expect(CalendarDay(nil) == nil)
    #expect(CalendarMonth(nil) == nil)
  }

  @Test(arguments: ["0001-01-01", "1969-12-31", "1970-01-01", "2026-10-31", "9999-12-31"])
  func `a day writes as the string it parsed from`(text: String) throws {
    #expect(try day(text).text == text)
  }

  @Test(
    arguments: [
      ("1970-01-01", 3), ("1969-12-31", 2), ("2000-01-01", 5), ("2024-02-29", 3),
      ("2026-10-01", 3), ("2026-12-22", 1), ("1900-01-01", 0), ("0001-01-01", 0),
    ])
  func `a day knows its weekday from Monday`(text: String, weekday: Int) throws {
    #expect(try day(text).weekday == weekday)
  }

  @Test(
    arguments: [
      ("2026-10-30", 1, "2026-10-31"), ("2026-10-31", 1, "2026-11-01"),
      ("2026-12-31", 1, "2027-01-01"), ("2027-01-01", -1, "2026-12-31"),
      ("2024-02-28", 1, "2024-02-29"), ("2024-03-01", -1, "2024-02-29"),
      ("2026-02-28", 1, "2026-03-01"), ("1900-02-28", 1, "1900-03-01"),
      ("2000-02-28", 1, "2000-02-29"), ("2026-12-28", 7, "2027-01-04"),
      ("2026-10-24", 6, "2026-10-30"), ("2024-01-01", 366, "2025-01-01"),
    ])
  func `days add across months, leap days and years`(
    text: String, count: Int, result: String
  ) throws {
    #expect(try day(text).adding(days: count)?.text == result)
  }

  @Test
  func `every day of four centuries follows the one before it`() throws {
    var expected = try day("1800-01-01")
    for year in 1_800...2_200 {
      for number in 1...12 {
        let shown = try #require(CalendarMonth(year: year, month: number))
        for dayNumber in 1...shown.length {
          let listed = try #require(CalendarDay(month: shown, day: dayNumber))
          try #require(listed == expected, "\(listed.text) is not \(expected.text)")
          expected = try #require(expected.adding(days: 1))
        }
      }
    }
  }

  @Test
  func `days stop at the first and last year the calendar holds`() throws {
    #expect(try day("9999-12-31").adding(days: 1) == nil)
    #expect(try day("0001-01-01").adding(days: -1) == nil)
    #expect(try month("9999-12").adding(months: 1) == nil)
    #expect(try month("0001-01").adding(months: -1) == nil)
  }

  @Test(
    arguments: [
      ("2024-02", 29), ("2026-02", 28), ("2000-02", 29), ("1900-02", 28),
      ("2026-04", 30), ("2026-10", 31),
    ])
  func `a month knows its length`(text: String, length: Int) throws {
    #expect(try month(text).length == length)
  }

  @Test(
    arguments: [
      ("2026-10", 1, "2026-11"), ("2026-12", 1, "2027-01"), ("2027-01", -1, "2026-12"),
      ("2026-10", 15, "2028-01"), ("2026-10", -22, "2024-12"),
    ])
  func `months add across years`(text: String, count: Int, result: String) throws {
    #expect(try month(text).adding(months: count)?.text == result)
  }

  @Test(
    arguments: [
      ("2026-10-31", "2026-11", "2026-11-30"), ("2026-10-31", "2026-09", "2026-09-30"),
      ("2026-01-31", "2026-02", "2026-02-28"), ("2024-01-31", "2024-02", "2024-02-29"),
      ("2026-10-15", "2027-01", "2027-01-15"),
    ])
  func `a day moved to a shorter month takes its last day`(
    text: String, to: String, result: String
  ) throws {
    #expect(try day(text).moved(to: month(to)).text == result)
  }

  @Test(
    arguments: [
      MonthShape(month: "2027-02", weekStart: 0, blanks: 0, rows: 4),
      MonthShape(month: "2027-02", weekStart: 6, blanks: 1, rows: 5),
      MonthShape(month: "2026-02", weekStart: 6, blanks: 0, rows: 4),
      MonthShape(month: "2026-10", weekStart: 0, blanks: 3, rows: 5),
      MonthShape(month: "2026-10", weekStart: 6, blanks: 4, rows: 5),
      MonthShape(month: "2026-08", weekStart: 0, blanks: 5, rows: 6),
      MonthShape(month: "2026-08", weekStart: 6, blanks: 6, rows: 6),
      MonthShape(month: "2026-11", weekStart: 6, blanks: 0, rows: 5),
      MonthShape(month: "2026-11", weekStart: 0, blanks: 6, rows: 6),
    ])
  func `a month's grid is six weeks with the days where their weekdays are`(
    shape: MonthShape
  ) throws {
    let shown = try month(shape.month)
    let cells = CalendarDays.weeks(of: shown, weekStart: shape.weekStart)

    #expect(cells.count == 42)
    #expect(shown.leadingBlanks(weekStart: shape.weekStart) == shape.blanks)
    #expect(cells.prefix(shape.blanks).allSatisfy { $0 == nil })
    #expect(cells.compactMap(\.self).map(\.day) == Array(1...shown.length))
    #expect((shape.blanks + shown.length + 6) / 7 == shape.rows)
    for (index, cell) in cells.enumerated() {
      if let cell {
        #expect(cell.weekday == (shape.weekStart + index) % 7)
      }
    }
  }

  @Test
  func `a week strip is the seven days that end on a day, across a year`() throws {
    let strip = try CalendarDays.week(endingOn: day("2027-01-03"))

    #expect(
      strip.map { $0?.text } == [
        "2026-12-28", "2026-12-29", "2026-12-30", "2026-12-31", "2027-01-01",
        "2027-01-02", "2027-01-03",
      ])
    #expect(CalendarDays.week(endingOn: nil) == Array(repeating: nil, count: 7))
  }

  @Test(
    arguments: [
      ("2026-10-01", "2026-10-06"), ("2026-10-06", "2026-10-06"),
      ("2026-10-15", "2026-10-15"), ("2026-10-31", "2026-10-27"),
    ])
  func `a day clamps to limits inside its month`(text: String, result: String) throws {
    let clamped = try day(text).clamped(
      earliest: day("2026-10-06"), latest: day("2026-10-27"))

    #expect(clamped.text == result)
  }

  @Test
  func `limits close the days outside them`() throws {
    var days = CalendarDays()
    days.earliest = try day("2026-10-06")
    days.latest = try day("2026-10-27")

    #expect(try !days.isAllowed(day("2026-10-05")))
    #expect(try days.isAllowed(day("2026-10-06")))
    #expect(try days.isAllowed(day("2026-10-27")))
    #expect(try !days.isAllowed(day("2026-10-28")))
  }

  @Test(
    arguments: [
      ("2026-10", "2026-09", false),
      ("2026-10", "2026-11", false),
      ("2026-12", "2026-11", true),
      ("2026-12", "2027-01", false),
      ("2026-08", "2026-07", false),
      ("2026-08", "2026-09", true),
    ])
  func `a month leads on while an allowed day lies that way`(
    from: String, to: String, leads: Bool
  ) throws {
    var days = CalendarDays()
    days.earliest = try day("2026-10-06")
    days.latest = try day("2026-10-27")

    #expect(try days.leads(from: month(from), to: month(to)) == leads)
  }

  @Test
  func `limits that cross lead nowhere and no limits lead everywhere`() throws {
    var days = CalendarDays()

    #expect(try days.leads(from: month("2026-10"), to: month("2026-11")))
    #expect(try days.leads(from: month("2026-10"), to: month("2026-09")))

    days.earliest = try day("2026-10-27")
    days.latest = try day("2026-10-06")

    #expect(try !days.leads(from: month("2026-12"), to: month("2026-11")))
  }

  @Test(
    arguments: [
      ("2026-10-12", "2026-10-12", false, "Oct 12"),
      ("2026-10-24", "2026-10-30", false, "Oct 24 – 30"),
      ("2026-10-28", "2026-11-03", false, "Oct 28 – Nov 3"),
      ("2026-12-28", "2027-01-03", false, "Dec 28, 2026 – Jan 3, 2027"),
      ("2025-10-30", "2026-10-30", false, "Oct 30, 2025 – Oct 30, 2026"),
      ("2026-12-28", "2027-01-03", true, "Dec 28, 2026 - Jan 3, 2027"),
      ("2026-10-24", "2026-10-30", true, "Oct 24 - 30"),
    ])
  func `a week's title names its span, and the years when it crosses one`(
    from: String, to: String, ascii: Bool, title: String
  ) throws {
    let span = try day(from)...day(to)

    let words = Wording().dates
    #expect(
      words.title(of: span, columns: 27, charset: ascii ? .ascii : .unicode) == title)
  }

  @Test
  func `a Windows line break and a tab keep words apart`() {
    #expect(CalendarText.wrap("over\r\nthe\tlimit", width: 40) == ["over", "the limit"])
  }

  @Test(arguments: [
    ("Closed\ton Friday, open on Monday", 32), ("Closed\r\nFriday", 6),
  ])
  func `words are as wide as their widest line once wrapped`(text: String, width: Int) {
    #expect(CalendarText.widest(text) == width)
    #expect(
      CalendarText.wrap(text, width: width) == CalendarText.wrap(text, width: .max))
  }
}
