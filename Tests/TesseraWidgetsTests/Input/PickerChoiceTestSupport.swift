import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

@testable import TesseraWidgets

/// A picker whose choice the program holds, in one style and in whatever views a test
/// gives it.
@MainActor
final class PickerChoiceApp: @MainActor Application {
  var choice: String?
  /// What the picker asked for, in order.
  var asked: [String] = []
  /// The input no view took.
  private(set) var applied: [InputEvent] = []
  private let root: @MainActor (PickerChoiceApp) -> AnyView

  var body: some View { root(self) }

  /// The binding of the choice, which notes each write.
  var binding: Binding<String?> {
    Binding(
      get: { self.choice },
      set: {
        self.asked.append($0 ?? "nil")
        self.choice = $0
      })
  }

  init(
    _ choice: String?, style: PickerStyle,
    _ root: @escaping @MainActor (PickerChoiceApp) -> some View
  ) {
    self.choice = choice
    self.root = { AnyView(root($0).pickerStyle(style)) }
  }

  /// An app of one picker of `options`, with the label `Theme`.
  convenience init(
    _ choice: String?, style: PickerStyle, options: [Choice<String>]
  ) {
    self.init(choice, style: style) { app in
      Picker("Theme", selection: app.binding) {
        for option in options {
          option
        }
      }
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }

  /// Forgets the input no view took so far.
  func forget() {
    applied = []
  }

  func makeGraph(columns: Int = 40, rows: Int = 8) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
    return graph
  }

  func send(_ events: InputEvent..., to graph: ViewGraph) {
    for event in events {
      Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
  }

  func press(column: Int, row: Int, _ graph: ViewGraph) {
    send(mouse(.press(.left), column: column, row: row), to: graph)
  }

  func release(column: Int, row: Int, _ graph: ViewGraph) {
    send(mouse(.release(.left), column: column, row: row), to: graph)
  }

  func click(column: Int, row: Int, _ graph: ViewGraph) {
    press(column: column, row: row, graph)
    release(column: column, row: row, graph)
  }
}

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}
