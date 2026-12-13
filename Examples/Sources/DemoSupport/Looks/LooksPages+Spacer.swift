import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let spacerPages: [LooksPage] = [
    LooksPage(
      id: "spacerSizes", \.spacerSizes, kind: "spacer", title: "Sizes of a spacer",
      sentence:
        "Small and medium spacers leave the same one blank row, or each size leaves more."
    ) {
      Row(alignment: .start, spacing: .lg) {
        spacerColumn("none", SpacerView(.none))
        spacerColumn("xs", SpacerView(.xs))
        spacerColumn("sm", SpacerView(.sm))
        spacerColumn("md", SpacerView(.md))
        spacerColumn("lg", SpacerView(.lg))
        spacerColumn("default", SpacerView())
      }
    }
  ]

  /// A label, a spacer, and the label again, so the rows the spacer leaves show between them.
  private static func spacerColumn(_ label: String, _ spacer: SpacerView) -> some View {
    Col(spacing: .none) {
      Text(label)
      spacer
      Text(label)
    }
  }
}
