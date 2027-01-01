import TesseraCore
import TesseraTerminalCore

/// What a calendar and its field write in the words of a ``Wording``.
extension Wording.Dates {
  /// The cells a weekday's heading has: a day's column without the blank that leads it.
  static let headingColumns = CalendarLayout.dayColumns - 1

  /// ``firstWeekday`` for a host, which starts a week on Monday unless told otherwise: `nil`
  /// for that day.
  var describedFirstWeekday: Wording.Weekday? {
    firstWeekday == .monday ? nil : firstWeekday
  }

  /// The headings of the seven weekdays, Monday first, each at most ``headingColumns`` wide.
  ///
  /// They are the very short names where those tell the days apart. Else they are the short
  /// names without the beginning all seven share.
  var weekdayHeadings: [String] {
    let veryShort = Self.headings(veryShortWeekdayNames)
    if Set(veryShort).count == veryShort.count {
      return veryShort
    }
    return Self.headings(Self.withoutSharedBeginning(shortWeekdayNames))
  }

  /// `names` cut to the cells of a heading. Those that come out alike end with the first
  /// character that tells them apart.
  private static func headings(_ names: [String]) -> [String] {
    let names = Wording.Weekday.allCases.indices.map {
      names.indices.contains($0) ? names[$0] : ""
    }
    let cut = names.map { CellText.prefix($0, cells: headingColumns) }
    return zip(names, cut).map { name, heading in
      var shared = name.count
      for (other, otherHeading) in zip(names, cut)
      where otherHeading == heading && other != name {
        shared = min(shared, zip(name, other).prefix { $0 == $1 }.count)
      }
      guard let own = name.dropFirst(shared).first.map(String.init) else {
        return heading
      }
      return CellText.prefix(name, cells: headingColumns - cellWidth(of: own)) + own
    }
  }

  /// `names` without the characters all of them begin with. Each keeps at least its last.
  private static func withoutSharedBeginning(_ names: [String]) -> [String] {
    guard let first = names.first else {
      return names
    }
    var shared = first.dropLast()
    for name in names.dropFirst() {
      shared = shared.prefix(
        zip(shared, name.dropLast()).prefix { $0 == $1 }.count)
    }
    return names.map { String($0.dropFirst(shared.count)) }
  }

  private static func number(_ number: Int, digits: Int) -> String {
    let text = String(number)
    return String(repeating: "0", count: max(digits - text.count, 0)) + text
  }

  /// A character of a pattern as `charset` writes it.
  private static func mark(_ character: Character, in charset: Charset) -> String {
    guard charset == .ascii else {
      return String(character)
    }
    return switch character {
    case "–", "—": "-"
    case "…": "..."
    case "\u{A0}", "\u{2009}", "\u{202F}": " "
    default: String(character)
    }
  }

  /// The title over a month's grid, in at most `columns` cells: with the whole name of the
  /// month, else with the short one, else cut in the middle, which leaves both ends of it.
  func title(of month: CalendarMonth, columns: Int, charset: Charset) -> String {
    let whole = written(monthTitlePattern, month.first, charset: charset)
    guard cellWidth(of: whole) > columns else {
      return whole
    }
    let short = written(
      monthTitlePattern, month.first, charset: charset, shortensNames: true)
    return CellText.cutMiddle(short, to: columns, mark: charset.truncationMark)
  }

  /// The title over a week's days, in at most `columns` cells, cut in the middle where it is
  /// wider. It names the years only when the week crosses one.
  func title(
    of span: ClosedRange<CalendarDay>, columns: Int, charset: Charset
  ) -> String {
    let (first, last) = (span.lowerBound, span.upperBound)
    let pattern =
      if first == last {
        weekTitleDayPattern
      } else if first.month == last.month {
        weekTitleInMonthPattern
      } else if first.month.year == last.month.year {
        weekTitlePattern
      } else {
        dateRangePattern
      }
    return CellText.cutMiddle(
      written(pattern, first, last, charset: charset), to: columns,
      mark: charset.truncationMark)
  }

  /// `day` as the field writes it.
  func text(of day: CalendarDay, charset: Charset) -> String {
    written(datePattern, day, charset: charset)
  }

  /// A range whose last day is yet to be picked, as the field writes it.
  func text(ofRangeFrom day: CalendarDay, charset: Charset) -> String {
    written(openDateRangePattern, day, charset: charset)
  }

  /// `span` as the field writes it.
  func text(of span: ClosedRange<CalendarDay>, charset: Charset) -> String {
    let (first, last) = (span.lowerBound, span.upperBound)
    let pattern =
      if first == last {
        datePattern
      } else if first.month == last.month {
        dateRangeInMonthPattern
      } else if first.month.year == last.month.year {
        dateRangeInYearPattern
      } else {
        dateRangePattern
      }
    return written(pattern, first, last, charset: charset)
  }

  /// `pattern` with the parts of `first` in place of its letters, and those of `last` from the
  /// first letter it repeats on.
  private func written(
    _ pattern: String, _ first: CalendarDay, _ last: CalendarDay? = nil,
    charset: Charset, shortensNames: Bool = false
  ) -> String {
    var text = ""
    var day = first
    var seen: Set<Character> = []
    var isQuoted = false
    var rest = pattern[...]
    while let character = rest.first {
      if character == "'" {
        rest.removeFirst()
        if rest.first == "'" {
          text.append("'")
          rest.removeFirst()
        } else {
          isQuoted.toggle()
        }
        continue
      }
      guard !isQuoted, "dMLy".contains(character) else {
        text += Self.mark(character, in: charset)
        rest.removeFirst()
        continue
      }
      let count = rest.prefix { $0 == character }.count
      rest.removeFirst(count)
      // `L` and `M` are both the month.
      if !seen.insert(character == "L" ? "M" : character).inserted, let last {
        day = last
      }
      switch character {
      case "d": text += Self.number(day.day, digits: count)
      case "y":
        text +=
          count == 2
          ? Self.number(day.month.year % 100, digits: 2)
          : Self.number(day.month.year, digits: count)
      default:
        text += month(
          day.month.month, letters: shortensNames ? min(count, 3) : count,
          isAlone: character == "L")
      }
    }
    return text
  }

  private func month(_ number: Int, letters: Int, isAlone: Bool) -> String {
    guard letters > 2 else {
      return Self.number(number, digits: letters)
    }
    let names =
      switch (letters == 3, isAlone) {
      case (true, true): shortMonthNames
      case (true, false): shortMonthNamesInDate
      case (false, true): monthNames
      case (false, false): monthNamesInDate
      }
    return names.indices.contains(number - 1) ? names[number - 1] : String(number)
  }
}
