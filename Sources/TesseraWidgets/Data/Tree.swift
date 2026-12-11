import TesseraCore

/// A tree of items that fold: files, folders, anything nested (`tree`).
@_spi(Kinds) public struct Tree: KindView {
  package static var role: String { "tree" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("nodes", \.nodes)
    ]
  }

  /// The top-level items.
  public var nodes: [TreeNode]

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A tree of the top-level items `nodes`.
  public init(_ nodes: [TreeNode]) {
    self.nodes = nodes
  }
}
