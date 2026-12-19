import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the list kind.
  static let listPages: [LooksPage] = [
    LooksPage(
      id: "listEmpty", \.listEmpty, kind: "list", title: "Empty line",
      sentence: "A list with no rows says why at the column a row's label starts at, "
        + "or centred in the list's width."
    ) {
      List {}
        .empty([TextSpan("No results for “zzz”", tokens: [.muted])])
    }
  ]
}
