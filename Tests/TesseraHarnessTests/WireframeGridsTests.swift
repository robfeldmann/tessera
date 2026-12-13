import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness

struct WireframeGridsTests {
  private let page = """
    ---
    status: implemented
    ---

    ```wireframe 4x1 id=word
    mark
    ```

    ```text
    ── chars ──
    mark
    ── style ──
    kkkk
    ── legend ──
    k  fg=accent bg=faint(accent) -- mark
    ```

    The same wireframe in monochrome (`NO_COLOR`):

    ```text
    ── chars ──
    mark
    ── style ──
    kkkk
    ── legend ──
    k  reverse -- mark
    ```
    """

  private func cell(_ character: Character, reverse: Bool = false) -> RenderedCell {
    RenderedCell(
      character: character, foreground: .default, background: .default, bold: false,
      dim: false, italic: false, reverse: reverse, strikethrough: false,
      underlineStyle: .none)
  }

  private func screen(reverse: Bool, drawsNoColor: Bool) -> ScreenGrid {
    ScreenGrid(
      ScreenSnapshot(
        cells: [Array("mark").map { cell($0, reverse: reverse) }],
        cursor: TerminalPosition(column: 0, row: 0)),
      drawsNoColor: drawsNoColor)
  }

  @Test
  func `a later monochrome grid leaves the colour grid in place`() throws {
    let wireframe = try Wireframe.parse(page, path: "page.md").wireframe("word")

    #expect(wireframe.styled?.legend["k"] == ["fg=accent", "bg=faint(accent)"])
    #expect(wireframe.monochrome?.legend["k"] == ["reverse"])
  }

  @Test
  func `a screen drawn with no colour is held to the monochrome grid`() throws {
    let wireframe = try Wireframe.parse(page, path: "page.md").wireframe("word")

    #expect(
      wireframe.difference(
        from: screen(reverse: true, drawsNoColor: true), column: 0, row: 0,
        isWholeScreen: true) == nil)
    let plain = wireframe.difference(
      from: screen(reverse: false, drawsNoColor: true), column: 0, row: 0,
      isWholeScreen: true)
    #expect(plain?.expected == "reverse")
    #expect(plain?.actual == "default")
  }

  @Test
  func `a coloured screen without the probe theme is refused the colour grid`() throws {
    let wireframe = try Wireframe.parse(page, path: "page.md").wireframe("word")

    let difference = wireframe.difference(
      from: screen(reverse: false, drawsNoColor: false), column: 0, row: 0,
      isWholeScreen: true)
    #expect(difference?.expected == "(styled grid)")
  }
}
