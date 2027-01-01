import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

@_spi(Kinds) @testable import TesseraWidgets

/// A graph of a view that reads what a test holds, and the input that reaches it.
@MainActor
final class ListGraph<Root: View> {
  let graph: ViewGraph
  private let app: ListViewApp<Root>
  private var size: TerminalSize

  /// The state of the first list, as the graph describes it.
  var list: [String: DescriptionValue] {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "list" }?.viewState ?? [:]
  }

  /// The role of the view that has the focus.
  var focusedRole: String? {
    graph.diagnostics.nodes.first { $0.isFocused && $0.viewDescription != nil }?
      .viewDescription?.role
  }

  /// What each line of the screen shows.
  var lines: [String] {
    drawnText(of: graph, columns: size.columns, rows: size.rows)
      .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
  }

  init(columns: Int = 24, rows: Int = 6, _ root: @escaping @MainActor () -> Root) {
    app = ListViewApp(root)
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.layoutIfNeeded()
  }

  func send(_ events: InputEvent...) {
    for event in events {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
  }

  func press(_ keys: KeyCode...) {
    for key in keys {
      send(listKey(key))
    }
  }

  func resize(rows: Int) {
    size = TerminalSize(columns: size.columns, rows: rows)
    graph.resize(to: size)
    graph.layoutIfNeeded()
  }

  /// Shows what the test's values have become.
  func update() {
    graph.update()
    graph.layoutIfNeeded()
  }
}
