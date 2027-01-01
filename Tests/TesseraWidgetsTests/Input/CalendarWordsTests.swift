import CustomDump
import TesseraCore
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// The words of a language, and what a calendar and its field make of them.
private struct Language: CustomTestStringConvertible, Sendable {
  let name: String
  let words: Wording.Dates
  let headings: [String]
  /// The titles of September and October 2026.
  let titles: [String]
  /// The titles of a week inside October, of one into November, and of one into 2027.
  let weeks: [String]
  /// The field with October 30, 2026, with a first day, and with ranges inside a month, a
  /// year, and over two years.
  let dates: [String]

  var testDescription: String { name }

  init(
    _ name: String, headings: [String], titles: [String], weeks: [String],
    dates: [String], words: (inout Wording.Dates) -> Void
  ) {
    self.name = name
    self.headings = headings
    self.titles = titles
    self.weeks = weeks
    self.dates = dates
    var changed = Wording().dates
    words(&changed)
    self.words = changed
  }
}

private let english = Language(
  "English", headings: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"],
  titles: ["September 2026", "October 2026"],
  weeks: ["Oct 24 – 30", "Oct 28 – Nov 3", "Dec 28, 2026 – Jan 3, 2027"],
  dates: [
    "Oct 30, 2026", "Oct 30, 2026 – …", "Oct 24 – 30, 2026", "Oct 28 – Nov 3, 2026",
    "Dec 28, 2026 – Jan 3, 2027",
  ]
) { _ in }

private let german = Language(
  "German", headings: ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"],
  titles: ["September 2026", "Oktober 2026"],  // codespell:ignore oktober
  weeks: ["24.–30. Okt.", "28. Okt. – 3. Nov.", "28. Dez. 2026… 3. Jan. 2027"],
  dates: [
    "30. Okt. 2026", "30. Okt. 2026 – …", "24.–30. Okt. 2026",
    "28. Okt. – 3. Nov. 2026", "28. Dez. 2026 – 3. Jan. 2027",
  ]
) { words in
  words.monthNames = [
    "Januar", "Februar", "März", "April",  // codespell:ignore januar,februar
    "Mai", "Juni", "Juli", "August",  // codespell:ignore juni,juli
    "September", "Oktober", "November", "Dezember",  // codespell:ignore oktober,dezember
  ]
  words.shortMonthNames = [
    "Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez",
  ]
  words.shortMonthNamesInDate = [
    "Jan.", "Feb.", "März", "Apr.",
    "Mai", "Juni", "Juli", "Aug.",  // codespell:ignore juni,juli
    "Sept.", "Okt.", "Nov.", "Dez.",
  ]
  words.shortWeekdayNames = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
  words.veryShortWeekdayNames = ["M", "D", "M", "D", "F", "S", "S"]
  words.datePattern = "d. MMM y"
  words.dateRangePattern = "d. MMM y – d. MMM y"
  words.dateRangeInYearPattern = "d. MMM – d. MMM y"
  words.dateRangeInMonthPattern = "d.–d. MMM y"
  words.openDateRangePattern = "d. MMM y – …"
  words.weekTitlePattern = "d. MMM – d. MMM"
  words.weekTitleInMonthPattern = "d.–d. MMM"
  words.weekTitleDayPattern = "d. MMM"
}

private let japanese = Language(
  "Japanese", headings: ["月", "火", "水", "木", "金", "土", "日"],
  titles: ["2026年9月", "2026年10月"],
  weeks: ["10月24日～30日", "10月28日～11月3日", "2026年12月28…2027年1月3日"],
  dates: [
    "2026年10月30日", "2026年10月30日～", "2026年10月24日～30日", "2026年10月28日～11月3日",
    "2026年12月28日～2027年1月3日",
  ]
) { words in
  words.monthNames = (1...12).map { "\($0)月" }
  words.shortMonthNames = words.monthNames
  words.shortWeekdayNames = ["月", "火", "水", "木", "金", "土", "日"]
  words.veryShortWeekdayNames = words.shortWeekdayNames
  words.firstWeekday = .sunday
  words.monthTitlePattern = "y年M月"
  words.datePattern = "y年M月d日"
  words.dateRangePattern = "y年M月d日～y年M月d日"
  words.dateRangeInYearPattern = "y年M月d日～M月d日"
  words.dateRangeInMonthPattern = "y年M月d日～d日"
  words.openDateRangePattern = "y年M月d日～"
  words.weekTitlePattern = "M月d日～M月d日"
  words.weekTitleInMonthPattern = "M月d日～d日"
  words.weekTitleDayPattern = "M月d日"
}

