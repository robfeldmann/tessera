import CustomDump
import Foundation
import TesseraCore
import TesseraTerminalCore
import Testing

@testable import TesseraLocales
@testable import TesseraWidgets

/// The 20 languages with the most speakers, and four more with an order, a first weekday or a
/// calendar of their own.
private let languages = [
  "ar_EG", "bn_BD", "de_DE", "en_US", "es_ES", "fr_FR", "hi_IN", "id_ID", "ja_JP",
  "mr_IN",
  "pcm_NG", "pt_BR", "ru_RU", "ta_IN", "te_IN", "tr_TR", "ur_PK", "vi_VN", "yue_HK",
  "zh_CN",
  "fa_IR", "fi_FI", "ko_KR", "th_TH",
]

private func words(_ identifier: String) -> Wording.Dates {
  Wording().locale(Locale(identifier: identifier)).dates
}

private func day(_ text: String) throws -> CalendarDay {
  try #require(CalendarDay(text))
}

/// The numbers in `text`, in any digits.
private func numbers(_ text: String) -> [String] {
  text.split { !$0.isNumber }.map(String.init)
}

struct WordingLocaleTests {
  @Test(arguments: languages)
  func `seven headings differ and fit their columns`(_ language: String) {
    let headings = words(language).weekdayHeadings
    #expect(Set(headings).count == 7)
    #expect(headings.allSatisfy { (1...3).contains(cellWidth(of: $0)) })
  }

  /// The languages with the widest names of days and months.
  @Test(arguments: ["bua", "cic", "kde", "sd"])
  func `the widest names are cut to their places`(_ language: String) throws {
    let words = words(language)
    #expect(words.weekdayHeadings.allSatisfy { (1...3).contains(cellWidth(of: $0)) })
    for month in 1...12 {
      let title = try words.title(
        of: #require(CalendarMonth("2026-\(month < 10 ? "0" : "")\(month)")),
        columns: CalendarLayout.titleColumns, charset: .unicode)
      #expect(cellWidth(of: title) <= CalendarLayout.titleColumns)
      #expect(title.contains("2026"))
    }
  }

  @Test(arguments: languages)
  func `a title and a date have their numbers and no English`(_ language: String) throws {
    let words = words(language)
    let english = Wording().dates
    let title = try words.title(
      of: #require(CalendarMonth("2026-10")), columns: CalendarLayout.titleColumns,
      charset: .unicode)
    let date = try words.text(of: day("2026-10-30"), charset: .unicode)
    #expect(numbers(title).contains("2026"))
    #expect(!title.contains("…"))
    #expect(numbers(date).contains("2026"))
    #expect(numbers(date).contains("30"))
    if language != "en_US" {
      #expect(!title.contains("October"))
      #expect(!date.contains("Oct "))
      #expect(words.weekdayHeadings != english.weekdayHeadings)
      #expect(words.shortWeekdayNames != english.shortWeekdayNames)
    }
  }

