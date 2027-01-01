import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = CardStyle.automatic
  var second = "abc"
}

@MainActor
@Suite
struct `Card styles` {
  @Test
  func `a style reaches the cards inside a card, and the nearest one wins`() {
    let view = Card("Outer") {
      Card("Inner") { Text("one") }
      Card("Ringed") { Text("two") }.cardStyle(.automatic)
    }
    .cardStyle(.bare)

    #expect(sentLooks(of: "card", in: view) == [.name("bare"), .name("bare"), nil])
    #expect(drawnText(view, columns: 20, rows: 10).filter { $0 == "╭" }.count == 1)
  }

  @Test
  func `what a card holds keeps its focus and its caret as the style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Card("Form") {
          Input(text: "one")
          Input(text: form.second).onChange { form.second = $0 }
        }
        .cardStyle(form.style)
      }, size: TerminalSize(columns: 30, rows: 9))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.home)
    let focused = graph.focusedIdentity

    for (style, typed) in [(CardStyle.bare, "Z"), (.automatic, "Y")] {
      let before = drawnText(of: graph, columns: 30, rows: 9)
      form.style = style
      graph.update()
      #expect(drawnText(of: graph, columns: 30, rows: 9) != before)
      #expect(graph.focusedIdentity == focused)
      press(.character(Character(typed)))
      graph.update()
    }

    #expect(focused != nil)
    #expect(form.second == "ZYabc")
  }

  @Test
  func `a card whose style changed draws as one that had it from the start`() {
    let form = Form()
    let size = TerminalSize(columns: 20, rows: 8)
    func graph(_ style: @escaping () -> CardStyle) -> ViewGraph {
      ViewGraph(
        root: {
          Box(title: "Outer") {
            Card("Rows") {
              ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                  ForEach(0..<9, id: \.self) { TextRows("row \($0)") }
                }
              }
            }
            .cardStyle(style())
          }
          .scrollIndicatorPlacement(.border)
        }, size: size)
    }
    func text(_ graph: ViewGraph) -> String {
      graph.update()
      return drawnText(of: graph, columns: size.columns, rows: size.rows)
    }
    let changing = graph { form.style }
    let ringed = text(changing)

    form.style = .bare
    #expect(text(changing) == text(graph { .bare }))
    #expect(text(changing) != ringed)

    form.style = .automatic
    #expect(text(changing) == ringed)
  }
}
