import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The drawing the page is in, which a program changes while it runs.
private final class Page {
  var drawing = KindLooksDrawing.terminal
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Kind looks drawing` {
  @Test
  func `changing the drawing leaves focus where it is`() {
    let page = Page()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Toggle(isOn: false)
          Toggle(isOn: false)
        }
        .kindLooksDrawing(page.drawing)
      }, size: TerminalSize(columns: 20, rows: 4))
    graph.layoutIfNeeded()
    let first = graph.focusedIdentity
    _ = graph.dispatch(.key(Key(code: .tab)))
    graph.layoutIfNeeded()
    let second = graph.focusedIdentity
    #expect(second != nil)
    #expect(second != first)

    for drawing in [KindLooksDrawing.noColor, .ascii, .terminal] {
      graph.beginStep()
      page.drawing = drawing
      graph.update()
      graph.layoutIfNeeded()

      #expect(graph.focusedIdentity == second, "in \(drawing)")
    }
  }
}
