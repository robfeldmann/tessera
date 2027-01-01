// The initializers, then the modifiers, then what they share.
// swiftlint:disable type_contents_order

import TesseraCore

/// An outline of the program's own values, whose branches fold.
///
/// ```swift
/// Tree(files, children: \.children, selection: $path) { file in
///   TreeItem(file.name).icon(file.children == nil ? .file : .folder)
/// }
/// ```
///
/// `children` tells a leaf from a branch: a value whose children are `nil` is a leaf, and
/// one whose children are empty is a branch with nothing in it. In a terminal, the tree reads
/// the children of a branch only while it is open; picturing or testing it with the harness
/// reads every branch.
///
/// One row shows for each value at the top and under each open branch. `↓` and `↑` move the
/// selection, `→` opens a closed branch or steps into an open one, `←` closes an open branch
/// or steps out to the one above, and `Space` opens and closes. `Enter` opens and closes a
/// branch and activates a leaf. A click selects a row, a click on a chevron also folds its
/// branch, and a double click does what `Enter` does.
///
/// A row is known by its value's identity. A tree made without a selection keeps the
/// selected row itself. A tree made with a selection marks the row that selection names,
/// and none when it names no row. A click on a chevron selects its branch, wherever the
/// selection was. When the program folds a branch over the selected row, through
/// ``expanded(_:)``, the selection stays as it is and the mark shows on the branch. When a
/// change to the program's data means the selected row no longer shows, because it was
/// removed or moved into a closed branch, the row that was after it in its branch is
/// selected, or else the one before it, or else the one now where it was. A branch with
/// nothing left in it is selected itself, and when the branch goes too, the same choice is
/// made beside it.
public struct Tree<Data: RandomAccessCollection, ID: Hashable>: View {
  private let data: Data
  private let identity: KeyPath<Data.Element, ID>
  private let children: KeyPath<Data.Element, Data?>
  private let content: (Data.Element) -> TreeItem
  private let selection: Selection
  private var expandedValues: Binding<Set<ID>>?
  private var emptyText: Spans?
  private var selectAction: ((ID) -> Void)?
  private var activateAction: ((ID) -> Void)?

  public var body: some View {
    control
  }

  private var control: TreeControl {
    let rows = TreeDataContent(
      data: data, identity: identity, children: children, content: content)
    var program = TreeProgram(empty: emptyText) { open in rows.nodes(open: open) }
    if let expandedValues {
      program.expanded = Dictionary(
        uniqueKeysWithValues: expandedValues.wrappedValue.lazy.map {
          (ValueKey(value: $0), true)
        })
      program.foldsAreFixed = expandedValues.isConstant
    }
    let (write, selectAction) = (selection.write, selectAction)
    var onSelect: ((ValueKey) -> Void)?
    var onActivate: ((ValueKey) -> Void)?
    if !selection.isConstant {
      if write != nil || selectAction != nil {
        onSelect = { key in
          let value = Self.value(of: key)
          write?(value)
          selectAction?(value)
        }
      }
      if let activateAction {
        onActivate = { activateAction(Self.value(of: $0)) }
      }
    }
    let onToggle = expandedValues.map { values in
      { (key: ValueKey, collapsed: Bool) in
        var open = values.wrappedValue
        if collapsed {
          open.remove(Self.value(of: key))
        } else {
          open.insert(Self.value(of: key))
        }
        values.wrappedValue = open
      }
    }
    return TreeControl(
      program: program, rows: TreeRows(rows),
      selected: selection.isKeptByTree
        ? nil : .some(selection.value.map { ValueKey(value: $0) }),
      onSelect: onSelect, onToggle: onToggle, onActivate: onActivate)
  }

  /// A tree of `data` and the values under each, told apart by `id`, with `selection`.
  private init(
    _ data: Data, _ identity: KeyPath<Data.Element, ID>,
    _ children: KeyPath<Data.Element, Data?>, _ selection: Selection,
    _ content: @escaping (Data.Element) -> TreeItem
  ) {
    self.data = data
    self.identity = identity
    self.children = children
    self.selection = selection
    self.content = content
  }

  /// A tree of `data`, told apart by `id`, that keeps the selected row itself.
  public init(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    children: KeyPath<Data.Element, Data?>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(data, id, children, Selection(isKeptByTree: true), content)
  }

  /// A tree of `data`, told apart by `id`, with the row of `selection` selected. Another
  /// row is selected when the program answers ``onSelect(_:)`` with it.
  public init(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    children: KeyPath<Data.Element, Data?>, selection: ID?,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(data, id, children, Selection(value: selection), content)
  }

  /// A tree of `data`, told apart by `id`, with the row of `selection` selected. The value
  /// of the row a person selects is written to it.
  public init(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    children: KeyPath<Data.Element, Data?>, selection: Binding<ID>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(data, id, children, Selection(selection), content)
  }

  /// A tree of `data`, told apart by `id`, with the row of `selection` selected, and none
  /// while it is `nil`. The value of the row a person selects is written to it.
  public init(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    children: KeyPath<Data.Element, Data?>, selection: Binding<ID?>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(data, id, children, Selection(selection), content)
  }

  /// This tree with the branches of `values` open and every other one closed. A branch a
  /// person opens or closes is written to it. Without this, the tree keeps the open
  /// branches itself, starting with the items that say ``TreeItem/expanded(_:)``.
  public func expanded(_ values: Binding<Set<ID>>) -> Self {
    setting(\.expandedValues, values)
  }