  @Test(arguments: languages)
  func `a range has both its days, and the year once within one`(_ language: String)
    throws
  {
    let words = words(language)
    func range(_ first: String, _ last: String) throws -> [String] {
      try numbers(words.text(of: day(first)...day(last), charset: .unicode))
    }
    let inMonth = try range("2026-10-24", "2026-10-30")
    let inYear = try range("2026-10-28", "2026-11-13")
    let overYears = try range("2026-12-28", "2027-01-13")
    #expect(inMonth.filter { ["24", "30", "2026"].contains($0) }.count == 3)
    #expect(inYear.filter { ["28", "13", "2026"].contains($0) }.count == 3)
    #expect(
      overYears.filter { ["28", "2026", "13", "2027"].contains($0) }.count == 4)
  }

  @Test(arguments: [
    ("en_US", "October 2026", "Oct 30, 2026", "Oct 24 – 30, 2026", "Oct 28 – Nov 3"),
    (
      "de_DE", "Oktober 2026",  // codespell:ignore oktober
      "30. Okt. 2026", "24. – 30. Okt. 2026", "28. Okt. – 3. Nov."
    ),
    (
      "fi_FI", "lokakuu 2026", "30.10.2026", "24. – 30.10.2026", "28.10. – 3.11."
    ),
    (
      "pt_PT", "outubro de 2026", "30/10/2026", "24/10 – 30/10/2026", "28/10 – 3/11"
    ),
    ("fr_FR", "octobre 2026", "30 oct. 2026", "24 – 30 oct. 2026", "28 oct. – 3 nov."),
    ("ja_JP", "2026年10月", "2026年10月30日", "2026年10月24日 – 30日", "10月28日 – 11月3日"),
    ("zh_CN", "2026年10月", "2026年10月30日", "2026年10月24日 – 30日", "10月28日 – 11月3日"),
    (
      "pt_BR", "outubro de 2026", "30 de out. de 2026", "24 – 30 de out. de 2026",
      "28 de out. – 3 de nov."
    ),
  ])
  func `a language writes its dates in its own order`(
    _ language: String, title: String, date: String, range: String, week: String
  ) throws {
    let words = words(language)
    expectNoDifference(
      try [
        words.title(
          of: #require(CalendarMonth("2026-10")), columns: CalendarLayout.titleColumns,
          charset: .unicode),
        words.text(of: day("2026-10-30"), charset: .unicode),
        words.text(of: day("2026-10-24")...day("2026-10-30"), charset: .unicode),
        words.title(
          of: day("2026-10-28")...day("2026-11-03"), columns: 27, charset: .unicode),
      ], [title, date, range, week])
  }

  @Test(arguments: [
    ("en_US", Wording.Weekday.sunday), ("en_GB", .monday), ("de_DE", .monday),
    ("ar_EG", .saturday), ("en_US@fw=fri", .friday),
  ])
  func `a week starts on the day of the region`(
    _ identifier: String, first: Wording.Weekday
  ) {
    #expect(words(identifier).firstWeekday == first)
  }

  @Test func `a month beside a day has the form of the language for it`() throws {
    let words = words("ru_RU")
    #expect(words.monthNames[9] == "октябрь")
    #expect(words.monthNamesInDate[9] == "октября")
  }

  @Test(arguments: [
    "fa_IR@calendar=persian;numbers=arabext", "th_TH@calendar=buddhist;numbers=thai",
    "ar_SA@calendar=islamic-umalqura;numbers=arab", "ja_JP@calendar=japanese",
  ])
  func `another calendar and other digits are not taken`(_ identifier: String) {
    #expect(words(identifier) == words(String(identifier.prefix { $0 != "@" })))
  }

  @Test func `the other words stay`() {
    var base = Wording()
    base.legend.back = "zurück"
    base.dates.pickDate = "Tag wählen"
    base.units.minute = "Min."
    var expected = base
    let german = base.locale(Locale(identifier: "de_DE"))
    expected.dates = german.dates
    expected.decimalSeparator = ","
    expected.groupingSeparator = "."
    #expect(german == expected)
    #expect(german.dates.pickDate == "Tag wählen")
    #expect(german.dates != base.dates)
  }

  @Test func `names and patterns stay in a language Foundation does not know`() {
    var base = Wording()
    base.dates.monthNames[0] = "first"
    base.dates.shortWeekdayNames[0] = "one"
    base.dates.datePattern = "y/M/d"
    base.dates.firstWeekday = .monday
    base.decimalSeparator = ","
    base.groupingSeparator = "'"
    #expect(base.locale(Locale(identifier: "qq")) == base)
  }

  /// Every language the system lists, of which some have no names of their own.
  @Test func `no language has the numbered months of the empty data`() {
    let numbered = Locale.availableIdentifiers.filter {
      words($0).monthNames[0].hasPrefix("M0")
    }
    #expect(numbered.isEmpty)
  }

  @Test func `Hindi in Latin letters takes its English months and its own order`() throws
  {
    let german = Wording().locale(Locale(identifier: "de_DE"))
    let words = german.locale(Locale(identifier: "hi_Latn_IN")).dates
    #expect(words.monthNames[0] == "January")
    #expect(try words.text(of: day("2026-10-30"), charset: .unicode) == "30 Oct, 2026")
  }

  @Test func `English takes the place of another language`() {
    let german = Wording().locale(Locale(identifier: "de_DE"))
    let english = Locale(identifier: "en_US")
    #expect(german.locale(english) == Wording().locale(english))
  }
}

