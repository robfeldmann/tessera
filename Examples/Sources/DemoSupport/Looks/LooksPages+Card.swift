@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let cardPages: [LooksPage] = [
    LooksPage(
      id: "cardSelected", \.cardSelected, kind: "card", title: "Selected or focused",
      sentence:
        "A selected card has a heavy ring of its own, or only the focused card does.",
      showsModes: true
    ) {
      Col(spacing: .none) {
        Card("selected") { Text("a reply from Ada") }.selected()
        Card("focused") { Text("a reply from Grace") }.focused()
      }
    }
  ]
}