  /// This tree showing `text` while it has no rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.emptyText, text.spans)
  }

  /// This tree doing `perform` with the value of the row a person selects, and of the one
  /// that takes the place of a row that went, after it is written to the binding. The row
  /// selected at the start is not reported.
  public func onSelect(_ perform: @escaping (_ value: ID) -> Void) -> Self {
    setting(\.selectAction, perform)
  }

  /// This tree doing `perform` with the value of the leaf a person activates, with Enter or
  /// a double click, or a single click under ``RowActivation/firstPress``. A leaf that is
  /// not selected is selected first. A branch opens and closes in its place.
  public func onActivate(_ perform: @escaping (_ value: ID) -> Void) -> Self {
    setting(\.activateAction, perform)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }

  private static func value(of key: ValueKey) -> ID {
    guard let value = key.value.base as? ID else {
      preconditionFailure("A tree's rows are keyed by the identity of its values.")
    }
    return value
  }
}

extension Tree where Data.Element: Identifiable, ID == Data.Element.ID {
  /// A tree of `data` that keeps the selected row itself.
  public init(
    _ data: Data, children: KeyPath<Data.Element, Data?>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(data, id: \.id, children: children, content: content)
  }

  /// A tree of `data` with the row of `selection` selected. Another row is selected when
  /// the program answers ``onSelect(_:)`` with it.
  public init(
    _ data: Data, children: KeyPath<Data.Element, Data?>, selection: ID?,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(
      data, id: \.id, children: children, selection: selection, content: content)
  }

  /// A tree of `data` with the row of `selection` selected. The value of the row a person
  /// selects is written to it.
  public init(
    _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<ID>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(
      data, id: \.id, children: children, selection: selection, content: content)
  }

  /// A tree of `data` with the row of `selection` selected, and none while it is `nil`. The
  /// value of the row a person selects is written to it.
  public init(
    _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<ID?>,
    content: @escaping (Data.Element) -> TreeItem
  ) {
    self.init(
      data, id: \.id, children: children, selection: selection, content: content)
  }
}

extension Tree {
  /// The selection as the program gave it.
  private struct Selection {
    var isKeptByTree = false
    var value: ID?
    var write: ((ID) -> Void)?
    var isConstant = false

    init(isKeptByTree: Bool) {
      self.isKeptByTree = isKeptByTree
    }

    init(value: ID?) {
      self.value = value
    }

    init(_ binding: Binding<ID>) {
      value = binding.wrappedValue
      write = { binding.wrappedValue = $0 }
      isConstant = binding.isConstant
    }

    init(_ binding: Binding<ID?>) {
      value = binding.wrappedValue
      write = { binding.wrappedValue = $0 }
      isConstant = binding.isConstant
    }
  }
}

/// The row of one value of a ``Tree``.
public struct TreeItem {
  let title: Spans
  private(set) var symbol: IconName?
  private(set) var color: Tone?
  private(set) var isExpanded = false

  /// An item titled `title`.
  public init(_ title: some SpansConvertible) {
    self.title = title.spans
  }

  /// This item led by `icon`.
  public func icon(_ icon: IconName) -> Self {
    var copy = self
    copy.symbol = icon
    return copy
  }

  /// This item with `tone` on its icon, or on its title when there is no icon to draw.
  public func tone(_ tone: Tone?) -> Self {
    var copy = self
    copy.color = tone
    return copy
  }

  /// This item's branch open when it first shows, in a tree that keeps its open branches
  /// itself. A tree with ``Tree/expanded(_:)`` shows what that names.
  public func expanded(_ isExpanded: Bool = true) -> Self {
    var copy = self
    copy.isExpanded = isExpanded
    return copy
  }
}

/// The values of a ``Tree``, read as they are walked.
struct TreeDataContent<Data: RandomAccessCollection, ID: Hashable>: TreeContent {
  let data: Data
  let identity: KeyPath<Data.Element, ID>
  let children: KeyPath<Data.Element, Data?>
  let content: (Data.Element) -> TreeItem

  func walk(_ visit: (TreeItemVisit) -> Bool) {
    func walk(_ data: Data, depth: Int, parent: ValueKey?) {
      for element in data {
        let key = ValueKey(value: element[keyPath: identity])
        let below = element[keyPath: children]
        let isBranch = below != nil
        let descends = visit(
          TreeItemVisit(
            key: key, isBranch: isBranch, depth: depth, parent: parent,
            declaredOpen: { [content] in
              isBranch && content(element).isExpanded ? true : nil
            },
            item: { [content] in
              let item = content(element)
              return TreeRowItem(label: item.title, icon: item.symbol, tone: item.color)
            }))
        if descends, let below {
          walk(below, depth: depth + 1, parent: key)
        }
      }
    }
    walk(data, depth: 0, parent: nil)
  }

  func ancestry(of key: ValueKey) -> [ValueKey] {
    []
  }

  func isHiddenBranch(_ key: ValueKey) -> Bool {
    false
  }

  func isSame(as other: any TreeContent) -> Bool {
    false
  }

  /// Every value as a node, which is how a described surface is sent the tree.
  func nodes(open: [ValueKey: Bool]) -> [TreeNode] {
    func nodes(_ data: Data) -> [TreeNode] {
      data.map { element in
        let key = ValueKey(value: element[keyPath: identity])
        let item = content(element)
        let text = TreeRow.text(of: key)
        guard let below = element[keyPath: children] else {
          return TreeNode(item.title, id: text, icon: item.symbol, tone: item.color)
        }
        let node = TreeNode(
          item.title, id: text, icon: item.symbol, tone: item.color,
          children: nodes(below))
        return open[key] == true ? node.open(true) : node
      }
    }
    return nodes(data)
  }
}

// swiftlint:enable type_contents_order
