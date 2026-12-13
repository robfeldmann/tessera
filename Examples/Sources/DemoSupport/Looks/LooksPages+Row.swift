@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let rowPages: [LooksPage] = [
    LooksPage(
      id: "rowCutMark", \.rowCutMark, kind: "row", title: "A column cut short",
      sentence:
        "Where a column beside other text is cut short, nothing marks the cut, or a … follows the last line."
    ) {
      Row(alignment: .start, spacing: .sm) {
        Col(spacing: .none) {
          Text("Pack the boxes tightly")
          Text("then close the lid")
          Text("and label it")
          Text("send them off")
          Text("last")
        }
        .frame(maxHeight: .lines(3))
        Text("beside it")
      }
    }
  ]
}
