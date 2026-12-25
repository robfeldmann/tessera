import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

extension StyledView {
  /// This view as a graph holds it where `style` is set, for a test that asks the view
  /// itself for its parts, keys or events.
  func holding<Style>(
    _ keyPath: WritableKeyPath<EnvironmentValues, Style>, _ style: Style
  ) -> Self {
    var environment = EnvironmentValues()
    environment[keyPath: keyPath] = style
    var view = self
    view.takeStyle(from: environment)
    return view
  }
}

/// A terminal of `columns` by `rows` showing a view, to be typed at and clicked.
@MainActor
struct StyledScreen {
  let graph: ViewGraph
  let columns: Int
  let rows: Int

  /// What the terminal shows.
  var text: String {
    graph.update()
    return drawnText(of: graph, columns: columns, rows: rows)
  }

  init<Root: View>(columns: Int, rows: Int, @ViewBuilder _ root: @escaping () -> Root) {
    graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
    self.columns = columns
    self.rows = rows
    graph.layoutIfNeeded()
  }

  func press(_ code: KeyCode) {
    graph.layoutIfNeeded()
    _ = graph.dispatch(.key(Key(code: code)))
    graph.update()
  }

  /// Clicks the first cell of the first `label` on the screen.
  func click(_ label: String) throws {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains(label) }, "\(label) in \(text)")
    let start = try #require(lines[row].firstRange(of: label)).lowerBound
    let column = lines[row].distance(from: lines[row].startIndex, to: start)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      graph.layoutIfNeeded()
      let position = TerminalPosition(column: column, row: row)
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
    }
    graph.update()
  }
}
