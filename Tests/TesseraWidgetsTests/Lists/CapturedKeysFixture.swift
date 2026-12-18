import TesseraCore
import TesseraLayout
import TesseraTerminalInput

@_spi(Kinds) @testable import TesseraWidgets

/// A list-like kind that takes focus and moves its selection on the arrow keys, for the
/// tests of a menu that captures the keys while it is open.
struct SelectableRows: InteractiveKind {
  static var role: String { "selectable-rows" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("disabled", \.isDisabled)]
  }

  let rows: [String]
  let selection: String
  var isDisabled = false
  let select: (String) -> Void

  var takesFocus: Bool {
    true
  }

  var keyBindings: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.down), label: "next", event: .init(name: "next")),
      KeyDeclaration(
        KeyPattern(.up), label: "previous", event: .init(name: "previous")),
    ]
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(rows, id: \.self) { row in
        TesseraCore.Text(row == selection ? "> \(row)" : "  \(row)")
      }
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let index = rows.firstIndex(of: selection) else {
      return .ignored
    }
    switch event.name {
    case "next": select(rows[min(index + 1, rows.count - 1)])
    case "previous": select(rows[max(index - 1, 0)])
    default: return .ignored
    }
    return .handled
  }
}
