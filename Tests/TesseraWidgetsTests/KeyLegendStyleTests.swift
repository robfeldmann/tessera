import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = KeyLegendStyle.automatic
  var text = ""
}

/// The lines `graph`, a surface of `columns` by `rows`, draws now.
@MainActor
private func lines(of graph: ViewGraph, columns: Int, rows: Int) -> [String] {
  drawnText(of: graph, columns: columns, rows: rows)
    .split(separator: "\n", omittingEmptySubsequences: false)
    .map(String.init)
}

@MainActor
@Suite
struct `Key legend styles` {
  @Test
  func `a style reaches every legend under it, and the nearest one wins`() {
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          KeyLegend()
          Card("B") { KeyLegend() }
          KeyLegend().keyLegendStyle(.automatic)
        }
        .keyLegendStyle(.keycaps)
        .keyBinding("enter", label: "change") {}
      }, size: TerminalSize(columns: 40, rows: 8))

    let drawn = lines(of: graph, columns: 40, rows: 8).filter { $0.contains("change") }

    #expect(drawn.count == 3)
    #expect(drawn.first == " ⏎  change")
    #expect(drawn.dropFirst().first?.contains(" ⏎  change") == true)
    #expect(drawn.last == "⏎ change")
  }

  @Test(arguments: [
    (KeyLegendStyle.automatic, 40, "⏎ change · esc close"),
    (.automatic, 20, "⏎ change · esc close"),
    (.keycaps, 40, " ⏎  change   esc  close"),
    (.keycaps, 20, " ⏎  change"),
  ])
  func `a legend drops whole entries by the width its own style takes`(
    style: KeyLegendStyle, columns: Int, row: String
  ) {
    let graph = ViewGraph(
      root: {
        KeyLegend()
          .keyLegendStyle(style)
          .keyBinding("enter", label: "change", priority: 510) {}
          .keyBinding("escape", label: "close") {}
      }, size: TerminalSize(columns: columns, rows: 2))

    #expect(lines(of: graph, columns: columns, rows: 2).first == row)
  }

  @Test
  func `a change of style leaves focus and what was typed`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          Input(text: Binding(get: { form.text }, set: { form.text = $0 }))
          KeyLegend().keyLegendStyle(form.style)
        }
        .keyBinding("ctrl", "s", label: "save") {}
      }, size: TerminalSize(columns: 40, rows: 3))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
      graph.update()
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.character("a"))
    let focused = graph.focusedIdentity
    let automatic = drawnText(of: graph, columns: 40, rows: 3)

    form.style = .keycaps
    graph.update()

    #expect(drawnText(of: graph, columns: 40, rows: 3) != automatic)
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    press(.character("b"))
    #expect(form.text == "ab")
  }
}
