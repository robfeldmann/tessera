import Foundation
import TesseraCore

extension Wording {
  private static func fromMonday(_ names: [String]) -> [String] {
    Array(names.dropFirst() + names.prefix(1))
  }

  /// These words with the names and the order of dates, and the marks in numbers, as `locale`
  /// has them.
  ///
  /// It sets the names of months and weekdays in `dates`, every pattern of a date, a
  /// range and a title, and the day a week starts on. It also sets `decimalSeparator` and
  /// `groupingSeparator`, so a count in German reads `1.234` and a rate `42,3`. Everything
  /// else stays as it was: the other words, and those about dates that Foundation does not
  /// know, such as the placeholders. Names, patterns and marks also stay where Foundation does
  /// not know the language.
  ///
  /// ```swift
  /// words.locale(Locale(identifier: "de_DE"))
  /// ```
  ///
  /// The number format a person chose in the settings of macOS, which `Locale.current` has,
  /// goes before the marks of the language, unless their digits are others than 0 to 9.
  ///
  /// A space between thousands, which Foundation has as a no-break space or a narrow one,
  /// becomes the no-break space: it takes one cell, and a line never breaks inside the number.
  /// Any other mark is taken as it is. The views measure the marks, so a number stays aligned
  /// beside one of two cells. An empty mark between thousands groups nothing, and an empty
  /// decimal mark is read as `.`. Thousands are in groups of three in every language.
  ///
  /// Dates are Gregorian, and the digits of dates and numbers are 0 to 9, whatever `locale`
  /// prefers.
  public func locale(_ locale: Locale) -> Wording {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    let days = Weekday.allCases
    var words = self
    // Foundation counts the days from 1, a Sunday; the library from Monday.
    words.dates.firstWeekday = days[(calendar.firstWeekday + 5) % days.count]

    var components = Locale.Components(locale: locale)
    components.calendar = .gregorian
    components.numberingSystem = Locale.NumberingSystem("latn")
    let gregorian = Locale(components: components)
    calendar.locale = gregorian
    // What Foundation answers where it has no names: for a language it does not know, and
    // for one it only lists. On Linux the first has the English months, the second numbers.
    let nameless = ["und", "root"].map { identifier in
      var calendar = Calendar(identifier: .gregorian)
      calendar.locale = Locale(identifier: identifier)
      return calendar
    }

    let language = gregorian.language
    let isEnglish = language.languageCode == .english
    if isEnglish
      || nameless.allSatisfy({
        $0.shortStandaloneWeekdaySymbols != calendar.shortStandaloneWeekdaySymbols
      })
    {
      words.dates.shortWeekdayNames = Self.fromMonday(
        calendar.shortStandaloneWeekdaySymbols)
      words.dates.veryShortWeekdayNames = Self.fromMonday(
        calendar.veryShortStandaloneWeekdaySymbols)
    }
    // Hindi in Latin letters has the English months for its own.
    if isEnglish || (language.languageCode == .hindi && language.script == .latin)
      || nameless.allSatisfy({ $0.monthSymbols != calendar.monthSymbols })
    {
      words.dates.monthNames = calendar.standaloneMonthSymbols
      words.dates.monthNamesInDate = calendar.monthSymbols
      words.dates.shortMonthNames = calendar.shortStandaloneMonthSymbols
      words.dates.shortMonthNamesInDate = calendar.shortMonthSymbols
      words.dates.setPatterns(for: gregorian)
      // A locale made of components has lost the settings of the person's own.
      let marks = locale.numberingSystem.identifier == "latn" ? locale : gregorian
      words.decimalSeparator = marks.decimalSeparator ?? words.decimalSeparator
      words.groupingSeparator =
        marks.groupingSeparator.map { mark in
          String(mark.map { $0.isWhitespace ? "\u{A0}" : $0 })
        } ?? words.groupingSeparator
    }
    return words
  }
}

extension Wording.Dates {
  /// Sets every pattern. Foundation gives those of one day and of a month on every system, and
  /// the ranges are made of them.
  fileprivate mutating func setPatterns(for locale: Locale) {
    func pattern(_ template: String) -> DatePattern? {
      DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: locale)
        .map(DatePattern.init)
    }
    guard let date = pattern("yMMMd"), let day = pattern("MMMd"),
      let month = pattern("yMMMM")
    else {
      return
    }
    let isOrdinal = pattern("MMMMd")?.hasDayWithDot ?? false
    func range(_ pattern: DatePattern, _ letters: Set<Unicode.Scalar>) -> String {
      pattern.repeating(letters, isOrdinal: isOrdinal).text
    }
    datePattern = date.text
    dateRangeInMonthPattern = range(date, ["d"])
    dateRangeInYearPattern = range(date, ["d", "M", "L"])
    dateRangePattern = range(date, ["d", "M", "L", "y"])
    openDateRangePattern = date.text + " – …"
    monthTitlePattern = month.text
    weekTitleDayPattern = day.text
    weekTitleInMonthPattern = range(day, ["d"])
    weekTitlePattern = range(day, ["d", "M", "L"])
  }
}
