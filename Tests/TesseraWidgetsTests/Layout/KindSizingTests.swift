import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// Two cards side by side that may shrink, each no narrower than 30 cells.
@MainActor
private func shrinkingCards() -> some View {
  Row(alignment: .start, spacing: .sm) {
    Card("Deploys") { Text("Three today, all green.") }
      .basis(.fraction(0.45)).grow().shrink().frame(minWidth: .characters(30))
    Card("Incidents") { Text("None open.") }
      .basis(.fraction(0.45)).grow().shrink().frame(minWidth: .characters(30))
  }
}

@MainActor
@Suite
struct `Layout kinds sizing` {
  @Test
  func `a kind's frame lays out its least and greatest sizes`() {
    let row = Row(spacing: .none) {
      Text("ab").frame(minWidth: .characters(6))
      Text("0123456789").frame(maxWidth: .characters(4), maxHeight: .lines(1))
      Text("|")
    }
    assertInlineSnapshot(of: drawnText(row, columns: 20, rows: 2), as: .lines) {
      """
      ab    012…|

      """
    }
  }

  @Test
  func `a kind's frame resolves a fraction against the space it is offered`() {
    let row = Row(spacing: .none) {
      Text("a")
    }
    .justify(.end)
    .frame(maxWidth: .fraction(0.5))
    #expect(drawnText(row, columns: 20, rows: 1) == "         a")
  }

