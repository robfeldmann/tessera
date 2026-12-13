@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let spacerPages: [LooksPage] = [
    LooksPage(
      id: "spacerSizes", \.spacerSizes, kind: "spacer", title: "Sizes of a spacer",
      sentence:
        "Small and medium spacers leave the same one blank row, or each size leaves more."
    ) {
      Col(spacing: .none) {
        Text("sm spacer below")
        SpacerView(.sm)
        Text("md spacer below")
        SpacerView(.md)
        Text("lg spacer below")
        SpacerView(.lg)
        Text("end")
      }
    }
  ]
}
