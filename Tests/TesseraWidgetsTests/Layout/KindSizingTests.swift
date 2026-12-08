import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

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
      ab    0123|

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
  func `a child's fraction basis is its start width in the row`() {
    let row = Row(spacing: .none) {
      Text("a").basis(.fraction(0.5))
      Text("b")
    }
    #expect(drawnText(row, columns: 10, rows: 1) == "a    b")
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
}
