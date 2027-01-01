import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private struct Node: Identifiable {
  let id: Int
  // swiftlint:disable:next discouraged_optional_collection
  var children: [Self]?

  // swiftlint:disable:next discouraged_optional_collection
  init(_ id: Int, _ children: [Self]? = nil) {
    self.id = id
    self.children = children
  }
}

private let outline = [
  Node(1, [Node(11), Node(12, [Node(121), Node(122)]), Node(13)]), Node(2), Node(3),
  Node(4),
]

/// Thirty branches of eight leaves each, the leaves of branch 3 being 301 to 308.
private let branches = (1...30).map { branch in
  Node(branch, (1...8).map { Node(branch * 100 + $0) })
}

@MainActor private final class Outline: @MainActor Application {
  var nodes = outline
  var selection: Int?
  var open: Set<Int> = []
  /// Whether the binding refuses what a tree writes to it.
  var refuses = false
  /// What a tree wrote, or reported to `onSelect`.
  var written: [Int] = []
  var reported: [Int] = []
  var declaresOpen = false
  /// What the program does when it hears the key `x`, one step for each press.
  var changes: [@MainActor (Outline) -> Void] = []
  var make: @MainActor (Outline) -> AnyView = { app in
    AnyView(
      Tree(app.nodes, children: \.children, selection: app.binding) {
        TreeItem("n\($0.id)")
      }
      .expanded(app.folds))
  }

  var binding: Binding<Int?> {
    Binding(
      get: { self.selection },
      set: { value in
        value.map { self.written.append($0) }
        if !self.refuses {
          self.selection = value
        }
      })
  }

  var folds: Binding<Set<Int>> {
    Binding(get: { self.open }, set: { self.open = $0 })
  }

  var body: some View { make(self) }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x"), !changes.isEmpty {
      changes.removeFirst()(self)
    }
  }
}

private let change = InputEvent.key(Key(code: .character("x")))
private let down = InputEvent.key(Key(code: .down))
private let left = InputEvent.key(Key(code: .left))

@MainActor
private func run(_ app: Outline, _ events: [InputEvent]) async throws {
  _ = try await listScreen(of: { app }, columns: 40, rows: 14, keys: events)
}

/// A laid out graph of `body`, and what delivers an event to its tree as a described surface
/// does.
@MainActor
private func surface(_ app: Outline) throws -> (String, DescriptionValue) throws
  -> EventDisposition
{
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 14))
  graph.layoutIfNeeded()
  let tree = try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" }?.identity)
  return { name, value in
    let disposition = try Step.deliver(
      DescribedEvent(name: name, value: value), to: tree, graph: graph,
      isolation: MainActor.shared)
    graph.layoutIfNeeded()
    return disposition
  }
}

@Suite @MainActor struct TreeSelectionTests {
  @Test(arguments: [
    (branches, 3, 308, 4),
    (branches, 1, 104, 2),
  ])
  private func `removing the branch over the selection selects the branch after it`(
    nodes: [Node], branch: Int, selected: Int, next: Int
  ) async throws {
    let app = Outline()
    app.nodes = nodes
    app.open = [branch]
    app.selection = selected
    app.changes = [{ $0.nodes.removeAll { $0.id == branch } }]

    try await run(app, [change])

    #expect(app.selection == next)
  }

  @Test(arguments: [false, true])
  func `removing a branch over a deep selection selects the branch after it`(
    isFoldedFirst: Bool
  ) async throws {
    let app = Outline()
    app.open = [1, 12]
    app.selection = 122
    app.changes = [{ $0.nodes.removeFirst() }]
    if isFoldedFirst {
      app.changes.insert({ $0.open = [] }, at: 0)
    }

    try await run(app, app.changes.map { _ in change })

    #expect(app.selection == 2)
  }

