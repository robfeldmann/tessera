import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of a tab bar: how each of its two styles marks the current entry.
  static let tabBarPages: [LooksPage] = [
    LooksPage(
      id: "tabBarMark", \.tabBarMark, kind: "tabs", title: "The current entry's mark",
      sentence: "In an underlined bar the current entry is marked by a heavy line under "
        + "it on a hairline, or by a solid chip behind it, which takes no second row."
    ) {
      TabBar(
        selection: "commits",
        items: [
          TabBarItem("Files", value: "files"),
          TabBarItem("Commits", value: "commits").count(12),
          TabBarItem("Checks", value: "checks"),
        ])
    },
    LooksPage(
      id: "tabBarChip", \.tabBarChip, kind: "nav", title: "The current entry's chip",
      sentence: "In a filled bar the current entry is a solid accent chip, or a neutral "
        + "raised chip."
    ) {
      LooksPages.sample(kind: "nav", state: "pills-step-1")
    },
  ]
}
