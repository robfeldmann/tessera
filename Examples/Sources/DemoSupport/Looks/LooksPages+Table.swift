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
      TableControl(
        columns: [
          TableControlColumn("name", head: "Service", priority: 9, grow: 1),
          TableControlColumn("act", head: "Action", alignment: .trailing, priority: 8),
        ],
        rows: [
          TableControlRow(
            "api",
            cells: [
              "name": "api", "act": .button(TableControlButton("Open", action: "open")),
            ]),
          TableControlRow(
            "web",
            cells: [
              "name": "web",
              "act": .button(
                TableControlButton("Deploy", action: "deploy", role: .primary)),
            ]),
          TableControlRow(
            "db",
            cells: [
              "name": "db",
              "act": .button(
                TableControlButton("Delete", action: "delete", role: .destructive)),
            ]),
          TableControlRow(
            "cache",
            cells: [
              "name": "cache",
              "act": .button(
                TableControlButton("Promote", action: "promote", style: .plain).disabled()
              ),
            ]),
          TableControlRow(
            "queue",
            cells: [
              "name": "queue",
              "act": .button(TableControlButton("Retry", action: "retry").disabled()),
            ]),
        ]
      )
    }
  ]
}