  @Test(arguments: [
    (11, [11, 12], 13),
    (12, [12, 13], 11),
    (13, [12, 13, 14], 16),
    (12, [11, 12, 13], 15),
    (15, [15, 16], 14),
  ])
  func `removing neighbors keeps the selection in its branch, on the row a list takes`(
    selected: Int, removed: [Int], heir: Int
  ) async throws {
    let leaves = (11...16).map { Node($0) }
    let tree = Outline()
    tree.nodes = [Node(1, leaves), Node(2), Node(3), Node(4), Node(5)]
    tree.open = [1]
    tree.selection = selected
    tree.changes = [{ $0.nodes[0].children?.removeAll { removed.contains($0.id) } }]
    let list = Outline()
    list.nodes = leaves
    list.selection = selected
    list.changes = [{ $0.nodes.removeAll { removed.contains($0.id) } }]
    list.make = { app in
      AnyView(
        List(selection: app.binding) {
          ForEach(app.nodes) { Item("n\($0.id)") }
        })
    }

    try await run(tree, [change])
    try await run(list, [change])

    #expect(tree.selection == heir)
    #expect(list.selection == heir)
  }

  @Test
  func `a branch with nothing left in it is selected itself`() async throws {
    let app = Outline()
    app.open = [1]
    app.selection = 12
    app.changes = [{ $0.nodes[0].children = [] }]

    try await run(app, [change])

    #expect(app.selection == 1)
  }

  /// The branch of the selection goes with the row after it, or next and previous both go
  /// among rows that do not nest.
  @Test(arguments: [
    (12, [1, 2], 3),
    (2, [1, 2, 3], 5),
  ])
  func `with every neighbor gone the row now where it was is selected`(
    selected: Int, removed: [Int], heir: Int
  ) async throws {
    let app = Outline()
    app.nodes.append(contentsOf: [Node(5), Node(6)])
    app.open = [1]
    app.selection = selected
    app.changes = [{ $0.nodes.removeAll { removed.contains($0.id) } }]

    try await run(app, [change])

    #expect(app.selection == heir)
  }

  @Test(arguments: [false, true])
  func `a kept selection comes back with its rows, whether or not onSelect hears it`(
    isHeard: Bool
  ) async throws {
    let app = Outline()
    app.make = { app in
      let tree = Tree(app.nodes, children: \.children) { TreeItem("n\($0.id)") }
      return isHeard ? AnyView(tree.onSelect { app.reported.append($0) }) : AnyView(tree)
    }
    app.changes = [{ $0.nodes = [] }, { $0.nodes = outline }]

    let screen = try await listScreen(
      of: { app }, columns: 40, rows: 14, keys: [down, change, change])

    #expect(screen.textRows.first { $0.contains("▌") }?.contains("n2") == true)
  }

  @Test
  func `removing a selected open branch selects its sibling, not a child that stays`()
    async throws
  {
    let app = Outline()
    app.open = [1]
    app.selection = 1
    app.changes = [
      { app in
        let children = app.nodes.removeFirst().children ?? []
        app.nodes += children
      }
    ]

    try await run(app, [change])

    #expect(app.selection == 2)
  }

  @Test
  func `a program that refuses the replacement selection is asked once`() async throws {
    let app = Outline()
    app.open = [1]
    app.selection = 11
    app.refuses = true
    app.changes = [{ $0.nodes[0].children?.removeFirst() }, { _ in }, { _ in }]

    try await run(app, [change, change, change])

    #expect(app.written == [12])
  }

  @Test
  func `a refused move leaves the mark of a selection a closed branch hides`()
    async throws
  {
    let app = Outline()
    app.open = [1]
    app.selection = 11
    app.refuses = true
    app.changes = [{ $0.open = [] }, { $0.nodes.removeFirst() }]

    try await run(app, [change, down, down, change])

    // Down asks for the row under the branch each time, and removing it asks for an heir.
    #expect(app.written == [2, 2, 2])
  }

  @Test
  func `a tree that keeps its selection reports the row that takes the place of one`()
    async throws
  {
    let app = Outline()
    app.changes = [{ $0.nodes.remove(at: 1) }]
    app.make = { app in
      AnyView(
        Tree(app.nodes, children: \.children) { TreeItem("n\($0.id)") }
          .onSelect { app.reported.append($0) })
    }

    try await run(app, [down, change])

    #expect(app.reported == [2, 3])
  }

