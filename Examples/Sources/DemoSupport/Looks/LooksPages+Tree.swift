import Tessera
@_spi(Looks) import TesseraWidgets

/// A file or a folder of the tree on the page.
private struct Folder {
  static let project = [
    Self(
      "src", "src", .folder, isOpen: true,
      children: [
        Self("main.rs", "src/main.rs", .fileCode),
        Self(
          "pages", "src/pages", .folder,
          children: [Self("menu.rs", "src/pages/menu.rs", .fileCode)]),
      ]),
    // Empty, and so without `children`: a public `Tree` draws a fold mark beside `[]`.
    Self("docs", "docs", .folder),
    Self("Cargo.toml", "Cargo.toml", .file),
  ]

  let name: String
  let id: String
  let icon: IconName
  var isOpen: Bool
  // A public `Tree` reads a `nil` as a leaf and an empty list as an empty branch.
  // swiftlint:disable:next discouraged_optional_collection
  var children: [Self]?

  private init(
    _ name: String, _ id: String, _ icon: IconName, isOpen: Bool = false,
    // swiftlint:disable:next discouraged_optional_collection
    children: [Self]? = nil
  ) {
    self.name = name
    self.id = id
    self.icon = icon
    self.isOpen = isOpen
    self.children = children
  }
}

extension LooksPages {
  /// The open looks of the tree kind.
  static let treePages: [LooksPage] = [
    LooksPage(
      id: "treeFolders", \.treeFolders, kind: "tree", title: "Folders without a font",
      sentence: "Where a folder's icon has no glyph its slot stays blank, "
        + "or a trailing slash ends its label, so an empty folder reads as one."
    ) {
      Tree(Folder.project, id: \.id, children: \.children) { folder in
        TreeItem(folder.name).icon(folder.icon).expanded(folder.isOpen)
      }
    }
  ]
}
