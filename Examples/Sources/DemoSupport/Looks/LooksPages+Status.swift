@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let statusPages: [LooksPage] = [
    LooksPage(
      id: "statusRule", \.statusRule, kind: "status", title: "Line above, or shaded bar",
      sentence:
        "A status bar has a line above it, or sits on one shaded row. "
        + "Without colour the shade does not show.",
      showsModes: true
    ) {
      Col(spacing: .none) {
        Text("above the bar")
        Status {
          Seg("main", icon: .branch)
          Seg("ready").tone(.success)
          Seg("2", icon: .warn, side: .right).tone(.error)
          Seg("12:00", side: .right)
        }
        Text("below the bar")
      }
    }
  ]
}
