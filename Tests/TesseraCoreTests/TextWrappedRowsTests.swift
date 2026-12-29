import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@testable import TesseraCore

/// The ranges ``Text/wrappedRows(in:)`` reports, held against the rows `Text` draws.
struct TextWrappedRowsTests {
  /// Text whose rows end in every way a row can: at a dropped space, inside a word, at a wide
  /// grapheme, at a hung or a kept trailing space, at an empty line.
  private static let samples = [
    "",
    " ",
    "Ship one thing",
    "Ship  one   thing  ",
    "   leading spaces",
    " supercalifragilistic word",
    "abcdefghij klm",
    "你好世界 你好",
    "a你b好c 世 界",
    "👩‍👩‍👧 family 🇺🇸🇬🇧 flags 🎉",
    "e\u{301}e\u{301}e\u{301} cafe\u{301}",
    "one\ntwo three\r\n\nfour ",
    "trailing newline\n",
    "\n\n",
    "tab\tbetween words",
    "no\u{A0}break here",
    "zero\u{200B}width",
  ]

  /// The cells `part` takes when drawn alone: a grapheme, then nothing for its second cell,
  /// and the mark for a grapheme wider than the row.
  private static func cells(of part: Substring, in columns: Int) -> String {
    var cells = ""
    var used = 0
    for character in part where isSupportedStoredGrapheme(String(character)) {
      let width = terminalCellWidth(of: String(character))
      cells += width > columns ? "…" : String(character)
      used += min(width, columns)
    }
    return cells + String(repeating: "·", count: columns - used)
  }

  private static func drawnRows(of text: TextRows, in columns: Int) -> [String] {
    var state: Void = ()
    let environment = EnvironmentValues()
    let size = text.sizeThatFits(
      ProposedSize(width: columns, height: nil), state: &state, environment: environment)
    let canvas = TerminalSize(columns: columns, rows: max(size.rows, 1))
    let buffer = withTestFrame(size: canvas) { frame in
      frame.withRenderRegion(
        in: Rect(origin: TerminalPosition(column: 0, row: 0), size: canvas)
      ) { region in
        text.render(in: &region, state: &state, environment: environment)
      }
    }.buffer
    return (0..<size.rows).map { row in
      (0..<columns).reduce(into: "") { cells, column in
        switch buffer[row, column].content {
        case .blank: cells += "·"
        case .continuation: break
        case .grapheme(let grapheme): cells += grapheme
        case .raw: cells += "?"
        }
      }
    }
  }

  @Test(arguments: samples, 1...16)
  func `the reported rows are the rows text draws`(content: String, columns: Int) {
    let text = TextRows(content)
    let reported = text.wrappedRows(in: columns).map { range in
      Self.cells(of: content[range], in: columns)
    }

    #expect(reported == Self.drawnRows(of: text, in: columns))
  }

  @Test
  func `spaces dropped at a wrap are in no row`() {
    let content = "one   two  "

    #expect(
      TextRows(content).wrappedRows(in: 4).map { String(content[$0]) } == ["one", "two"])
    #expect(
      TextRows(content).wrappedRows(in: 5).map { String(content[$0]) } == [
        "one", "two  ",
      ])
  }

  @Test
  func `a line that draws nothing has an empty row at its own start`() {
    let content = "a\n\t\n"
    let starts = TextRows(content).wrappedRows(in: 5).map { range in
      content.utf8.distance(from: content.startIndex, to: range.lowerBound)
    }

    #expect(starts == [0, 2, 4])
  }
}
