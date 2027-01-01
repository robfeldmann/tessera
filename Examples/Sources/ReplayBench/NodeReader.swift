import TernWire
import Tessera

/// A node as the wire carries it.
typealias WireNode = TernWire.Node

/// One decoded child of a node, drawn in its place among its siblings.
struct WireChild: Identifiable {
  /// The child's wire id, which keeps it the same view as its recording changes.
  let id: String
  /// The kind view the child's node became.
  let view: AnyView
}

/// The children of a kind view's body: each decoded node, flattened into the kind's own
/// layout as the builder's own children would be.
typealias WireContent = ForEach<[WireChild], String, TupleView<AnyView>>

/// A node being turned into the kind view of its kind: the props it carries, each read
/// once, and the children it holds.
///
/// A kind's decoder reads the node with ``set(_:_:_:)``, ``take(_:_:)`` and ``slot(_:)``
/// and returns the view it built; the reader then lays the props every kind takes over
/// the view, and reports each prop no one read.
@MainActor
final class NodeReader {
  /// The node being read.
  let node: WireNode

  private let decoder: WireDecoder
  private let slotNames: [String]
  private var taken: Set<String> = []
  private var slotNodes: [String: WireNode] = [:]
  private var slotIDs: Set<String> = []
  private var slotProps: Set<String> = []
  private var contentRead = false
  private var slotsRead: Set<String> = []

  /// The children that are not a slot's, as the content of the kind's body.
  var content: WireContent {
    children { _ in true }
  }

  init(node: WireNode, slots: [String], decoder: WireDecoder) {
    self.node = node
    self.decoder = decoder
    slotNames = slots
    for name in slots {
      if let child = slotChild(named: name) {
        slotNodes[name] = child
        slotIDs.insert(child.id)
      }
    }
  }

  /// The part of the content that `includes`, for a kind that divides its children. Reading
  /// any part counts every child as read, so read them all.
  func children(where includes: (WireNode) -> Bool) -> WireContent {
    contentRead = true
    let nodes = node.children.filter { !slotIDs.contains($0.id) && includes($0) }
    return decoder.content(of: nodes)
  }

  /// The child a slot holds: the one the slot's prop names, or the one keyed by the slot's
  /// name.
  private func slotChild(named name: String) -> WireNode? {
    if case .string(let id) = node.props[name],
      let child = node.children.first(where: { $0.id == id })
    {
      slotProps.insert(name)
      return child
    }
    return node.children.first { $0.id == "\(node.id).\(name)" }
  }

  /// The prop `name`, uninterpreted, counted as read; `nil` when the node has none.
  func raw(_ name: String) -> WireValue? {
    guard !slotProps.contains(name), let wire = node.props[name] else {
      return nil
    }
    taken.insert(name)
    return wire
  }

  /// Whether the node carries the prop `name`, without reading it.
  func has(_ name: String) -> Bool {
    !slotProps.contains(name) && node.props[name] != nil
  }

  /// The prop `name` as a `T`; `nil` when the node has none or its value is not a `T`,
  /// which is a finding.
  func take<T: WireDecodable>(_ name: String, _ type: T.Type = T.self) -> T? {
    guard let wire = raw(name) else {
      return nil
    }
    _ = WireLoss.drain()
    defer {
      for part in WireLoss.drain() { report(prop: name, .partNotTaken(part)) }
    }
    do {
      return try T(wire: wire)
    } catch {
      report(prop: name, .badValue(error.detail))
      return nil
    }
  }

  /// Sets `keyPath` of `view` to the prop `name`, when the node has it and its value is a
  /// `T`; a value that is not is a finding.
  func set<View, T: WireDecodable>(
    _ view: inout View, _ name: String, _ keyPath: WritableKeyPath<View, T>
  ) {
    guard let value: T = take(name) else {
      return
    }
    view[keyPath: keyPath] = value
  }