private let portuguese = Language(
  "Portuguese", headings: ["seg", "ter", "qua", "qui", "sex", "sáb", "dom"],
  titles: ["setembro de 2026", "outubro de 2026"],
  weeks: [
    "24 – 30 de out.", "28 de out. – 3 de nov.", "28 de dez. de… jan. de 2027",
  ],
  dates: [
    "30 de out. de 2026", "30 de out. de 2026 – …", "24 – 30 de out. de 2026",
    "28 de out. – 3 de nov. de 2026", "28 de dez. de 2026 – 3 de jan. de 2027",
  ]
) { words in
  words.monthNames = [
    "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto",
    "setembro", "outubro", "novembro", "dezembro",
  ]
  words.shortMonthNames = [
    "jan.", "fev.", "mar.", "abr.", "mai.", "jun.", "jul.", "ago.", "set.", "out.",
    "nov.", "dez.",
  ]
  words.shortWeekdayNames = ["seg.", "ter.", "qua.", "qui.", "sex.", "sáb.", "dom."]
  words.veryShortWeekdayNames = ["S", "T", "Q", "Q", "S", "S", "D"]
  words.monthTitlePattern = "MMMM 'de' y"
  words.datePattern = "d 'de' MMM 'de' y"
  words.dateRangePattern = "d 'de' MMM 'de' y – d 'de' MMM 'de' y"
  words.dateRangeInYearPattern = "d 'de' MMM – d 'de' MMM 'de' y"
  words.dateRangeInMonthPattern = "d – d 'de' MMM 'de' y"
  words.openDateRangePattern = "d 'de' MMM 'de' y – …"
  words.weekTitlePattern = "d 'de' MMM – d 'de' MMM"
  words.weekTitleInMonthPattern = "d – d 'de' MMM"
  words.weekTitleDayPattern = "d 'de' MMM"
}

private let persian = Language(
  "Persian", headings: ["د", "س", "چ", "پ", "ج", "ش", "ی"],
  titles: ["سپتامبر 2026", "اکتبر 2026"],
  weeks: ["24 تا 30 اکتبر", "28 اکتبر تا 3 نوامبر", "28 دسامبر 202…3 ژانویهٔ 2027"],
  dates: [
    "30 اکتبر 2026", "30 اکتبر 2026 تا …", "24 تا 30 اکتبر 2026",
    "28 اکتبر تا 3 نوامبر 2026", "28 دسامبر 2026 تا 3 ژانویهٔ 2027",
  ]
) { words in
  words.monthNames = [
    "ژانویه", "فوریه", "مارس", "آوریل", "مه", "ژوئن", "ژوئیه", "اوت", "سپتامبر",
    "اکتبر", "نوامبر", "دسامبر",
  ]
  words.monthNamesInDate = [
    "ژانویهٔ", "فوریهٔ", "مارس", "آوریل", "مهٔ", "ژوئن", "ژوئیهٔ", "اوت", "سپتامبر",
    "اکتبر", "نوامبر", "دسامبر",
  ]
  words.shortMonthNames = words.monthNames
  words.shortMonthNamesInDate = words.monthNamesInDate
  words.shortWeekdayNames = [
    "دوشنبه", "سهشنبه", "چهارشنبه", "پنجشنبه", "جمعه", "شنبه", "یکشنبه",
  ]
  words.veryShortWeekdayNames = ["د", "س", "چ", "پ", "ج", "ش", "ی"]
  words.firstWeekday = .saturday
  words.datePattern = "d MMM y"
  words.dateRangePattern = "d MMM y تا d MMM y"
  words.dateRangeInYearPattern = "d MMM تا d MMM y"
  words.dateRangeInMonthPattern = "d تا d MMM y"
  words.openDateRangePattern = "d MMM y تا …"
  words.weekTitlePattern = "d MMM تا d MMM"
  words.weekTitleInMonthPattern = "d تا d MMM"
  words.weekTitleDayPattern = "d MMM"
}

