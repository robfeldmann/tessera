import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

/// What the fixture kinds were told, in order, as `label: event`.
private final class Told {
  var lines: [String] = []
  var items: [String]

  init(items: [String] = []) {
    self.items = items
  }
}

/// A kind that takes `select` and records its own label, and ignores every other event.
private struct Option: DescribedView {
  let name: String
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "option", label: name)
  }

  var body: some View {
    Text(name)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select" else {
      return .ignored
    }
    told.lines.append(
      "\(name): select \(event.value.map(String.init(describing:)) ?? "-")")
    return .handled
  }
}

/// A kind that puts each item's row in its default slot, as a list does.
private struct Listing<Row: View>: DescribedView {
  let items: [String]
  let row: (String) -> Row

  var viewDescription: ViewDescription {
    ViewDescription(role: "listing")
  }

  var body: some View {
    VStack(spacing: 0) {
      ForEach(items, id: \.self) { item in
        Slot(row(item))
      }
    }
  }
}

/// A kind with a slot that another kind sits in.
private struct Panel<Content: View>: DescribedView {
  let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "panel")
  }

  var body: some View {
    VStack(spacing: 0) {
      Text("┌")
      Slot(content)
    }
  }
}

/// A kind whose own body is a stack that holds another kind after some text.
private struct Shelf: DescribedView {
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "shelf")
  }

  var body: some View {
    VStack(spacing: 0) {
      Text("top")
      Option(name: "shelved", told: told)
    }
  }
}

/// A kind whose own body puts a kind in the slot of another kind.
private struct Shelf2: DescribedView {
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "shelf2")
  }

  var body: some View {
    Panel(content: Option(name: "inner", told: told))
  }
}

/// A kind whose own body, not one of its slots, holds another kind.
private struct Frame: DescribedView {
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "frame")
  }

  var body: some View {
    Option(name: "inside", told: told)
  }
}

/// The identity of the first runtime node of `graph` whose view is described with `label`.
@MainActor
private func runtimeIdentity(labeled label: String, in graph: ViewGraph) -> NodeIdentity?
{
  graph.diagnostics.nodes.first { $0.viewDescription?.label == label }?.identity
}

/// The node of the described tree, below `nodes`, whose view is described with `label`.
private func described(labeled label: String, in nodes: [DescribedNode])
  -> DescribedNode?
{
  for node in nodes {
    if node.viewDescription?.label == label {
      return node
    }
    if let found = described(
      labeled: label, in: node.children + node.slots.values.flatMap(\.self))
    {
      return found
    }
  }
  return nil
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct EventDeliveryTests {
  @Test
  func `an event reaches the row it was addressed to after the rows reorder`() throws {
    let told = Told(items: ["a", "b", "c"])
    let graph = ViewGraph(
      root: { Listing(items: told.items) { Option(name: $0, told: told) } },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let row = try #require(described(labeled: "b", in: graph.describedNodes()))

    told.items = ["c", "b", "a"]
    graph.update()
    let moved = try #require(described(labeled: "b", in: graph.describedNodes()))
    let disposition = try graph.deliver(
      DescribedEvent(name: "select", value: .string("x")), to: row.identity)

    #expect(moved.identity == row.identity)
    #expect(disposition == .handled)
    #expect(told.lines == [#"b: select string("x")"#])
  }

  @Test
  func `an event reaches a kind in another kind's slot`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: { Panel(content: Option(name: "inner", told: told)) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let inner = try #require(described(labeled: "inner", in: graph.describedNodes()))

    try graph.deliver(DescribedEvent(name: "select"), to: inner.identity)

    #expect(told.lines == ["inner: select -"])
  }

  @Test
  func `an event for a node that is no longer in the tree is an error naming the node`()
    throws
  {
    let told = Told(items: ["a", "b"])
    let graph = ViewGraph(
      root: { Listing(items: told.items) { Option(name: $0, told: told) } },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let row = try #require(described(labeled: "b", in: graph.describedNodes()))
    told.items = ["a"]
    graph.update()

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: row.identity)
    }

    #expect(error == .nodeGone(row.identity))
    #expect(error?.description.contains(row.identity.description) == true)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `an event for a cells node is an error and reaches no view`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Text("title")
          Option(name: "inner", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let cells = try #require(
      graph.describedNodes().first?.children.first { $0.viewDescription == nil })

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: cells.identity)
    }

    #expect(error == .notDescribed(cells.identity, .cells))
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a kind that does not take an event answers ignored and changes nothing`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: { Option(name: "only", told: told) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let option = try #require(described(labeled: "only", in: graph.describedNodes()))

    let disposition = try graph.deliver(
      DescribedEvent(name: "close"), to: option.identity)

    #expect(disposition == .ignored)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `an event for a kind inside an opaque layout says so and reaches no view`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        ZStack {
          Option(name: "layered", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "layered", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideLayout("ZStack")))
    #expect(error?.description.contains("drawn as cells inside `ZStack`") == true)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `an event for a kind in another kind's own body says so and reaches no view`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: { Frame(told: told) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "inside", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideKind("Frame")))
    #expect(told.lines.isEmpty)
  }

  @Test
  func `an event for an id that nodes share is an error and reaches none`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        Listing(items: ["k", "k"]) { Option(name: "row \($0)", told: told) }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "row k", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == .sharedIdentity(identity, count: 2))
    #expect(error?.description.contains("shared by 2 nodes") == true)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `the reason is the opaque layout, not a stack between it and the kind`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: {
        ZStack {
          VStack(spacing: 0) {
            Option(name: "stacked", told: told)
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "stacked", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideLayout("ZStack")))
  }

  @Test
  func `the opaque layout is the reason for a kind in the slot of a kind under it`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        ZStack {
          Panel(content: Option(name: "slotted", told: told))
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "slotted", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideLayout("ZStack")))
  }

  @Test
  func `the reason is the kind whose body holds the node, not the stack in the body`()
    throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: { Shelf(told: told) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "shelved", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideKind("Shelf")))
  }

  @Test
  func `a kind in the slot of a kind in a body is part of the outer kind's body`() throws
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        Shelf2(told: told)
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let identity = try #require(runtimeIdentity(labeled: "inner", in: graph))

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: identity)
    }

    #expect(error == EventDeliveryError.notDescribed(identity, .insideKind("Shelf2")))
  }
}
