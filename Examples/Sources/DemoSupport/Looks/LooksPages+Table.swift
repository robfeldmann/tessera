import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the table kind.
  static let tablePages: [LooksPage] = [
    LooksPage(
      id: "tableButton", \.tableButton, kind: "table", title: "A button in a cell",
      sentence: "A button in a cell as the table's own chip, "
        + "or drawn with a button's palette.",
      showsModes: true
    ) {
      Table(
        columns: [
          TableColumn("name", head: "Service", priority: 9, grow: 1),
          TableColumn("act", head: "Action", alignment: .trailing, priority: 8),
        ],
        rows: [
          TableRow(
            "api",
            cells: ["name": "api", "act": .button(TableButton("Open", action: "open"))]),
          TableRow(
            "web",
            cells: [
              "name": "web",
              "act": .button(TableButton("Deploy", action: "deploy", role: .primary)),
            ]),
          TableRow(
            "db",
            cells: [
              "name": "db",
              "act": .button(TableButton("Delete", action: "delete", role: .destructive)),
            ]),
          TableRow(
            "cache",
            cells: [
              "name": "cache",
              "act": .button(
                TableButton("Promote", action: "promote", style: .plain).disabled()),
            ]),
          TableRow(
            "queue",
            cells: [
              "name": "queue",
              "act": .button(TableButton("Retry", action: "retry").disabled()),
            ]),
        ]
      )
    }
  ]
}
