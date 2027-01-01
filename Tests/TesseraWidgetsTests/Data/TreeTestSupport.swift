@_spi(Kinds) @testable import TesseraWidgets

/// A tree's internals as tests of a tree of nodes name them: by the ids of the nodes.
extension TreeName: ExpressibleByStringLiteral {
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

extension ValueKey: ExpressibleByStringLiteral {
  public init(stringLiteral value: String) {
    self.init(value: value)
  }
}

extension TreeState {
  func reconciled(with nodes: [TreeNode]) -> Self {
    shaped(in: TreeModel(rows: TreeRows(nodes))).state
  }

  func applying(
    _ event: TreeEvent, to nodes: [TreeNode], source: TreeCursorSource = .kept
  ) -> TreeOutcome {
    applying(event, in: TreeModel(rows: TreeRows(nodes), source: source))
  }
}
