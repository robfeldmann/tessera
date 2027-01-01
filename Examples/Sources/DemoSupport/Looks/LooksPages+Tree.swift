import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the tree kind.
  static let treePages: [LooksPage] = [
    LooksPage(
      id: "treeFolders", \.treeFolders, kind: "tree", title: "Folders without a font",
      sentence: "Where a folder's icon has no glyph its slot stays blank, "
        + "or a trailing slash ends its label, so an empty folder reads as one."
    ) {
      TreeControl([
        TreeNode(
          "src", id: "src", icon: .folder,
          children: [
            TreeNode("main.rs", id: "src/main.rs", icon: .fileCode),
            TreeNode(
              "pages", id: "src/pages", icon: .folder,
              children: [TreeNode("menu.rs", id: "src/pages/menu.rs", icon: .fileCode)]
            )
            .open(false),
          ]
        )
        .open(),
        TreeNode("docs", id: "docs", icon: .folder, children: []).open(),
        TreeNode("Cargo.toml", id: "Cargo.toml", icon: .file),
      ])
    }
  ]
}
