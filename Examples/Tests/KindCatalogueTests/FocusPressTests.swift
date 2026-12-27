import KindCatalogue
import Tessera
import TesseraCore
@_spi(Kinds) import TesseraWidgets
import Testing

/// A program with a focus value.
private final class Page {
  var focus: String? = "list"
  var writes: [String?] = []

  var binding: Binding<String?> {
    Binding(
      get: { self.focus },
      set: {
        self.writes.append($0)
        self.focus = $0
      })
  }
}

@MainActor
@Suite
struct FocusPressTests {
  /// A view that takes focus and declines a press has its name set and taken back.
  @Test
  func `no kind that takes focus declines the first press on it`() {
    for state in Catalogue.states {
      var (page, graph) = open(state)
      for row in 1..<24 {
        for column in stride(from: 0, to: 60, by: 15) {
          _ = graph.dispatch(
            .mouse(
              MouseEvent(
                kind: .press(.left), position: TerminalPosition(column: column, row: row))
            ))
          #expect(
            page.writes.count <= 1, "\(state.kind), \(state.name): \(column), \(row)")
          if !page.writes.isEmpty || page.focus != "list" {
            (page, graph) = open(state)
          }
        }
      }
    }
  }

  /// `state` under a list that has the focus.
  private func open(_ state: KindState) -> (Page, ViewGraph) {
    let page = Page()
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          List {
            Item("one")
          }
          .focused(page.binding, equals: "list")
          state.view().focused(page.binding, equals: "kind")
        }
      }, size: TerminalSize(columns: 60, rows: 24))
    for _ in 0..<2 {
      graph.update()
      graph.layoutIfNeeded()
    }
    page.writes = []
    return (page, graph)
  }
}
