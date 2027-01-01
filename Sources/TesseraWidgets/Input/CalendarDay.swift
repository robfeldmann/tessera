/// A day of the Gregorian calendar, in the years 1 through 9999: what a ``DatePicker``
/// chooses.
///
/// It has no time and no time zone. The `TesseraLocales` product makes one of Foundation's
/// `Date` in a time zone, and a `Date` of one:
///
/// ```swift
/// let today = CalendarDay(Date(), in: .current)
/// let start = Date(today, in: .current)
/// ```
///
/// Days compare by time, so `first...last` is a range of them.
public struct CalendarDay: Comparable, Hashable, Sendable {
  /// The days of the years 1 through 9999, each as its ``ordinal``.
  package static let ordinals = -719_162...2_932_896

  /// The month the day is in, with its year.
  package let calendarMonth: CalendarMonth
  /// The day of the month, from 1.
  public let day: Int

  /// The month of the year, 1 for January.
  public var month: Int { calendarMonth.month }

  /// The year.
  public var year: Int { calendarMonth.year }

  /// The day as `YYYY-MM-DD`.
  package var text: String {
    calendarMonth.text + "-" + CalendarDigits.padded(day, to: 2)
  }

  /// The day's place in its week, 0 for Monday through 6 for Sunday.
  package var weekday: Int {
    // 1970-01-01 was a Thursday.
    let fromMonday = (ordinal + 3) % 7
    return fromMonday < 0 ? fromMonday + 7 : fromMonday
  }

  /// The days from 1970-01-01 to this day.
  package var ordinal: Int {
    // Count years from March, so the leap day ends the year.
    let year =
      calendarMonth.month <= 2 ? calendarMonth.year - 1 : calendarMonth.year
    let era = year / 400
    let yearOfEra = year - era * 400
    let monthFromMarch = (calendarMonth.month + 9) % 12
    let dayOfYear = (153 * monthFromMarch + 2) / 5 + day - 1
    let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
    return era * 146_097 + dayOfEra - 719_468
  }

  /// The day `day` of the month `month`, 1 for January, of `year`, or `nil` when no calendar
  /// has it, as for February 30, and outside the years 1 through 9999.
  public init?(year: Int, month: Int, day: Int) {
    guard let month = CalendarMonth(year: year, month: month) else {
      return nil
    }
    self.init(month: month, day: day)
  }

  /// The day `day` of `month`, or `nil` when the month has no such day.
  package init?(month: CalendarMonth, day: Int) {
    guard (1...month.length).contains(day) else {
      return nil
    }
    calendarMonth = month
    self.day = day
  }

  /// The day `YYYY-MM-DD` names, or `nil` when `text` is not written so or names a day no
  /// calendar has.
  package init?(_ text: String?) {
    let parts = CalendarDigits.numbers(text ?? "", widths: [4, 2, 2])
    guard parts.count == 3, let month = CalendarMonth(year: parts[0], month: parts[1])
    else {
      return nil
    }
    self.init(month: month, day: parts[2])
  }

  private init(unchecked month: CalendarMonth, day: Int) {
    calendarMonth = month
    self.day = day
  }

  /// The day `ordinal` days after 1970-01-01, which is one of ``ordinals``.
  package init(held ordinal: Int) {
    guard let day = Self(ordinal: ordinal) else {
      preconditionFailure("No day is \(ordinal) days from 1970-01-01.")
    }
    self = day
  }

  /// The day `ordinal` days after 1970-01-01, or `nil` outside the years the calendar holds.
  package init?(ordinal: Int) {
    let shifted = ordinal + 719_468
    guard shifted >= 0 else {
      return nil
    }
    let era = shifted / 146_097
    let dayOfEra = shifted - era * 146_097
    let yearOfEra =
      (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
    let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
    let monthFromMarch = (5 * dayOfYear + 2) / 153
    let number = monthFromMarch < 10 ? monthFromMarch + 3 : monthFromMarch - 9
    let year = yearOfEra + era * 400 + (number <= 2 ? 1 : 0)
    guard let month = CalendarMonth(year: year, month: number) else {
      return nil
    }
    self.init(unchecked: month, day: dayOfYear - (153 * monthFromMarch + 2) / 5 + 1)
  }

  /// Whether `lhs` comes before `rhs`.
  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.calendarMonth, lhs.day) < (rhs.calendarMonth, rhs.day)
  }

  /// The day `count` days later, earlier for a negative `count`; `nil` outside the years
  /// the calendar holds.
  package func adding(days count: Int) -> Self? {
    Self(ordinal: ordinal + count)
  }

  /// The same day of `month`, or its last day when it has no such day.
  package func moved(to month: CalendarMonth) -> Self {
    Self(unchecked: month, day: min(day, month.length))
  }

  /// The day inside `earliest...latest` nearest to this one; a `nil` end is open. With
  /// `earliest` after `latest` no day is inside, and this one stays.
  package func clamped(earliest: Self?, latest: Self?) -> Self {
    if let earliest, let latest, earliest > latest {
      return self
    }
    if let earliest, self < earliest {
      return earliest
    }
    if let latest, self > latest {
      return latest
    }
    return self
  }
}