struct NumberMarkTests {
  @Test(arguments: [
    ("en_US", "Page 1,234,567", "2.4 kB"),
    ("de_DE", "Page 1.234.567", "2,4 kB"),
    ("fr_FR", "Page 1\u{A0}234\u{A0}567", "2,4 kB"),
    ("hi_IN", "Page 1,234,567", "2.4 kB"),
    ("ar_EG@numbers=arab", "Page 1,234,567", "2.4 kB"),
  ])
  func `a number has the marks of the language`(
    _ identifier: String, count: String, size: String
  ) {
    let words = Wording().locale(Locale(identifier: identifier))
    #expect(words.pagination.page(1_234_567) == count)
    #expect(
      words.attachment.written(size: 2_400, decimalSeparator: words.decimalSeparator)
        == size)
  }

  /// The apostrophe is the typewriter's or the curly one, by the version of the data.
  @Test func `Switzerland has marks of its own in German`() {
    let words = Wording().locale(Locale(identifier: "de_CH"))
    #expect(words.decimalSeparator == ".")
    #expect(["'", "’"].contains(words.groupingSeparator))
  }

  @Test(arguments: languages + ["de_CH", "pl_PL", "pt_PT"])
  func `the marks differ and take one cell each`(_ identifier: String) {
    let words = Wording().locale(Locale(identifier: identifier))
    #expect(words.decimalSeparator != words.groupingSeparator)
    #expect(cellWidth(of: words.decimalSeparator) == 1)
    #expect(cellWidth(of: words.groupingSeparator) == 1)
  }
}

struct DatePatternTests {
  /// Patterns of Foundation, with the ranges of days and of days and months made of them.
  @Test(arguments: [
    ("MMM d, y", "MMM d – d, y", "MMM d – MMM d, y"),
    ("d.MM.y 'г'.", "d.MM – d.MM.y г.", "d.MM – d.MM.y г."),
    ("d-MMM, y", "d – d-MMM, y", "d-MMM – d-MMM, y"),
    ("y-MM-dd", "y-MM-dd – dd", "y-MM-dd – MM-dd"),
    ("y년 MMM d일", "y년 MMM d일 – d일", "y년 MMM d일 – MMM d일"),
    ("d 'de' MMM 'de' y", "d – d 'de' MMM 'de' y", "d 'de' MMM – d 'de' MMM 'de' y"),
    ("སྤྱི་LLL ཚེས་d", "སྤྱི་LLL ཚེས་d – ཚེས་d", "སྤྱི་LLL ཚེས་d – སྤྱི་LLL ཚེས་d"),
    ("h d", "'h' d – d", "'h' d – d"),
    ("d 'o''clock'", "d – d 'o''clock'", "d – d 'o''clock'"),
  ])
  func `a range repeats the fields that differ, with the mark against them`(
    _ pattern: String, days: String, months: String
  ) {
    let pattern = DatePattern(pattern)
    #expect(pattern.repeating(["d"], isOrdinal: false).text == days)
    #expect(pattern.repeating(["d", "M", "L"], isOrdinal: false).text == months)
  }

  @Test(arguments: [
    ("d.M.y", "d. – d.M.y", "d.M. – d.M.y"),
    ("d. MMM y", "d. – d. MMM y", "d. MMM – d. MMM y"),
  ])
  func `an ordinal day keeps its dot`(_ pattern: String, days: String, months: String) {
    let pattern = DatePattern(pattern)
    #expect(pattern.repeating(["d"], isOrdinal: true).text == days)
    #expect(pattern.repeating(["d", "M", "L"], isOrdinal: true).text == months)
  }

  @Test func `a mark that joins a quotation's apostrophe stays in the quotation`() {
    #expect(DatePattern("'lya'\u{30C} d").text == "'lya\u{30C}' d")
  }
}
