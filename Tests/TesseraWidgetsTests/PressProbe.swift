import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

@_spi(Kinds) @testable import TesseraWidgets

/// A button 60 columns wide that counts the presses it hears: the view a test puts under a
/// menu, or over a row as the card the row opens.
@MainActor
final class PressProbe {
  /// How many presses the button heard.
  private(set) var heard = 0

  /// The button `row` rows down, while `isShown`.
  @ViewBuilder
  func view(from row: Int, when isShown: Bool = true) -> some View {
    if isShown {
      Button(String(repeating: "p", count: 60)) { self.heard += 1 }
        .padding(EdgeInsets(top: row, leading: 0, bottom: 0, trailing: 0))
    }
  }
}

/// Two presses at a cell, each with its release, at `time`: one double press.
@MainActor
func doublePress(
  _ app: some Application, in graph: ViewGraph, column: Int, row: Int,
  at time: Duration = .zero
) {
  let position = TerminalPosition(column: column, row: row)
  for _ in 0..<2 {
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      Step.run(
        app, graph: graph, event: .mouse(MouseEvent(kind: kind, position: position)),
        time: time, isolation: MainActor.shared)
    }
  }
}