  @Test
  func `a binding is written and onSelect hears it too`() async throws {
    let app = Outline()
    app.selection = 1
    app.make = { app in
      AnyView(
        Tree(app.nodes, children: \.children, selection: app.binding) {
          TreeItem("n\($0.id)")
        }
        .onSelect { app.reported.append($0) })
    }

    try await run(app, [down])

    #expect(app.selection == 2)
    #expect(app.reported == [2])
  }

  @Test
  func `focus arriving does not move a selection that shows no row`() async throws {
    let app = Outline()
    app.selection = 122

    try await run(app, [])

    #expect(app.written.isEmpty)
  }

  @Test
  func `a chevron of a fixed set of open branches selects nothing`() async throws {
    let app = Outline()
    app.selection = 4
    app.make = { app in
      AnyView(
        Tree(app.nodes, children: \.children, selection: app.binding) {
          TreeItem("n\($0.id)")
        }
        .expanded(.constant([1])))
    }

    let click = InputEvent.mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 2, row: 0)))
    try await run(app, [click])

    #expect(app.written.isEmpty)
  }

  @Test
  func `an item that declares itself open again opens again`() async throws {
    let app = Outline()
    app.declaresOpen = true
    app.make = { app in
      AnyView(
        Tree(app.nodes, children: \.children) { node in
          TreeItem("n\(node.id)").expanded(node.id == 1 && app.declaresOpen)
        })
    }
    app.changes = [{ $0.declaresOpen = false }, { $0.declaresOpen = true }]

    let screen = try await listScreen(
      of: { app }, columns: 40, rows: 14, keys: [change, left, change])

    #expect(screen.textRows.contains { $0.contains("n11") })
  }

  @Test
  func `a described surface names a row of another identity by its text`() throws {
    let app = Outline()
    app.selection = 1
    let deliver = try surface(app)

    #expect(try deliver("cursor", .string("4")) == .handled)
    #expect(app.selection == 4)
    #expect(
      try deliver("toggle", .record(["key": .string("1"), "collapsed": .bool(false)]))
        == .handled)
    #expect(app.open == [1])
  }

  @Test
  func `an answer for a row that another has taken is ignored`() throws {
    let app = Outline()
    app.selection = 1
    let deliver = try surface(app)

    #expect(
      try deliver("cursor", .record(["id": .string("4"), "row": .integer(0)])) == .ignored
    )
    #expect(app.selection == 1)
  }

  @Test
  func `a tree of optional identities is answered by text`() async throws {
    struct Item: Identifiable {
      var id: String?
      // swiftlint:disable:next discouraged_optional_collection
      var children: [Self]?
    }
    final class Box { var selection: String?? = .some(nil) }
    let box = Box()
    let app = Outline()
    app.make = { _ in
      AnyView(
        Tree(
          [Item(id: nil), Item(id: "d"), Item(id: "e")], children: \.children,
          selection: Binding<String?>(
            get: { box.selection.flatMap(\.self) }, set: { box.selection = .some($0) })
        ) { TreeItem($0.id ?? "none") })
    }

    try await run(app, [down, down])
    #expect(box.selection == "e")

    let deliver = try surface(app)
    #expect(try deliver("cursor", .string("d")) == .handled)
    #expect(box.selection == "d")
  }

  @Test
  func `text that two rows print names neither`() throws {
    struct Alike: Hashable, CustomStringConvertible {
      var number: Int
      var description: String { "alike" }
    }
    struct Item: Identifiable {
      var id: Alike
      // swiftlint:disable:next discouraged_optional_collection
      var children: [Self]?
    }
    let app = Outline()
    app.make = { _ in
      AnyView(
        Tree(
          [Item(id: Alike(number: 1)), Item(id: Alike(number: 2))], children: \.children
        ) {
          TreeItem("n\($0.id.number)")
        })
    }
    let deliver = try surface(app)

    #expect(try deliver("cursor", .string("alike")) == .ignored)
  }
}
