import Tessera
@_spi(Looks) import TesseraWidgets

/// A service and the button in its row.
private struct Service {
  let name: String
  let action: TableCell
}

@MainActor private let services = [
  Service(name: "api", action: .button(Button("Open") {})),
  Service(name: "web", action: .button(Button("Deploy", role: .primary) {})),
  Service(name: "db", action: .button(Button("Delete", role: .destructive) {})),
  Service(name: "cache", action: .button(Button("Promote") {}.disabled())),
  Service(name: "queue", action: .button(Button("Retry") {}.disabled())),
]

extension LooksPages {
  /// The open looks of the table kind.
  static let tablePages: [LooksPage] = [
    LooksPage(
      id: "tableButton", \.tableButton, kind: "table", title: "A button in a cell",
      sentence: "A button in a cell as the table's own chip, "
        + "or drawn with a button's palette.",
      showsModes: true
    ) {
      Table(services, id: \.name) {
        TableColumn("Service", value: \.name).grow().priority(9)
        TableColumn("Action") { $0.action }.trailing().priority(8)
      }
    }
  ]
}
