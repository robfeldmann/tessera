import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = InputStyle.automatic
  var text = "draft"
}

@MainActor
@Suite
struct `Input styles` {
  @Test
  func `a style reaches every input under it, and the nearest one wins`() {
    let view = VStack {
      Input(text: "a")
      Card("B") { Input(text: "c") }
      Input(text: "d").inputStyle(.well)
      Input(text: "e").inputStyle(.automatic)
    }
    .inputStyle(.field)

    #expect(
      sentLooks(of: "input", in: view) == [
        .name("field"), .name("field"), .name("well"), nil,
      ])
  }

  @Test(arguments: [
    (InputStyle.automatic, nil, 1), (.well, "well", 1), (.field, "field", 3),
  ])
  func `an input is drawn in the look it is sent as`(
    style: InputStyle, sent: String?, rows: Int
  ) {
    let view = Input(text: "draft").inputStyle(style)

    #expect(sentLooks(of: "input", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 30, rows: 5)
    #expect(drawn.split(separator: "\n").count == rows)
    #expect(drawn.contains("┏") == (style == .field))
  }

  @Test(arguments: [InputStyle.automatic, .field], [40, 12])
  func `a press and a key on a styled input edit the text drawn there`(
    style: InputStyle, columns: Int
  ) throws {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Input(text: Binding(get: { form.text }, set: { form.text = $0 }))
          .inputStyle(style)
      }, size: TerminalSize(columns: columns, rows: 5))
    let lines = drawnText(of: graph, columns: columns, rows: 5)
      .split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("draft") })
    let column = try #require(Array(lines[row]).firstIndex(of: "a"))
    let position = TerminalPosition(column: column, row: row)

    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      graph.layoutIfNeeded()
    }
    _ = graph.dispatch(.key(Key(code: .character("!"))))

    #expect(form.text == "dr!aft")
  }

  @Test
  func `an input keeps its focus and its caret as the style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Input(text: Binding(get: { form.text }, set: { form.text = $0 }))
          .inputStyle(form.style)
      }, size: TerminalSize(columns: 30, rows: 5))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
      graph.update()
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.left)
    press(.left)
    let focused = graph.focusedIdentity
    let automatic = drawnText(of: graph, columns: 30, rows: 5)

    form.style = .field
    graph.update()

    #expect(drawnText(of: graph, columns: 30, rows: 5) != automatic)
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    press(.character("!"))
    #expect(form.text == "dra!ft")
  }
}