/// A month of a year, in the years 1 through 9999: what ``DatePicker/month(_:)`` shows.
public struct CalendarMonth: Comparable, Hashable, Sendable {
  /// The weeks a month's grid has, the most any month covers.
  package static let gridWeeks = 6

  /// The year.
  public let year: Int
  /// The month of the year, 1 for January.
  public let month: Int

  /// The month as `YYYY-MM`.
  package var text: String {
    CalendarDigits.padded(year, to: 4) + "-" + CalendarDigits.padded(month, to: 2)
  }

  /// The number of days in the month.
  package var length: Int {
    switch month {
    case 2:
      year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
        ? 29 : 28
    case 4, 6, 9, 11: 30
    default: 31
    }
  }

  /// The first day of the month.
  package var first: CalendarDay {
    day(1)
  }

  /// The last day of the month.
  package var last: CalendarDay {
    day(length)
  }

  /// The month `month` of `year`, or `nil` outside January through December of the years 1
  /// through 9999.
  public init?(year: Int, month: Int) {
    guard (1...9_999).contains(year), (1...12).contains(month) else {
      return nil
    }
    self.year = year
    self.month = month
  }

  /// The month that `day` is in.
  public init(of day: CalendarDay) {
    self = day.calendarMonth
  }

  /// The month `YYYY-MM` names, or `nil` when `text` is not written so.
  package init?(_ text: String?) {
    let parts = CalendarDigits.numbers(text ?? "", widths: [4, 2])
    guard parts.count == 2 else {
      return nil
    }
    self.init(year: parts[0], month: parts[1])
  }

  /// Whether `lhs` comes before `rhs`.
  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.year, lhs.month) < (rhs.year, rhs.month)
  }

  /// The month `count` months later, earlier for a negative `count`; `nil` outside the
  /// years the calendar holds.
  package func adding(months count: Int) -> Self? {
    let index = year * 12 + month - 1 + count
    guard index >= 0 else {
      return nil
    }
    return Self(year: index / 12, month: index % 12 + 1)
  }

  /// The cells of the grid before the first day, for weeks that start on the weekday
  /// `start` (0 for Monday).
  package func leadingBlanks(weekStart start: Int) -> Int {
    (first.weekday - start + 7) % 7
  }

  /// The day `number`, which the month has.
  private func day(_ number: Int) -> CalendarDay {
    guard let day = CalendarDay(month: self, day: number) else {
      preconditionFailure("Month \(text) has no day \(number).")
    }
    return day
  }
}

/// The fixed-width numbers of a date string.
private enum CalendarDigits {
  /// The numbers of `text` when it is runs of ASCII digits, `widths` long, joined by `-`,
  /// and none otherwise.
  static func numbers(_ text: String, widths: [Int]) -> [Int] {
    let runs = text.utf8.split(
      separator: UInt8(ascii: "-"), omittingEmptySubsequences: false)
    guard runs.count == widths.count else {
      return []
    }
    var numbers: [Int] = []
    for (run, width) in zip(runs, widths) {
      guard run.count == width else {
        return []
      }
      var number = 0
      for byte in run {
        guard (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else {
          return []
        }
        number = number * 10 + Int(byte - UInt8(ascii: "0"))
      }
      numbers.append(number)
    }
    return numbers
  }

  static func padded(_ number: Int, to width: Int) -> String {
    let digits = String(number)
    return String(repeating: "0", count: max(width - digits.count, 0)) + digits
  }
}