  /// Sets `keyPath` of `view` to the prop `name`, read as a `Wire`, converted by `convert`.
  func set<View, Wire: WireDecodable, T>(
    _ view: inout View, _ name: String, as wire: Wire.Type,
    _ keyPath: WritableKeyPath<View, T>, _ convert: (Wire) -> T
  ) {
    guard let value: Wire = take(name) else {
      return
    }
    view[keyPath: keyPath] = convert(value)
  }

  /// Changes `view` by `modifier` with the prop `name`, when the node has it.
  func apply<View, T: WireDecodable>(
    _ view: inout View, _ name: String, _ modifier: (View, T) -> View
  ) {
    if let value: T = take(name) {
      view = modifier(view, value)
    }
  }

  /// The view of the node a slot holds, or `nil` when the node's slot is empty.
  func slot(_ name: String) -> AnyView? {
    slotsRead.insert(name)
    return slotNodes[name].map { decoder.view(for: $0) }
  }

  /// The common prop `name` as a `T`, unless the kind has read it as a prop of its own.
  private func common<T: WireDecodable>(_ name: String) -> T? {
    taken.contains(name) ? nil : take(name)
  }

  /// Records that the node's kind `problem`s with `prop`.
  func report(prop: String?, _ problem: Finding.Problem) {
    decoder.findings.add(
      Finding(kind: node.kind.rawValue, prop: prop, node: node.id, problem: problem))
  }

  /// Reports each child of the node that no `content` or `slot` call turned into a view.
  private func reportUnreadChildren() {
    var slotted: [String: String] = [:]
    for (name, child) in slotNodes {
      slotted[child.id] = name
    }
    for child in node.children {
      let read = slotted[child.id].map(slotsRead.contains) ?? contentRead
      if !read {
        decoder.findings.add(
          Finding(
            kind: node.kind.rawValue, prop: nil, node: child.id, problem: .childNotRead))
      }
    }
  }

  /// `view` with the props every kind takes laid over it; every prop still unread and every
  /// child neither `content` nor a slot has drawn is a finding.
  func finished(_ view: AnyView) -> AnyView {
    var view = view
    if let role: String = common("role") { view = AnyView(view.role(role)) }
    if !taken.contains("tone"), let tone = take("tone", Tone?.self) {
      view = AnyView(view.tone(tone))
    }
    if !taken.contains("mark"), let mark = take("mark", Mark?.self) {
      view = AnyView(view.mark(mark))
    }
    if let text: String = common("title") { view = AnyView(view.help(text)) }
    if let label: String = common("aria") {
      view = AnyView(view.accessibilityLabel(label))
    }
    if let link: String = common("href") { view = AnyView(view.link(link)) }
    if let hidden: Bool = common("hidden") { view = AnyView(view.hidden(hidden)) }
    if let grow: Double = common("grow") { view = AnyView(view.grow(grow)) }
    if let shrink: Double = common("shrink") { view = AnyView(view.shrink(shrink)) }
    if let basis: Basis = common("basis") { view = AnyView(view.basis(basis)) }
    let min: Bounds? = common("min")
    let max: Bounds? = common("max")
    if min != nil || max != nil {
      view = AnyView(
        view.frame(
          minWidth: min?.width, maxWidth: max?.width,
          minHeight: min?.height, maxHeight: max?.height))
    }
    if !taken.contains("key"), let key = raw("key") {
      switch key {
      case .string(let key): view = AnyView(view.id(key))
      case .integer(let key): view = AnyView(view.id(key))
      default: report(prop: "key", .badValue("expected a string or an integer"))
      }
    }
    for name in node.props.keys.sorted()
    where !taken.contains(name) && !slotProps.contains(name) {
      report(prop: name, .propNotTaken)
    }
    reportUnreadChildren()
    return view
  }
}

/// The `{w, h}` record of a node's `min` or `max` common prop.
struct Bounds: WireDecodable {
  var width: Extent?
  var height: Extent?

  init(wire: WireValue) throws(WireFault) {
    var fields = try Fields(wire)
    width = try fields.optional("w")
    height = try fields.optional("h")
    try fields.finish()
  }
}