  @Test
  func `the nearest frame's bound is the one laid out`() {
    let row = Row(spacing: .none) {
      Text("a").frame(minWidth: .characters(3)).frame(minWidth: .characters(8))
      Text("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a  b")
  }

  @Test
  func `a growing child takes the row's spare room by its share`() {
    let row = Row(spacing: .none) {
      Text("a").grow()
      Text("b").grow(2)
      Text("c")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a   b    c")
  }

  @Test
  func `a child that does not shrink keeps its width when the row lacks room`() {
    let row = Row(spacing: .none) {
      Text("aaaaaa").lineLimit(1)
      Text("bbbbbb").lineLimit(1).shrink(0)
    }
    #expect(drawnText(row, columns: 8, rows: 1) == "a…bbbbbb")
  }

  @Test
  func
    `a child whose basis is a fraction starts from that share of a row that does not wrap`()
  {
    let row = Row(spacing: .none) {
      Text("aaaaaaaaaaaa").lineLimit(1).basis(.fraction(0.5))
      Text("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "aaaaaaaaa…b")
  }

  @Test
  func `a child whose basis is its content keeps its width when the row lacks room`() {
    let row = Row(spacing: .none) {
      Text("aaaaaa").lineLimit(1).basis(.content)
      Text("bbbbbb").lineLimit(1)
    }
    #expect(drawnText(row, columns: 8, rows: 1) == "aaaaaab…")
  }

  @Test
  func `a stretching row gives each column its height`() {
    let row = Row(alignment: .stretch, spacing: .sm) {
      Col {
        Text("top")
        Text("bottom")
      }
      .justify(.between)
      Col {
        Text("1")
        Text("2")
        Text("3")
        Text("4")
      }
    }
    assertInlineSnapshot(of: drawnText(row, columns: 12, rows: 6), as: .lines) {
      """
      top     1
              2
              3
      bottom  4


      """
    }
  }

  @Test
  func `an empty child takes no gap`() {
    let row = Row(spacing: .sm) {
      Text("a")
      Row {}
      Text("b")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a  b")
  }

  @Test
  func `a column given a least height spreads its children by its justification`() {
    let column = Col {
      Text("a")
      Text("b")
    }
    .justify(.between)
    .frame(minHeight: .lines(4))
    #expect(drawnText(column, columns: 4, rows: 6) == "a\n\n\nb\n\n")
  }

  @Test
  func `a growing column in a column spreads its children over its share`() {
    let column = Col(spacing: .none) {
      Col {
        Text("a")
        Text("b")
      }
      .justify(.end)
      .grow()
      Text("end")
    }
    .frame(minHeight: .lines(5))
    #expect(drawnText(column, columns: 4, rows: 6) == "\n\na\nb\nend\n")
  }

  @Test
  func `a column given no height gives its growing children nothing`() {
    let column = Col(spacing: .none) {
      Text("a").grow()
      Text("b")
    }
    #expect(drawnText(column, columns: 4, rows: 4) == "a\nb\n\n")
  }

  @Test
  func `a justified column given no height hugs its children`() {
    let column = Col {
      Text("a")
      Text("b")
    }
    .justify(.between)
    #expect(drawnText(column, columns: 4, rows: 4) == "a\nb\n\n")
  }

  @Test
  func `a stretched column gives its children its width`() {
    let justified = Col(alignment: .stretch) {
      Row(spacing: .none) {
        Text("a")
        Text("b")
      }
      .justify(.between)
      Text("wide text")
    }
    let drawn = drawnText(justified, columns: 20, rows: 2)
    #expect(drawn == "a                  b\nwide text")
    let growing = Col(alignment: .stretch) {
      Row(spacing: .none) {
        Text("a")
        Row {}.grow()
        Text("b")
      }
    }
    #expect(drawnText(growing, columns: 20, rows: 1) == "a                  b")
  }

  @Test
  func `a fraction bound in a row is of the row's width`() {
    let greatest = Row(spacing: .none) {
      Text("abcdefgh").frame(maxWidth: .fraction(0.5))
      Text("|")
    }
    #expect(drawnText(greatest, columns: 20, rows: 1) == "abcdefgh|")
    let least = Row(spacing: .none) {
      Text("ab").frame(minWidth: .fraction(0.5))
      Text("|")
    }
    #expect(drawnText(least, columns: 20, rows: 1) == "ab        |")
  }

  @Test
  func `a fraction bound in a row fills the share it is cut to`() {
    let half = Extent.fraction(0.5)
    let row = Row(spacing: .none) {
      Text(String(repeating: "a", count: 20)).lineLimit(1).frame(maxWidth: half)
      Text(String(repeating: "b", count: 20)).lineLimit(1).frame(maxWidth: half)
      Text(String(repeating: "c", count: 30)).lineLimit(1)
      Text("|").shrink(0)
    }
    let drawn = drawnText(row, columns: 11, rows: 1)
    #expect(drawn.count == 11)
    #expect(!drawn.contains(" "))
  }

  @Test
  func `an empty child sized by a fraction takes its share of the row`() {
    let row = Row(spacing: .none) {
      Text("a")
      Row {}.frame(minWidth: .fraction(0.5))
      Text("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a          b")
  }

  @Test
  func `a frame clips its view to its greatest size wherever it is placed`() {
    let text = Text("abcdefghijkl").frame(maxWidth: .characters(4))
    #expect(drawnText(text, columns: 20, rows: 3) == "abcd\nefgh\nijkl")
    let column = Col {
      Text("1")
      Text("2")
      Text("3")
      Text("4")
    }
    .frame(maxHeight: .lines(2))
    #expect(drawnText(column, columns: 4, rows: 4) == "1\n2\n\n")
  }

  @Test
  func `a frame's greatest bounds wait for a kind a fallback box draws`() {
    let card = Fixture("c") {
      Text("1")
      Text("2")
      Text("3")
    }
    .frame(maxHeight: .lines(2))
    assertInlineSnapshot(of: drawnText(card, columns: 12, rows: 6), as: .lines) {
      """
      ┌╌ fixtur…╌┐
      ╎1         ╎
      ╎2         ╎
      ╎3         ╎
      └╌╌╌╌╌╌╌╌╌╌┘

      """
    }
  }

  @Test
  func `a frame's greatest bounds cap a view around a kind a fallback box draws`() {
    let stacked = VStack {
      Fixture("c") {
        Text("1")
        Text("2")
        Text("3")
      }
    }
    .frame(maxHeight: .lines(3))
    #expect(drawnRows(stacked, columns: 12, rows: 6) == 3)
    let padded = Fixture("c") {
      Text("1")
      Text("2")
      Text("3")
    }
    .padding(0)
    .frame(maxHeight: .lines(3))
    #expect(drawnRows(padded, columns: 12, rows: 6) == 3)
  }

  @Test
  func `a frame's least bounds lay out on a kind a fallback box draws`() {
    let column = Col {
      Fixture("c") {
        Text("1")
      }
      .frame(minHeight: .lines(5))
      Text("|")
    }
    let lines = drawnText(column, columns: 12, rows: 8).split(
      separator: "\n", omittingEmptySubsequences: false)
    #expect(lines[5] == "|")
  }

  /// The rows of `view` drawn in `columns` by `rows` that show anything.
  private func drawnRows(_ view: some View, columns: Int, rows: Int) -> Int {
    drawnText(view, columns: columns, rows: rows)
      .split(separator: "\n", omittingEmptySubsequences: false)
      .count { !$0.allSatisfy(\.isWhitespace) }
  }

  @Test
  func `an empty stack that fills what it is offered takes no gap`() {
    let justified = Row(spacing: .sm) {
      Text("a")
      Row {}.justify(.end)
      Text("b")
    }
    #expect(drawnText(justified, columns: 10, rows: 1) == "a  b")
    let stretched = Row(alignment: .stretch, spacing: .sm) {
      Text("a")
      Col {}
      Text("b")
    }
    #expect(drawnText(stretched, columns: 10, rows: 1) == "a  b")
    let emptyText = Row(spacing: .sm) {
      Text("a")
      Text("")
      Text("b")
    }
    #expect(drawnText(emptyText, columns: 10, rows: 1) == "a    b")
  }

  @Test
  func `a row that cannot shrink takes no more than it is offered`() {
    let column = Col(alignment: .end) {
      Text("right")
      Row(spacing: .none) {
        Text("aaaa").shrink(0)
        Text("bbbb").shrink(0)
      }
    }
    #expect(drawnText(column, columns: 6, rows: 2) == " right\naaaabb")
  }

  @Test
  func
    `shrinking children give up room by their size, rounding to the largest fractions`()
  {
    let row = Row(spacing: .none) {
      Text("aaaaaa").lineLimit(1)
      Text("bbbbbb").lineLimit(1)
      Text("cc").lineLimit(1)
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "aaa…bbb…cc")
    #expect(drawnText(row, columns: 11, rows: 1) == "aaaa…bbbb……")
  }

  @Test
  func `growing children share the spare room with nothing lost to rounding`() {
    let row = Row(spacing: .none) {
      Text("a").grow()
      Text("b").grow()
      Text("c").grow()
    }
    #expect(drawnText(row, columns: 13, rows: 1) == "a    b   c")
  }

  @Test
  func `a row justified between skips an empty child`() {
    let row = Row(spacing: .none) {
      Text("a")
      Row {}
      Text("b")
      Text("c")
    }
    .justify(.between)
    #expect(drawnText(row, columns: 10, rows: 1) == "a   b    c")
  }

  @Test
  func `a column's child whose basis is taller than its content gives rows back`() {
    let row = Row(alignment: .stretch, spacing: .sm) {
      Text("1\n2\n3\n4")
      Col(spacing: .none) {
        Text("A").basis(.fraction(1))
        Text("B1\nB2")
      }
    }
    assertInlineSnapshot(of: drawnText(row, columns: 20, rows: 4), as: .lines) {
      """
      1  A
      2
      3  B1
      4  B2
      """
    }
  }

  @Test
  func `a column that fits moves none of its children for their basis`() {
    let row = Row(alignment: .stretch, spacing: .sm) {
      Text("1\n2\n3\n4\n5\n6\n7\n8")
      Col(spacing: .none) {
        Text("A").basis(.fraction(0.5))
        Text("B1\nB2")
      }
    }
    assertInlineSnapshot(of: drawnText(row, columns: 20, rows: 8), as: .lines) {
      """
      1  A
      2
      3
      4
      5  B1
      6  B2
      7
      8
      """
    }
  }

  @Test
  func
    `a column's child whose basis is shorter than its content keeps its content's rows`()
  {
    let short = Row(alignment: .stretch, spacing: .sm) {
      Text("1\n2\n3\n4\n5")
      Col(spacing: .none) {
        Text("A").basis(.fraction(0.6))
        Text("B").basis(.fraction(0.6))
        Text("C")
      }
    }
    assertInlineSnapshot(of: drawnText(short, columns: 20, rows: 5), as: .lines) {
      """
      1  A
      2
      3  B
      4
      5  C
      """
    }
    let roomy = Row(alignment: .stretch, spacing: .sm) {
      Text("1\n2\n3\n4\n5")
      Col(spacing: .none) {
        Text("A").basis(.fraction(0.1))
        Text("B")
      }
    }
    assertInlineSnapshot(of: drawnText(roomy, columns: 20, rows: 5), as: .lines) {
      """
      1  A
      2  B
      3
      4
      5
      """
    }
  }

  @Test
  func `a row's fractional basis starts no lower than the child's least width`() {
    let row = Row(spacing: .none) {
      Text("a").basis(.fraction(0.2)).frame(minWidth: .characters(30))
      Text("b").basis(.fraction(0.2)).frame(minWidth: .characters(30))
      Text("c")
    }
    // 0.2 of 80 is 16 cells, below the least width of 30, so each child takes 30.
    #expect(
      drawnText(row, columns: 80, rows: 1)
        == "a\(String(repeating: " ", count: 29))b\(String(repeating: " ", count: 29))c")
  }

  @Test
  func `cards that shrink past their least width break no invariant`() async throws {
    for columns in [20, 40] {
      let found = try await violations(of: shrinkingCards, columns: columns, rows: 10)
      #expect(errors(in: found).isEmpty, "\(columns) columns: \(found)")
    }
  }
}
