import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the pager kind.
  static let pagerPages: [LooksPage] = [
    LooksPage(
      id: "pagerCurrent", \.pagerCurrent, kind: "pager", title: "Current page",
      sentence: "The current page of a strip is a solid accent fill between caps, "
        + "the look of a selected segment, or the quieter accent tint."
    ) {
      Pager(page: 13, pages: 26).pagerStyle(.pages)
    }
  ]
}
