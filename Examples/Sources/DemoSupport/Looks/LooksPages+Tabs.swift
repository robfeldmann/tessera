import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the tabs kind.
  static let tabsPages: [LooksPage] = [
    LooksPage(
      id: "tabsMark", \.tabsMark, kind: "tabs", title: "Active tab mark",
      sentence: "The active tab is marked by a heavy line under it on a hairline, "
        + "or by a solid chip behind its label, which takes no second row."
    ) {
      Tabs(
        [
          TabsItem("Files", id: "files"),
          TabsItem(
            [TextSpan("Commits "), TextSpan("12", tokens: [.muted])], id: "commits"),
          TabsItem("Checks", id: "checks"),
        ], selection: "commits")
    }
  ]
}
