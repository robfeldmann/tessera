import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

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
      measured(row, ProposedSize(width: 8, height: nil))
        == TerminalSize(columns: 8, rows: 3))
    // Offered no width, the row is as long as the widest of its children's least widths.
    // Text's is zero, so the three children share one empty line.
    #expect(
      measured(row, ProposedSize(width: 0, height: nil))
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
      measured(row, ProposedSize(width: 30, height: height)).rows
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
    #expect(measured(plain, proposal) == TerminalSize(columns: 12, rows: 1))
    #expect(measured(plain.justify(.end), proposal) == TerminalSize(columns: 20, rows: 1))
    let fractional = Row(spacing: .xs) {
      Text("aaaa").basis(.fraction(0.5))
      Text("bbbb").basis(.fraction(0.5))
      Text("cc")
    }
    .wrap()
    #expect(measured(fractional, proposal) == TerminalSize(columns: 20, rows: 2))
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

  /// What `view` measures under `proposal`.
  private func measured(_ view: some View, _ proposal: ProposedSize) -> TerminalSize {
    let measurement = Measurement()
    let probe = MeasuringProbe(proposal: proposal, measurement: measurement)
    _ = drawnText(probe { view }, columns: 40, rows: 10)
    return measurement.size
  }
}

/// The size a ``MeasuringProbe``'s child last measured.
private final class Measurement {
  var size = TerminalSize(columns: 0, rows: 0)
}

/// Measures its one child under `proposal`.
private struct MeasuringProbe: Layout {
  let proposal: ProposedSize
  let measurement: Measurement

  func sizeThatFits(_ offered: ProposedSize, subviews: Subviews) -> TerminalSize {
    measurement.size = subviews[0].sizeThatFits(proposal)
    return measurement.size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {}
}
