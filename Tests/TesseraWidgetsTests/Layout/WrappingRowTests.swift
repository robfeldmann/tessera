import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// Two cards side by side where a line holds both, each at least 36 columns wide.
@MainActor
private func cards() -> some View {
  Row(alignment: .start, spacing: .sm) {
    Card("Deploys") { Text("Three today, all green.") }
      .basis(.fraction(0.45)).grow().frame(minWidth: .characters(36))
    Card("Incidents") { Text("None open.") }
      .basis(.fraction(0.45)).grow().frame(minWidth: .characters(36))
  }
  .wrap()
}

/// A view that draws a run of `glyph` as wide as the widest of its `steps` the offered
/// width holds, as a group does that drops its last children to fit.
private struct Stepped: LeafView {
  let glyph: Character
  let steps: [Int]

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = steps.last { $0 <= (proposal.width ?? .max) } ?? 0
    return TerminalSize(columns: width, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: glyph, count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0),
      style: Style()
    )
  }
}

@MainActor
@Suite
struct `Shrinking row` {
  @Test
  func `a child that draws less than its share leaves no hole`() {
    let row = Row(spacing: .sm) {
      Text("aaaaaaaaaa").lineLimit(1)
      Stepped(glyph: "b", steps: [3, 7, 14])
      Text("cccccccccc").lineLimit(1)
    }
    // 30 columns less two gaps leave 26 for children that want 34. The middle one is given
    // 11 and draws 7, so it keeps 7; the first and the last share the 19 left, the first
    // taking the odd cell.
    #expect(drawnText(row, columns: 30, rows: 1) == "aaaaaaaaaa  bbbbbbb  cccccccc…")
  }

  @Test
  func `the row takes what its children draw`() {
    let row = Row(spacing: .sm) {
      Stepped(glyph: "a", steps: [3, 7, 14])
      Stepped(glyph: "b", steps: [3, 7, 14])
    }
    // Each is given 9 of the 18 columns and draws 7, so the row is 16 wide, not 20.
    #expect(drawnText(row, columns: 20, rows: 1) == "aaaaaaa  bbbbbbb")
    #expect(
      measuredSize(row, ProposedSize(width: 20, height: nil))
        == TerminalSize(columns: 16, rows: 1))
  }
}

@MainActor
@Suite
struct `Wrapping row` {
  @Test
  func `a fractional basis sets how many children fit a line`() {
    let row = Row(spacing: .none) {
      Text("a").basis(.fraction(0.5))
      Text("b").basis(.fraction(0.5))
      Text("c").basis(.fraction(0.5))
    }
    .wrap()
    #expect(drawnText(row, columns: 10, rows: 2) == "a    b\nc")
  }

  @Test
  func `growing children share their line's spare room, odd cells included`() {
    let row = Row(spacing: .none) {
      Text("a").grow()
      Text("b").grow()
      Text("ccccccc")
      Text("d").grow(2)
      Text("e").grow()
    }
    .wrap()
    // The first line leaves 5 cells, shared 3 to 2, the second none, and the third 5,
    // shared 4 to 1.
    #expect(drawnText(row, columns: 7, rows: 3) == "a   b\nccccccc\nd    e")
  }