/// Buryat has no short names of months, and its whole ones are as wide as a calendar.
private let buryat = Language(
  "Buryat", headings: ["даб", "миг", "һар", "пүр", "баа", "бим", "ним"],
  titles: ["2026 оной…гээр һара", "2026 оной…гаар һара"],
  weeks: [
    "10 һарын 24 – 30", "10 һарын 28 – 11 һарын 3", "2026 оной 12 …ой 01 һарын 3",
  ],
  dates: [
    "2026 оной 10 һарын 30", "2026 оной 10 һарын 30 – …", "2026 оной 10 һарын 24 – 30",
    "2026 оной 10 һарын 28 – 11 һарын 3",
    "2026 оной 12 һарын 28 – 2027 оной 01 һарын 3",
  ]
) { words in
  words.monthNames = [
    "нэгэдүгээр һара", "хоёрдугаар һара", "гурбадугаар һара", "дүрбэдүгээр һара",
    "табадугаар һара", "зургадугаар һара", "долодугаар һара", "наймадугаар һара",
    "юһэдүгээр һара", "арбадугаар һара", "арбан нэгэдүгээр һара", "арбан хоёрдугаар һара",
  ]
  words.shortMonthNames = words.monthNames
  words.shortWeekdayNames = [
    "дабаа", "мигмар", "һарба", "пүрбэ", "баасан", "бимба", "нима",
  ]
  words.veryShortWeekdayNames = ["M", "T", "W", "T", "F", "S", "S"]
  words.monthTitlePattern = "y 'оной' MMMM"
  words.datePattern = "y 'оной' MM 'һарын' d"
  words.dateRangePattern = "y 'оной' MM 'һарын' d – y 'оной' MM 'һарын' d"
  words.dateRangeInYearPattern = "y 'оной' MM 'һарын' d – MM 'һарын' d"
  words.dateRangeInMonthPattern = "y 'оной' MM 'һарын' d – d"
  words.openDateRangePattern = "y 'оной' MM 'һарын' d – …"
  words.weekTitlePattern = "MM 'һарын' d – MM 'һарын' d"
  words.weekTitleInMonthPattern = "MM 'һарын' d – d"
  words.weekTitleDayPattern = "MM 'һарын' d"
}

private let languages = [english, german, japanese, portuguese, persian, buryat]

/// The ranges the cases of ``Language/weeks`` and the last of ``Language/dates`` are of.
private let spans = [
  ("2026-10-24", "2026-10-30"), ("2026-10-28", "2026-11-03"),
  ("2026-12-28", "2027-01-03"),
]

