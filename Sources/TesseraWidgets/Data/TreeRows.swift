// A branch declares itself open, shut, or neither.
// swiftlint:disable discouraged_optional_boolean type_contents_order

import TesseraCore

/// What a tree's row draws.
struct TreeRowItem {
  var label: Spans
  var icon: IconName?
  var tone: Tone?
}

/// A visible row of a tree.
struct TreeRow {
  /// The item's identity: a node's id, or a value of the program's.
  let key: ValueKey
  let depth: Int
  /// Whether the item is a branch, which has a chevron, with or without items under it.
  let isParent: Bool
  let isOpen: Bool
  /// The identity of the branch the row is under.
  let parent: ValueKey?
  /// What the row draws, made when it is asked for.
  let item: () -> TreeRowItem

  /// The identity as text, which is what the tree describes.
  var id: String { Self.text(of: key) }

  static func text(of key: ValueKey) -> String {
    key.value.base as? String ?? String(describing: key.value.base)
  }

  /// The rows the items show, each followed by its children while it is open.
  static func visible(of nodes: [TreeNode], open: [ValueKey: Bool]) -> [Self] {
    TreeRows(nodes).shape(open: open, declared: [:], appliesDeclarations: false).rows
  }
}

/// The items a tree shows, walked from the top, a branch's children only while it is open.
protocol TreeContent {
  /// Calls `visit` for each item with its identity, whether it is a branch, how deep it
  /// is, the branch it is under, whether it declares itself open, and what its row draws.
  /// The items under a branch are walked when `visit` returns true for it.
  func walk(_ visit: (TreeItemVisit) -> Bool)

  /// The identities from the top level down to `key`, empty when the item is not found
  /// without reading the items of a closed branch.
  func ancestry(of key: ValueKey) -> [ValueKey]

  /// Whether the item `key`, which shows no row, is a branch.
  func isHiddenBranch(_ key: ValueKey) -> Bool

  /// Whether `other` holds the same items.
  func isSame(as other: any TreeContent) -> Bool
}

/// One item a ``TreeContent`` walks.
struct TreeItemVisit {
  var key: ValueKey
  var isBranch: Bool
  var depth: Int
  var parent: ValueKey?
  var declaredOpen: () -> Bool?
  var item: () -> TreeRowItem
}

/// The nodes of a ``TreeControl``, which are all in memory.
struct TreeNodeContent: TreeContent {
  let nodes: [TreeNode]

  func walk(_ visit: (TreeItemVisit) -> Bool) {
    func walk(_ nodes: [TreeNode], depth: Int, parent: ValueKey?) {
      for node in nodes {
        let key = ValueKey(value: node.id)
        let descends = visit(
          TreeItemVisit(
            key: key, isBranch: !node.children.isEmpty, depth: depth, parent: parent,
            declaredOpen: { node.isOpen },
            item: { TreeRowItem(label: node.label, icon: node.icon, tone: node.tone) }))
        if descends {
          walk(node.children, depth: depth + 1, parent: key)
        }
      }
    }
    walk(nodes, depth: 0, parent: nil)
  }

  func ancestry(of key: ValueKey) -> [ValueKey] {
    guard let id = key.value.base as? String else {
      return []
    }
    return Self.path(to: id, in: nodes).map { ValueKey(value: $0.id) }
  }

  func isHiddenBranch(_ key: ValueKey) -> Bool {
    guard let id = key.value.base as? String else {
      return false
    }
    return Self.path(to: id, in: nodes).last?.children.isEmpty == false
  }

  func isSame(as other: any TreeContent) -> Bool {
    (other as? Self)?.nodes == nodes
  }

  private static func path(to id: String, in nodes: [TreeNode]) -> [TreeNode] {
    for node in nodes {
      if node.id == id {
        return [node]
      }
      let rest = path(to: id, in: node.children)
      if !rest.isEmpty {
        return [node] + rest
      }
    }
    return []
  }
}

/// The rows of a tree, built once for the folds they show and then kept.
///
/// Every copy of one view value shares them, and only the graph's passes, which run one at
/// a time, read them.
final class TreeRows: Equatable, @unchecked Sendable {
  /// The rows one set of folds shows, and the folds and declarations they leave.
  struct Shape {
    let open: [ValueKey: Bool]
    let declared: [ValueKey: Bool]
    let rows: [TreeRow]
    private let places: [ValueKey: Int]

    init(open: [ValueKey: Bool], declared: [ValueKey: Bool], rows: [TreeRow]) {
      self.open = open
      self.declared = declared
      self.rows = rows
      places = Dictionary(
        rows.enumerated().map { ($0.element.key, $0.offset) }
      ) { first, _ in first }
    }

    /// The index of the row of the item `key`.
    func index(of key: ValueKey?) -> Int? {
      key.flatMap { places[$0] }
    }
  }

  let content: any TreeContent
  private var last:
    (open: [ValueKey: Bool], declared: [ValueKey: Bool], applies: Bool, shape: Shape)?

  init(_ content: any TreeContent) {
    self.content = content
  }

  convenience init(_ nodes: [TreeNode]) {
    self.init(TreeNodeContent(nodes: nodes))
  }

  static func == (left: TreeRows, right: TreeRows) -> Bool {
    left === right || left.content.isSame(as: right.content)
  }

  /// The rows with the branches `open` shows. Where `appliesDeclarations` is true, a branch
  /// whose declaration differs from the one in `declared` takes it over `open`. Folds of
  /// items that are not walked stay, so a branch that comes back is as it was left.
  func shape(
    open: [ValueKey: Bool], declared: [ValueKey: Bool], appliesDeclarations: Bool
  ) -> Shape {
    if let last, last.applies == appliesDeclarations,
      (last.open == open && last.declared == declared)
        || (last.shape.open == open && last.shape.declared == declared)
    {
      return last.shape
    }
    var folds = open
    var declarations = declared
    var rows: [TreeRow] = []
    content.walk { item in
      if appliesDeclarations {
        if let isOpen = item.declaredOpen() {
          if declarations[item.key] != isOpen {
            folds[item.key] = isOpen
            declarations[item.key] = isOpen
          }
        } else {
          declarations[item.key] = nil
        }
      }
      let isOpen = item.isBranch && folds[item.key] == true
      rows.append(
        TreeRow(
          key: item.key, depth: item.depth, isParent: item.isBranch, isOpen: isOpen,
          parent: item.parent, item: item.item))
      return isOpen
    }
    let shape = Shape(open: folds, declared: declarations, rows: rows)
    last = (open, declared, appliesDeclarations, shape)
    return shape
  }
}

// swiftlint:enable discouraged_optional_boolean type_contents_order