  @Test
  func `a child wider than the row is cut to it on its own line`() {
    let row = Row(spacing: .none) {
      Text("a")
      Text("abcdefghijkl").lineLimit(1)
      Text("b")
    }
    .wrap()
    #expect(drawnText(row, columns: 8, rows: 3) == "a\nabcdefg…\nb")
    #expect(
      measuredSize(row, ProposedSize(width: 8, height: nil))
        == TerminalSize(columns: 8, rows: 3))
    // Offered no width, the row is as long as the widest of its children's least widths.
    // Text's is zero, so the three children share one empty line.
    #expect(
      measuredSize(row, ProposedSize(width: 0, height: nil))
        == TerminalSize(columns: 0, rows: 1))
  }

  @Test
  func `an empty child that does not grow takes no room and no gap`() {
    let row = Row(spacing: .sm) {
      Text("a")
      Row {}
      Text("b")
    }
    .wrap()
    #expect(drawnText(row, columns: 10, rows: 1) == "a  b")
  }

  @Test
  func `justify between spreads each line on its own`() {
    let row = Row(spacing: .none) {
      Text("aaaa")
      Text("b")
      Text("cccc")
      Text("dd")
    }
    .justify(.between)
    .wrap()
    #expect(drawnText(row, columns: 8, rows: 2) == "aaaa   b\ncccc  dd")
  }

  @Test
  func `a wrapping row offered fewer rows than its lines takes the rows offered`() {
    let row = Row(spacing: .none) {
      ForEach((1...8).map { "word\($0)-abcde" }, id: \.self) { Text($0) }
    }
    .wrap()
    let rows = [nil, 0, 1, 2, 3, 5].map { height in
      measuredSize(row, ProposedSize(width: 30, height: height)).rows
    }
    // Offered none, it answers with its four lines, as a stack does with its least.
    #expect(rows == [4, 4, 1, 2, 3, 4])
    #expect(
      drawnText(row, columns: 30, rows: 2)
        == "word1-abcdeword2-abcde\nword3-abcdeword4-abcde")
  }

  @Test
  func `lines are a gap apart and a child that would cross the gap breaks before it`() {
    let row = Row(spacing: .sm) {
      Text("a").basis(.fraction(0.5))
      Text("b").basis(.fraction(0.5))
      Text("c").basis(.fraction(0.5))
    }
    .wrap()
    #expect(drawnText(row, columns: 10, rows: 5) == "a\n\nb\n\nc")
  }

  @Test
  func `a child that exactly fills the line stays on it`() {
    let row = Row(spacing: .xs) {
      Text("aaaa")
      Text("bbb")
      Text("c")
    }
    .wrap()
    #expect(drawnText(row, columns: 8, rows: 2) == "aaaa bbb\nc")
  }

  @Test
  func `a wrapping row is its longest line unless it fills the length offered`() {
    let proposal = ProposedSize(width: 20, height: nil)
    let plain = Row(spacing: .xs) {
      Text("aaaa")
      Text("bbbb")
      Text("cc")
    }
    .wrap()
    #expect(measuredSize(plain, proposal) == TerminalSize(columns: 12, rows: 1))
    #expect(
      measuredSize(plain.justify(.end), proposal) == TerminalSize(columns: 20, rows: 1))
    let fractional = Row(spacing: .xs) {
      Text("aaaa").basis(.fraction(0.5))
      Text("bbbb").basis(.fraction(0.5))
      Text("cc")
    }
    .wrap()
    #expect(measuredSize(fractional, proposal) == TerminalSize(columns: 20, rows: 2))
  }

  @Test
  func `a fractional basis starts no lower than the child's least width`() {
    let row = Row(alignment: .start, spacing: .sm) {
      Text("a").basis(.fraction(0.45)).grow().frame(minWidth: .characters(36))
      Text("b").basis(.fraction(0.45)).grow().frame(minWidth: .characters(36))
    }
    .wrap()
    // At 40 columns 0.45 is 18 cells, below the least width of 36, so the second child
    // starts the next line; at 80, 36 and 36 fit a line and share the 6 left.
    #expect(drawnText(row, columns: 40, rows: 3) == "a\n\nb")
    #expect(
      drawnText(row, columns: 80, rows: 1) == "a\(String(repeating: " ", count: 40))b")
  }

  @Test
  func `a child whose least width passes the row is offered its least width`() {
    let row = Row(spacing: .none) {
      Text("abcdefghijkl").frame(minWidth: .characters(6))
    }
    .wrap()
    // Offered its least width, the text wraps in 6 columns, and the row cuts it at 4.
    #expect(drawnText(row, columns: 4, rows: 2) == "abcd\nghij")
    #expect(
      measuredSize(row, ProposedSize(width: 4, height: nil))
        == TerminalSize(columns: 4, rows: 2))
  }

  @Test
  func `side-by-side cards that stack break no invariant at any width`() async throws {
    for columns in [80, 40, 20] {
      let found = try await violations(of: cards, columns: columns, rows: 10)
      #expect(errors(in: found).isEmpty, "\(columns) columns: \(found)")
    }
  }

  @Test
  func `a fractional basis starts no lower than a fractional least width`() {
    let row = Row(spacing: .sm) {
      Text("a").basis(.fraction(0.2)).frame(minWidth: .fraction(0.45))
      Text("b").basis(.fraction(0.2)).frame(minWidth: .fraction(0.45))
      Text("c").basis(.fraction(0.2)).frame(minWidth: .fraction(0.45))
    }
    .wrap()
    // 0.2 of 40 is 8 cells, but 0.45 is 18, so two children fill a line.
    #expect(
      drawnText(row, columns: 40, rows: 3)
        == "a\(String(repeating: " ", count: 19))b\n\nc")
  }

  @Test
  func `stretch makes a line's children as tall as the line`() {
    let row = Row(alignment: .stretch, spacing: .none) {
      Text("a")
      Col {
        Text("x")
        Text("y")
        Text("z")
      }
      Col { Text("q") }.justify(.end)
    }
    .wrap()
    #expect(drawnText(row, columns: 8, rows: 3) == "ax\n y\n zq")
  }
}