private func day(_ text: String) throws -> CalendarDay {
  try #require(CalendarDay(text))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CalendarWordsTests {
  @Test(arguments: languages)
  private func `the seven headings of a language differ and fit their columns`(
    language: Language
  ) {
    let headings = language.words.weekdayHeadings

    expectNoDifference(headings, language.headings)
    #expect(Set(headings).count == 7)
    #expect(headings.allSatisfy { (1...3).contains(cellWidth(of: $0)) })
  }

  @Test(arguments: languages)
  private func `a month's and a week's title read as the language writes them, and fit`(
    language: Language
  ) throws {
    let titles = try ["2026-09", "2026-10"].map {
      try language.words.title(
        of: #require(CalendarMonth($0)), columns: CalendarLayout.titleColumns,
        charset: .unicode)
    }
    let weeks = try spans.map {
      try language.words.title(of: day($0)...day($1), columns: 27, charset: .unicode)
    }

    expectNoDifference(titles, language.titles)
    expectNoDifference(weeks, language.weeks)
    #expect(titles.allSatisfy { cellWidth(of: $0) <= 19 })
    #expect(weeks.allSatisfy { cellWidth(of: $0) <= 27 })
  }

  @Test(arguments: languages)
  private func `the field writes a day and a range as the language does`(
    language: Language
  ) async throws {
    let values: [CalendarValue] =
      [.day("2026-10-30"), .range("2026-10-30", nil)] + spans.map { .range($0, $1) }
    var wording = Wording()
    wording.dates = language.words
    var dates: [String] = []
    for value in values {
      let screen = try await screen(
        of: { DateControl(value).wording(wording) }, columns: 60, rows: 1)
      dates.append(screen.textRows[0].trimmingCharacters(in: .whitespaces))
    }

    expectNoDifference(dates, language.dates)
  }

  @Test(arguments: Wording.Weekday.allCases)
  func `a week starts on the day the wording names, and on the program's own before it`(
    start: Wording.Weekday
  ) async throws {
    let names = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    let days = Wording.Weekday.allCases
    let first = try #require(days.firstIndex(of: start))
    let other = days[(first + 3) % 7]
    var wording = Wording()
    wording.dates.firstWeekday = start
    var changed = wording
    changed.dates.firstWeekday = other
    let worded = try await screen(
      of: { CalendarControl().month("2026-10").wording(wording) }, columns: 28, rows: 8)
    let set = try await screen(
      of: { CalendarControl().month("2026-10").weekStart(start).wording(changed) },
      columns: 28, rows: 8)

    let row = (names[first...] + names[..<first]).joined(separator: "  ")
    #expect(worded.textRows[1].trimmingCharacters(in: .whitespaces) == row)
    // October 2026 starts on a Thursday, whose column its first day is in.
    let column = 4 * ((3 - first + 7) % 7)
    #expect(worded.textRows[2].hasPrefix(String(repeating: " ", count: column + 2) + "1"))
    expectNoDifference(set.textRows, worded.textRows)
  }

  @Test
  func `names that share a beginning are told apart by what follows it`() {
    var words = Wording().dates
    words.veryShortWeekdayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
    words.shortWeekdayNames = words.veryShortWeekdayNames

    #expect(words.weekdayHeadings == ["一", "二", "三", "四", "五", "六", "日"])
  }

  @Test func `names that are cut alike end with what tells them apart`() {
    var words = Wording().dates
    words.veryShortWeekdayNames = ["S", "M", "T", "W", "T", "F", "S"]
    words.shortWeekdayNames = ["xyzv", "xyzw", "xyz", "b", "c", "d", "d"]
    #expect(words.weekdayHeadings == ["xyv", "xyw", "xyz", "b", "c", "d", "d"])
  }

  @Test
  func `a heading is cut before a wide character and never inside a grapheme`() {
    var words = Wording().dates
    words.veryShortWeekdayNames = [
      "ab月", "b月c", "e\u{301}e\u{301}e\u{301}e\u{301}", "d", "e", "f", "g",
    ]

    #expect(
      words.weekdayHeadings == [
        "ab", "b月", "e\u{301}e\u{301}e\u{301}", "d", "e", "f", "g",
      ])
  }

  @Test
  func `a title without room for the month's name takes the short one`() throws {
    var words = Wording().dates
    words.monthNames[9] = "Mwedi wa Nnyano na Nnyano"
    words.shortMonthNames[9] = "Okt"
    let october = try #require(CalendarMonth("2026-10"))

    #expect(words.title(of: october, columns: 19, charset: .unicode) == "Okt 2026")
  }

  @Test
  func `a month beside a day takes the form set for it, and the plain one until then`()
    throws
  {
    var words = Wording().dates
    words.datePattern = "d. MMMM y"
    words.monthNames[9] = "říjen"
    let day = try day("2026-10-05")
    #expect(words.text(of: day, charset: .unicode) == "5. říjen 2026")

    words.monthNamesInDate[9] = "října"
    let october = day.calendarMonth
    #expect(words.text(of: day, charset: .unicode) == "5. října 2026")
    #expect(words.title(of: october, columns: 19, charset: .unicode) == "říjen 2026")
  }

  @Test(
    arguments: [
      ("dd.MM.yy", "05.10.26"), ("d/M/y", "5/10/2026"), ("yyyy-LL-dd", "2026-10-05"),
      ("d 'de' MMM", "5 de Oct"), ("h 'o''clock' d", "h o'clock 5"), ("d 'dM", "5 dM"),
      ("", ""),
    ])
  func `a pattern's letters are the date and everything else stands`(
    pattern: String, text: String
  ) throws {
    var words = Wording().dates
    words.datePattern = pattern

    #expect(try words.text(of: day("2026-10-05"), charset: .unicode) == text)
  }

  @Test
  func
    `the ASCII charset writes a pattern's dashes, ellipsis and special spaces plainly`()
    throws
  {
    var words = Wording().dates
    words.openDateRangePattern = "MMM\u{A0}d\u{202F}–\u{2009}…"

    #expect(
      try words.text(ofRangeFrom: day("2026-10-05"), charset: .ascii) == "Oct 5 - ...")
  }

  @Test
  func `a list that is too short leaves numbers and blanks`() throws {
    var words = Wording().dates
    words.shortMonthNames = ["Jan"]
    words.shortWeekdayNames = []
    words.veryShortWeekdayNames = []

    #expect(try words.text(of: day("2026-10-05"), charset: .unicode) == "10 5, 2026")
    #expect(words.weekdayHeadings == Array(repeating: "", count: 7))
  }
}
