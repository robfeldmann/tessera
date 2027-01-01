import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Two cards side by side that may shrink, each no narrower than 30 cells.
@MainActor
private func shrinkingCards() -> some View {
  HStack(alignment: .top, spacing: .sm) {
    Card("Deploys") { TextRows("Three today, all green.") }
      .basis(.fraction(0.45)).grow().shrink().frame(minWidth: .characters(30))
    Card("Incidents") { TextRows("None open.") }
      .basis(.fraction(0.45)).grow().shrink().frame(minWidth: .characters(30))
  }
}

@MainActor
@Suite
struct `Layout kinds sizing` {
  @Test
  func `a kind's frame lays out its least and greatest sizes`() {
    let row = HStack(spacing: .none) {
      TextRows("ab").frame(minWidth: .characters(6))
      TextRows("0123456789").frame(maxWidth: .characters(4), maxHeight: .lines(1))
      TextRows("|")
    }
    assertInlineSnapshot(of: drawnText(row, columns: 20, rows: 2), as: .lines) {
      """
      ab    012…|

      """
    }
  }

  @Test
  func `a kind's frame resolves a fraction against the space it is offered`() {
    let row = HStack(spacing: .none) {
      TextRows("a")
    }
    .justify(.end)
    .frame(maxWidth: .fraction(0.5))
    #expect(drawnText(row, columns: 20, rows: 1) == "         a")
  }

