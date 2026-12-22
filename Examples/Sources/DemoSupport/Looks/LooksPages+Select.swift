import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The select's open looks: where a search is typed, and how the open menu meets its
  /// field.
  static let selectPages: [LooksPage] = [
    LooksPage(
      id: "selectQuery", \.selectQuery, kind: "select",
      title: "Where a search is typed",
      sentence: "A searchable select takes its query in the field itself, or at the "
        + "head of its menu while the field keeps its value."
    ) {
      // The open menu is a layer over the page, so the sample holds its rows under the
      // field, clear of the other look.
      Select(["Heron 4.5", "Sonnet 4", "Sonnet 3"], selection: "Sonnet 4")
        .label("Model")
        .search()
        .query("son")
        .open()
        .frame(height: 8, alignment: .topLeading)
    },
    LooksPage(
      id: "selectEdge", \.selectEdge, kind: "select", title: "Where the menu starts",
      sentence: "An open menu is a box of its own under its field, or the field's "
        + "edges run down into its top side."
    ) {
      Select(["Heron 4.5", "Sonnet 4", "Sonnet 3"], selection: "Sonnet 4")
        .label("Model")
        .open()
        .frame(height: 7, alignment: .topLeading)
    },
  ]
}
