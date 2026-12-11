import TernWire

/// Why a frame operation changes nothing: the operation is not one the document can apply.
public struct OperationFault: Error, Hashable, Sendable, CustomStringConvertible {
  /// What is wrong, in a sentence a person can act on.
  public var description: String

  init(_ description: String) {
    self.description = description
  }
}

/// The nodes of one surface, built up by the frame operations a recording sends.
///
/// The document's root is the surface itself, and the frames add its regions (`main`,
/// `dock`, `layer`) as its children. It holds what a terminal would hold of a surface: each
/// node's kind, props and place, and nothing it draws.
public struct Document: Sendable {
  private struct Entry: Sendable {
    var kind: Kind
    var props: [String: JSONValue]
    var otherFields: [String: JSONValue]
    var parent: String?
    var children: [String] = []
  }

  /// The id of the surface, the root of the document.
  public let root: String

  private var entries: [String: Entry]

  /// The nodes under the root, in order, each with its subtree.
  public var regions: [Node] {
    entries[root]?.children.map(node(_:)) ?? []
  }

  /// The number of nodes under the root.
  public var count: Int {
    entries.count - 1
  }

  /// An empty document for the surface `root`.
  public init(root: String) {
    self.root = root
    entries = [root: Entry(kind: .col, props: [:], otherFields: [:], parent: nil)]
  }

  /// The node `id` and its subtree.
  private func node(_ id: String) -> Node {
    guard let entry = entries[id] else {
      return Node(id: id, kind: .col)
    }
    return Node(
      id: id, kind: entry.kind, props: entry.props,
      children: entry.children.map(node(_:)),
      otherFields: entry.otherFields)
  }

  /// Applies `operation`, or throws why it changes nothing.
  ///
  /// `focus`, `reveal`, `scroll`, `settle`, `suspend` and `resume` are hints to a terminal's
  /// views, not changes to the document, so they apply as nothing.
  public mutating func apply(_ operation: FrameOperation) throws(OperationFault) {
    switch operation {
    case .add(let id, let parent, let before, let node):
      try add(id, parent: parent, before: before, node: node)
    case .delete(let id):
      try delete(id)
    case .move(let id, let parent, let before):
      try move(id, parent: parent, before: before)
    case .set(let id, let props):
      try set(id, props: props)
    case .text(let id, let mode, let text):
      try changeText(id) { current in
        switch mode {
        case .append: current + text
        case .replace: text
        }
      }
    case .splice(let id, let at, let count, let text):
      try changeText(id) { current in
        var units = Array(current.utf16)
        guard at >= 0, count >= 0, at + count <= units.count else {
          return nil
        }
        units.replaceSubrange(at..<(at + count), with: Array(text.utf16))
        return String(decoding: units, as: UTF16.self)
      }
    case .focus, .reveal, .scroll, .settle, .suspend, .resume:
      break
    case .other(let json):
      throw OperationFault(
        "an operation this package does not read: \(operation.problem?.description ?? "\(json)")"
      )
    }
  }

  private func entry(_ id: String) throws(OperationFault) -> Entry {
    guard let entry = entries[id] else { throw OperationFault("no node `\(id)`") }
    return entry
  }

  private func requireSibling(_ before: String?, of parent: String) throws(OperationFault)
  {
    guard let before else {
      return
    }
    guard try entry(before).parent == parent else {
      throw OperationFault("`\(before)` is not a child of `\(parent)`")
    }
  }

  private mutating func link(_ id: String, under parent: String, before: String?) {
    entries[id]?.parent = parent
    if let before, let index = entries[parent]?.children.firstIndex(of: before) {
      entries[parent]?.children.insert(id, at: index)
    } else {
      entries[parent]?.children.append(id)
    }
  }

  private mutating func unlink(_ id: String) {
    guard let parent = entries[id]?.parent else {
      return
    }
    entries[parent]?.children.removeAll { $0 == id }
  }

  private mutating func add(
    _ id: String, parent: String, before: String?, node: Node
  ) throws(OperationFault) {
    guard node.id == id else {
      throw OperationFault("`add` of `\(id)` carries the node `\(node.id)`")
    }
    _ = try entry(parent)
    try requireSibling(before, of: parent)
    var seen: Set<String> = []
    var pending = [node]
    while let next = pending.popLast() {
      guard entries[next.id] == nil, seen.insert(next.id).inserted else {
        throw OperationFault("`\(next.id)` is already a node")
      }
      pending.append(contentsOf: next.children)
    }
    store(node, under: parent)
    link(id, under: parent, before: before)
  }

  private mutating func store(_ node: Node, under parent: String) {
    var fields = node.otherFields
    fields["p"] = nil
    fields["c"] = nil
    entries[node.id] = Entry(
      kind: node.kind, props: node.props.filter { $0.value != .null },
      otherFields: fields,
      parent: parent, children: node.children.map(\.id))
    for child in node.children { store(child, under: node.id) }
  }

  private mutating func delete(_ id: String) throws(OperationFault) {
    guard try entry(id).parent != nil else { throw OperationFault("the root cannot go") }
    unlink(id)
    var pending = [id]
    while let next = pending.popLast() {
      if let gone = entries.removeValue(forKey: next) { pending += gone.children }
    }
  }

  private mutating func move(
    _ id: String, parent: String, before: String?
  ) throws(OperationFault) {
    guard try entry(id).parent != nil else {
      throw OperationFault("the root cannot move")
    }
    _ = try entry(parent)
    guard before != id else { throw OperationFault("`\(id)` cannot go before itself") }
    var ancestor: String? = parent
    while let current = ancestor {
      guard current != id else {
        throw OperationFault("`\(id)` cannot go into its own subtree")
      }
      ancestor = entries[current]?.parent
    }
    try requireSibling(before, of: parent)
    unlink(id)
    link(id, under: parent, before: before)
  }

  private mutating func set(_ id: String, props: [String: JSONValue])
    throws(OperationFault)
  {
    _ = try entry(id)
    for (name, value) in props {
      if value == .null {
        entries[id]?.props.removeValue(forKey: name)
      } else {
        entries[id]?.props[name] = value
      }
    }
  }

  private mutating func changeText(
    _ id: String, _ change: (String) -> String?
  ) throws(OperationFault) {
    var current = ""
    if case .string(let text)? = try entry(id).props["text"] { current = text }
    guard let changed = change(current) else {
      throw OperationFault("the splice of `\(id)` is outside its text")
    }
    entries[id]?.props["text"] = .string(changed)
  }

  /// Drops the regions that live only while the surface is open: `dock` and `layer`.
  mutating func dropLiveRegions() {
    for region in ["dock", "layer"] where entries[region]?.parent == root {
      try? delete(region)
    }
  }
}
