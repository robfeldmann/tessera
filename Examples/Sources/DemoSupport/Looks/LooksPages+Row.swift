@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let rowPages: [LooksPage] = [
    LooksPage(
      id: "rowCutMark", \.rowCutMark, kind: "row", title: "A column cut short",
      sentence:
        "Where a column beside other text is cut short, nothing shows the cut, or a … does."
    ) {
      Row(alignment: .start, spacing: .sm) {
        Col(spacing: .none) {
          Text("cut line 1 of 5")
          Text("cut line 2 of 5")
          Text("cut line 3 of 5")
          Text("cut line 4 of 5")
          Text("cut line 5 of 5")
        }
        .frame(maxHeight: .lines(3))
        Text("beside it")
      }
    }
  ]
}
