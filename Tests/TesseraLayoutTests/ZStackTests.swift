import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@MainActor
struct ZStackTests {
  @Test
  func `a later child paints over the cells it shares with an earlier one`() {
    let stack = ZStack {
      TextRows("status")
      TextRows("OK").frame(width: 2)
    }

    #expect(drawnRows(stack, columns: 8, rows: 1) == ["OKatus"])
  }

  @Test
  func `an empty ZStack reports no size`() {
    #expect(
      measuredSize(ZStack {}, ProposedSize(width: nil, height: nil))
        == TerminalSize(columns: 0, rows: 0))
  }

  @Test
  func `a ZStack is as wide and as tall as its largest children`() {
    let stack = ZStack {
      TextRows("status")
      TextRows("a\nb\nc")
    }

    #expect(
      measuredSize(stack, ProposedSize(width: nil, height: nil))
        == TerminalSize(columns: 6, rows: 3))
  }

  @Test
  func `layout priority does not change which child of a ZStack shows`() {
    let stack = ZStack {
      TextRows("A").layoutPriority(9)
      TextRows("B")
    }

    #expect(drawnRows(stack, columns: 2, rows: 1) == ["B"])
  }
}
