@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

@Suite
@MainActor
struct DecimalSeparatorTests {
  private static var comma: Wording {
    var wording = Wording()
    wording.decimalSeparator = ","
    wording.groupingSeparator = "."
    return wording
  }

  private static let germanCounts = [
    "… 1.200 more characters", "1.200 unchanged lines", "Line 1.200, column 1: no",
    "(1.200 lines)", "Page 1.200", "1.200",
  ]

  /// The sentences of every group that carries the grouping mark.
  private static func counts(_ words: Wording) -> [String] {
    [
      words.code.moreCharacters(1_200),
      words.diff.unchanged(1_200),
      words.json.mistake(1_200, 1, "no"),
      words.lines.inText(1_200),
      words.pagination.page(1_200),
      words.searchPanel.count(1_200),
    ]
  }

  private static func replaceGroups(of words: inout Wording, with other: Wording) {
    words.code = other.code
    words.diff = other.diff
    words.json = other.json
    words.lines = other.lines
    words.pagination = other.pagination
    words.searchPanel = other.searchPanel
  }

  private func line<Content: View>(
    _ view: Content, columns: Int = 16, rows: Int = 1
  ) -> String {
    let graph = ViewGraph(
      root: { view.wording(Self.comma) }, size: TerminalSize(columns: columns, rows: rows)
    )
    return drawnText(of: graph, columns: columns, rows: rows).trimmingCharacters(
      in: .whitespacesAndNewlines)
  }

  @Test
  func `a rate and a timer write the program's decimal mark`() {
    #expect(line(Rate(42.26, unit: "row/s")) == "42,3 row/s")
    #expect(line(Elapsed(age: nil, stopped: 1_500)) == "1,5s")
  }

  @Test
  func `a chart's numbers write it`() {
    #expect(
      ChartNumber.text(1_200, unit: "req", in: .unicode, wording: Self.comma)
        == "1,2k req")
    #expect(
      ChartNumber.text(1.5e12, unit: nil, in: .unicode, wording: Self.comma) == "1,5e12")
  }

  @Test
  func `a chart keeps every digit of a last value beside a wide mark`() {
    var wide = Self.comma
    wide.decimalSeparator = "．"
    #expect(
      line(Chart(line: [0.5, 12.25]).wording(wide), columns: 30, rows: 9).contains("12．3")
    )
  }

  @Test
  func `a file's size writes it, and a program's own words for a size stand`() {
    #expect(line(Attachment("a.py", size: 2_400), rows: 4).contains("2,4 kB"))

    var own = Self.comma
    own.attachment.size = { "\($0) o" }
    #expect(
      line(Attachment("a.py", size: 2_400).wording(own), rows: 4).contains("2400 o"))
  }

  @Test
  func `a slider writes it in its number, its share and its duration`() {
    #expect(
      line(Slider("Heat", value: .constant(2.5), in: 0...5, step: 0.5)).hasSuffix("2,5"))
    let words = { (format: SliderFormat?, value: Double) in
      SliderText(
        format: format, unit: nil, decimals: 3, units: Wording().units, point: ",")(value)
    }
    #expect(words(.percent, 0.125) == "12,5%")
    #expect(words(.duration, 3_500) == "3,5 s")
    #expect(words(nil, 3) == "3")
  }

  @Test
  func `a search panel's number columns write it`() {
    let text = { (fact: SearchPanelFact, format: SearchPanelFormat?) in
      fact.text(as: format, wording: Self.comma)
    }
    #expect(text(.number(8_200), .num) == "8,2k")
    #expect(text(.number(1.25), .price) == "$1,25")
    #expect(text(.number(0.5), nil) == "0,5")
  }

  @Test
  func `counts group their thousands with the program's mark`() {
    #expect(line(Rate(1_250, unit: "row/s")) == "1.250 row/s")
    #expect(Self.comma.pagination.page(1_024) == "Page 1.024")
    #expect(
      Self.comma.pagination.range(1_001, 1_050, 2_000, nil) == "1.001–1.050 of 2.000")
    #expect(Self.comma.searchPanel.matches(1_000, 12_000) == "1.000 of 12.000")
    #expect(Self.comma.lines.more(1_500) == "1.500 more lines")
  }

  @Test
  func `an empty mark groups nothing, and a program's own sentence stands`() {
    var own = Wording()
    own.pagination.page = { "p\($0)" }
    own.groupingSeparator = ""
    #expect(own.pagination.page(1_024) == "p1024")
    #expect(own.pagination.itemsLeft(1_024) == "1024 left")
  }

  @Test
  func `the wording's own mark holds for groups put in before and after it is set`() {
    var markFirst = Wording()
    markFirst.groupingSeparator = "."
    #expect(Self.counts(markFirst) == Self.germanCounts)
    Self.replaceGroups(of: &markFirst, with: Wording())
    #expect(Self.counts(markFirst) == Self.germanCounts)

    var groupsFirst = Wording()
    Self.replaceGroups(of: &groupsFirst, with: Wording())
    groupsFirst.groupingSeparator = "."
    #expect(Self.counts(groupsFirst) == Self.germanCounts)

    var english = Wording()
    Self.replaceGroups(of: &english, with: Self.comma)
    #expect(
      Self.counts(english) == Self.germanCounts.map { $0.replacing(".", with: ",") })
  }

  @Test
  func `words counted with another mark are counted again`() {
    let english = Wording()
    #expect(!english.code.countsCharacters(as: Self.comma.code))
    #expect(!english.lines.countsTextLines(as: Self.comma.lines))
  }

  @Test
  func `a rate makes room for the program's longer marks`() {
    var wide = Wording()
    wide.groupingSeparator = "::"
    wide.decimalSeparator = "::"
    let row = { (value: Double) in
      drawnText(
        HStack(spacing: 0) {
          Rate(value)
          TextRows("|")
        }
        .wording(wide), columns: 16, rows: 1
      ).trimmingCharacters(in: .whitespaces)
    }
    #expect(row(1_250) == "1::250|")
    #expect(row(42.5) == "42::5|")
  }

  @Test
  func `an empty decimal mark is read as the point`() {
    var words = Wording()
    words.decimalSeparator = ""
    #expect(words.decimalSeparator == ".")
    #expect(line(Rate(42.26).wording(words)) == "42.3")
  }
}
