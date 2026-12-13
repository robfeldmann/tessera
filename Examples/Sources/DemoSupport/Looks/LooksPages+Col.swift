@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let colPages: [LooksPage] = [
    LooksPage(
      id: "colXs", \.colXs, kind: "col", title: "Smallest gap in a column",
      sentence:
        "Lines stacked with the smallest gap have no blank row between them, or one."
    ) {
      Col(spacing: .xs) {
        Text("first line, xs gap below")
        Text("second line, xs gap below")
        Text("third line")
      }
    }
  ]
}