  @Test
  func `the nearest frame's bound is the one laid out`() {
    let row = HStack(spacing: .none) {
      TextRows("a").frame(minWidth: .characters(3)).frame(minWidth: .characters(8))
      TextRows("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a  b")
  }

  @Test
  func `a growing child takes the row's spare room by its share`() {
    let row = HStack(spacing: .none) {
      TextRows("a").grow()
      TextRows("b").grow(2)
      TextRows("c")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a   b    c")
  }

  @Test
  func `a child that does not shrink keeps its width when the row lacks room`() {
    let row = HStack(spacing: .none) {
      TextRows("aaaaaa").lineLimit(1)
      TextRows("bbbbbb").lineLimit(1).shrink(0)
    }
    #expect(drawnText(row, columns: 8, rows: 1) == "a…bbbbbb")
  }

  @Test
  func
    `a child whose basis is a fraction starts from that share of a row that does not wrap`()
  {
    let row = HStack(spacing: .none) {
      TextRows("aaaaaaaaaaaa").lineLimit(1).basis(.fraction(0.5))
      TextRows("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "aaaaaaaaa…b")
  }

  @Test
  func `a child whose basis is its content keeps its width when the row lacks room`() {
    let row = HStack(spacing: .none) {
      TextRows("aaaaaa").lineLimit(1).basis(.content)
      TextRows("bbbbbb").lineLimit(1)
    }
    #expect(drawnText(row, columns: 8, rows: 1) == "aaaaaab…")
  }

  @Test
  func `a stretching row gives each column its height`() {
    let row = HStack(spacing: .sm) {
      VStack {
        TextRows("top")
        TextRows("bottom")
      }
      .justify(.between)
      VStack {
        TextRows("1")
        TextRows("2")
        TextRows("3")
        TextRows("4")
      }
    }
    .stretchingChildren()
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
    let row = HStack(spacing: .sm) {
      TextRows("a")
      HStack {}
      TextRows("b")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a  b")
  }

  @Test
  func `a column given a least height spreads its children by its justification`() {
    let column = VStack {
      TextRows("a")
      TextRows("b")
    }
    .justify(.between)
    .frame(minHeight: .lines(4))
    #expect(drawnText(column, columns: 4, rows: 6) == "a\n\n\nb\n\n")
  }

  @Test
  func `a growing column in a column spreads its children over its share`() {
    let column = VStack(spacing: .none) {
      VStack {
        TextRows("a")
        TextRows("b")
      }
      .justify(.end)
      .grow()
      TextRows("end")
    }
    .frame(minHeight: .lines(5))
    #expect(drawnText(column, columns: 4, rows: 6) == "\n\na\nb\nend\n")
  }

  @Test
  func `a column given no height gives its growing children nothing`() {
    let column = VStack(spacing: .none) {
      TextRows("a").grow()
      TextRows("b")
    }
    #expect(drawnText(column, columns: 4, rows: 4) == "a\nb\n\n")
  }

  @Test
  func `a justified column given no height hugs its children`() {
    let column = VStack {
      TextRows("a")
      TextRows("b")
    }
    .justify(.between)
    #expect(drawnText(column, columns: 4, rows: 4) == "a\nb\n\n")
  }

  @Test
  func `a stretched column gives its children its width`() {
    let justified = VStack {
      HStack(spacing: .none) {
        TextRows("a")
        TextRows("b")
      }
      .justify(.between)
      TextRows("wide text")
    }
    .stretchingChildren()
    let drawn = drawnText(justified, columns: 20, rows: 2)
    #expect(drawn == "a                  b\nwide text")
    let growing = VStack {
      HStack(spacing: .none) {
        TextRows("a")
        HStack {}.grow()
        TextRows("b")
      }
    }
    #expect(drawnText(growing, columns: 20, rows: 1) == "a                  b")
  }

  @Test
  func `a fraction bound in a row is of the row's width`() {
    let greatest = HStack(spacing: .none) {
      TextRows("abcdefgh").frame(maxWidth: .fraction(0.5))
      TextRows("|")
    }
    #expect(drawnText(greatest, columns: 20, rows: 1) == "abcdefgh|")
    let least = HStack(spacing: .none) {
      TextRows("ab").frame(minWidth: .fraction(0.5))
      TextRows("|")
    }
    #expect(drawnText(least, columns: 20, rows: 1) == "ab        |")
  }

  @Test
  func `a fraction bound in a row fills the share it is cut to`() {
    let half = Extent.fraction(0.5)
    let row = HStack(spacing: .none) {
      TextRows(String(repeating: "a", count: 20)).lineLimit(1).frame(maxWidth: half)
      TextRows(String(repeating: "b", count: 20)).lineLimit(1).frame(maxWidth: half)
      TextRows(String(repeating: "c", count: 30)).lineLimit(1)
      TextRows("|").shrink(0)
    }
    let drawn = drawnText(row, columns: 11, rows: 1)
    #expect(drawn.count == 11)
    #expect(!drawn.contains(" "))
  }

  @Test
  func `an empty child sized by a fraction takes its share of the row`() {
    let row = HStack(spacing: .none) {
      TextRows("a")
      HStack {}.frame(minWidth: .fraction(0.5))
      TextRows("b")
    }
    #expect(drawnText(row, columns: 20, rows: 1) == "a          b")
  }

  @Test
  func `a frame clips its view to its greatest size wherever it is placed`() {
    let text = TextRows("abcdefghijkl").frame(maxWidth: .characters(4))
    #expect(drawnText(text, columns: 20, rows: 3) == "abcd\nefgh\nijkl")
    let column = VStack {
      TextRows("1")
      TextRows("2")
      TextRows("3")
      TextRows("4")
    }
    .frame(maxHeight: .lines(2))
    #expect(drawnText(column, columns: 4, rows: 4) == "1\n2\n\n")
  }

  @Test
  func `a frame's greatest bounds wait for a kind a fallback box draws`() {
    let card = Fixture("c") {
      TextRows("1")
      TextRows("2")
      TextRows("3")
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
        TextRows("1")
        TextRows("2")
        TextRows("3")
      }
    }
    .frame(maxHeight: .lines(3))
    #expect(drawnRows(stacked, columns: 12, rows: 6) == 3)
    let padded = Fixture("c") {
      TextRows("1")
      TextRows("2")
      TextRows("3")
    }
    .padding(0)
    .frame(maxHeight: .lines(3))
    #expect(drawnRows(padded, columns: 12, rows: 6) == 3)
  }

  @Test
  func `a frame's least bounds lay out on a kind a fallback box draws`() {
    let column = VStack {
      Fixture("c") {
        TextRows("1")
      }
      .frame(minHeight: .lines(5))
      TextRows("|")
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
    let justified = HStack(spacing: .sm) {
      TextRows("a")
      HStack {}.justify(.end)
      TextRows("b")
    }
    #expect(drawnText(justified, columns: 10, rows: 1) == "a  b")
    let stretched = HStack(spacing: .sm) {
      TextRows("a")
      VStack {}
      TextRows("b")
    }
    .stretchingChildren()
    #expect(drawnText(stretched, columns: 10, rows: 1) == "a  b")
    let emptyText = HStack(spacing: .sm) {
      TextRows("a")
      TextRows("")
      TextRows("b")
    }
    #expect(drawnText(emptyText, columns: 10, rows: 1) == "a    b")
  }

  @Test
  func `a row that cannot shrink takes no more than it is offered`() {
    let column = VStack(alignment: .trailing) {
      TextRows("right")
      HStack(spacing: .none) {
        TextRows("aaaa").shrink(0)
        TextRows("bbbb").shrink(0)
      }
    }
    #expect(drawnText(column, columns: 6, rows: 2) == " right\naaaabb")
  }

  @Test
  func
    `a short row keeps its shortest text whole, and the longer ones share the rest`()
  {
    let row = HStack(spacing: .none) {
      TextRows("aaaaaa").lineLimit(1)
      TextRows("bbbbbb").lineLimit(1)
      TextRows("cc").lineLimit(1)
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "aaa…bbb…cc")
    #expect(drawnText(row, columns: 11, rows: 1) == "aaaa…bbb…cc")
  }

  @Test
  func `a growing text that wraps leaves what follows it at the edge`() {
    let row = HStack(spacing: 1) {
      TextRows("aaaa bbbb").grow()
      TextRows("end").shrink(0)
    }
    #expect(drawnText(row, columns: 12, rows: 2) == "aaaa     end\nbbbb")
  }

  @Test
  func `a child as tall as its column leaves a scroll view beside it its rows`() {
    let column = VStack {
      TextRows("fills").frame(minHeight: .fraction(1), maxHeight: .fraction(1))
      ScrollView {
        TextRows("one")
        TextRows("two")
      }
    }
    #expect(drawnText(column, columns: 5, rows: 4) == "fills\n\none\ntwo")
  }

  @Test
  func `growing children share the spare room with nothing lost to rounding`() {
    let row = HStack(spacing: .none) {
      TextRows("a").grow()
      TextRows("b").grow()
      TextRows("c").grow()
    }
    #expect(drawnText(row, columns: 13, rows: 1) == "a    b   c")
  }

  @Test
  func `a row justified between skips an empty child`() {
    let row = HStack(spacing: .none) {
      TextRows("a")
      HStack {}
      TextRows("b")
      TextRows("c")
    }
    .justify(.between)
    #expect(drawnText(row, columns: 10, rows: 1) == "a   b    c")
  }

  @Test
  func `a column's child whose basis is taller than its content gives rows back`() {
    let row = HStack(spacing: .sm) {
      TextRows("1\n2\n3\n4")
      VStack(spacing: .none) {
        TextRows("A").basis(.fraction(1))
        TextRows("B1\nB2")
      }
    }
    .stretchingChildren()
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
    let row = HStack(spacing: .sm) {
      TextRows("1\n2\n3\n4\n5\n6\n7\n8")
      VStack(spacing: .none) {
        TextRows("A").basis(.fraction(0.5))
        TextRows("B1\nB2")
      }
    }
    .stretchingChildren()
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
    let short = HStack(spacing: .sm) {
      TextRows("1\n2\n3\n4\n5")
      VStack(spacing: .none) {
        TextRows("A").basis(.fraction(0.6))
        TextRows("B").basis(.fraction(0.6))
        TextRows("C")
      }
    }
    .stretchingChildren()
    assertInlineSnapshot(of: drawnText(short, columns: 20, rows: 5), as: .lines) {
      """
      1  A
      2
      3  B
      4
      5  C
      """
    }
    let roomy = HStack(spacing: .sm) {
      TextRows("1\n2\n3\n4\n5")
      VStack(spacing: .none) {
        TextRows("A").basis(.fraction(0.1))
        TextRows("B")
      }
    }
    .stretchingChildren()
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
    let row = HStack(spacing: .none) {
      TextRows("a").basis(.fraction(0.2)).frame(minWidth: .characters(30))
      TextRows("b").basis(.fraction(0.2)).frame(minWidth: .characters(30))
      TextRows("c")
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
