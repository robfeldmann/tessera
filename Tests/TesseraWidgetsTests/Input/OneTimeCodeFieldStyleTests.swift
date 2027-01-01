import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = OneTimeCodeFieldStyle.automatic
  var text = "481"
}

@MainActor
@Suite
struct `OneTimeCodeField styles` {
  @Test
  func `a style reaches every code under it, and the nearest one wins`() {
    let view = VStack {
      OneTimeCodeField(text: "1")
      Card("B") { OneTimeCodeField(text: "2") }
      OneTimeCodeField(text: "3").oneTimeCodeFieldStyle(.joined)
      OneTimeCodeField(text: "4").oneTimeCodeFieldStyle(.automatic)
    }
    .oneTimeCodeFieldStyle(.underline)

    #expect(
      sentLooks(of: "otp", in: view) == [
        .name("underline"), .name("underline"), .name("joined"), nil,
      ])
  }

  @Test(arguments: [
    (OneTimeCodeFieldStyle.automatic, nil, 3), (.cells, "cells", 3),
    (.joined, "joined", 3),
    (.underline, "underline", 2),
  ])
  func `a code is drawn in the look it is sent as`(
    style: OneTimeCodeFieldStyle, sent: String?, rows: Int
  ) {
    let view = OneTimeCodeField(text: "481").oneTimeCodeFieldStyle(style)

    #expect(sentLooks(of: "otp", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 5)
    #expect(drawn.split(separator: "\n").count == rows)
    #expect(drawn.contains("┬") == (style == .joined))
  }

  @Test(
    arguments: [OneTimeCodeFieldStyle.automatic, .joined, .underline], [40, 15])
  func `a press and a key on a styled code reach the cell drawn there`(
    style: OneTimeCodeFieldStyle, columns: Int
  ) throws {
    let form = Form()
    var cells: [Int] = []
    let graph = ViewGraph(
      root: {
        OneTimeCodeField(text: Binding(get: { form.text }, set: { form.text = $0 }))
          .onAction { cells.append($1) }
          .oneTimeCodeFieldStyle(style)
      }, size: TerminalSize(columns: columns, rows: 5))
    let lines = drawnText(of: graph, columns: columns, rows: 5)
      .split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("8") })
    let column = try #require(Array(lines[row]).firstIndex(of: "8"))
    let position = TerminalPosition(column: column, row: row)

    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      graph.layoutIfNeeded()
    }
    _ = graph.dispatch(.key(Key(code: .character("5"))))

    #expect(cells == [1])
    #expect(form.text == "451")
  }

  @Test
  func `a code keeps its focus and its active cell as the style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        OneTimeCodeField(text: Binding(get: { form.text }, set: { form.text = $0 }))
          .oneTimeCodeFieldStyle(form.style)
      }, size: TerminalSize(columns: 40, rows: 5))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
      graph.update()
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.left)
    let focused = graph.focusedIdentity
    let automatic = drawnText(of: graph, columns: 40, rows: 5)

    form.style = .underline
    graph.update()

    #expect(drawnText(of: graph, columns: 40, rows: 5) != automatic)
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    press(.character("5"))
    #expect(form.text == "485")
  }
}
