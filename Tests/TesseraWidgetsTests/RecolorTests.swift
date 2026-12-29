import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTestSupport
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A button under a recolouring of its cells.
@MainActor
private final class CoveredButton: @MainActor Application {
  var presses = 0

  var body: some View {
    ZStack(alignment: .topLeading) {
      Button("press") { self.presses += 1 }
      Recolor(.disabled)
    }
  }

  func apply(_ event: InputEvent) {}
}

private func roles(depth: ColorCapability = .unknown) -> StyleRoles {
  var roles = StyleRoles(TerminalColorInputs(depth: depth))
  if depth != .noColor {
    roles.override(.disabled, with: Style(foreground: .ansi(.blue)))
  }
  return roles
}

private func draw(
  _ buffer: inout Buffer,
  _ body: (borrowing Frame) -> Void
) {
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      body(Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
}

@MainActor
struct RecolorTests {
  @Test
  func `text and a border under it take the role and cells beside it are untouched`() {
    let red = Style(foreground: .ansi(.red), background: .ansi(.green))
    let size = TerminalSize(columns: 8, rows: 3)
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          HStack(alignment: .top, spacing: 0) {
            TextRows("ab", style: red).border()
            TextRows("cd", style: red)
          }
          Recolor(.disabled).frame(width: 4, height: 3)
        }
        .environment(\.styleRoles, roles())
      },
      size: size
    )
    var buffer = Buffer(size: size)
    draw(&buffer) { graph.render(into: $0) }

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      ┌{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ─{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ─{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ┐{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} c{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bg=ansi(TesseraTerminalANSI.ANSIColor.green)} d{fg=ansi(TesseraTerminalANSI.ANSIColor.red),bg=ansi(TesseraTerminalANSI.ANSIColor.green)} · ·
      │{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} a{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} b{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} │{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} · · · ·
      └{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ─{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ─{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} ┘{fg=ansi(TesseraTerminalANSI.ANSIColor.blue)} · · · ·
      """
    }
  }

  @Test
  func `a press on its cells reaches what is under it`() {
    let app = CoveredButton()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 12, rows: 1))
    graph.layoutIfNeeded()
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = Step.run(
        app,
        graph: graph,
        event: .mouse(
          MouseEvent(kind: kind, position: TerminalPosition(column: 2, row: 0))),
        isolation: MainActor.shared
      )
    }

    #expect(app.presses == 1)
  }

  @Test
  func `a wide glyph follows its first cell`() {
    let red = Style(foreground: .ansi(.red))
    var buffer = Buffer(size: TerminalSize(columns: 6, rows: 1))
    buffer.write("界x界", at: TerminalPosition(column: 0, row: 0), style: red)

    // Starts on the second cell of the first glyph and ends on the first of the last.
    draw(&buffer) { frame in
      frame.withRenderRegion(
        in: Rect(
          origin: TerminalPosition(column: 1, row: 0),
          size: TerminalSize(columns: 3, rows: 1))
      ) { $0.restyle(Style(attributes: .dim)) }
    }

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      界{fg=ansi(TesseraTerminalANSI.ANSIColor.red)} ◌{fg=ansi(TesseraTerminalANSI.ANSIColor.red)} x{dim} 界{dim} ◌{dim} ·
      """
    }
  }

  @Test
  func `a space has no ink, so it takes the default style and not the colour`() {
    var buffer = Buffer(size: TerminalSize(columns: 3, rows: 1))
    buffer.write("a b", at: TerminalPosition(column: 0, row: 0), style: Style())

    buffer.restyle(Style(attributes: .dim))

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      a{dim}   b{dim}
      """
    }
  }

  @Test
  func `without colour a fill only shape draws without it and a link stays`() throws {
    var fill = Style(background: .ansi(.blue))
    fill.fillEnd = .openingBracket
    var buffer = Buffer(size: TerminalSize(columns: 3, rows: 1))
    buffer.write(" ", at: TerminalPosition(column: 0, row: 0), style: fill)
    buffer.write(
      "a",
      at: TerminalPosition(column: 1, row: 0),
      style: Style(
        attributes: .reverse, hyperlink: try Hyperlink(uri: "https://a.example"))
    )

    draw(&buffer) { frame in
      let bounds = Rect(
        origin: TerminalPosition(column: 0, row: 0), size: frame.size)
      frame.withRenderRegion(in: bounds) {
        $0.restyle(roles(depth: .noColor)[.secondary])
      }
    }

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      [{dim} a{dim,link=https://a.example} ·
      """
    }
  }
}
