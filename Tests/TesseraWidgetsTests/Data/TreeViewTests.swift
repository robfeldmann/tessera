import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

// A leaf is a value with no children, which an empty branch is not.
private struct File: Identifiable {
  let name: String
  var id: String { name }
  var children: [Self]?  // swiftlint:disable:this discouraged_optional_collection
}

private let project = [
  File(
    name: "Sources",
    children: [File(name: "main.swift"), File(name: "lib.swift")]),
  File(name: "Tests", children: []),
  File(name: "README.md"),
]

@MainActor
private final class Files: @MainActor Application {
  var files = project
  var path: String?
  var open: Set<String> = []
  var activated: [String] = []
  /// What the program does when it hears the key `x`.
  var change: (@MainActor (Files) -> Void)?
  var make: @MainActor (Files) -> AnyView = { app in
    AnyView(
      Tree(
        app.files, children: \.children,
        selection: Binding(get: { app.path }, set: { app.path = $0 })
      ) { file in
        TreeItem(file.name)
      }
      .expanded(Binding(get: { app.open }, set: { app.open = $0 }))
      .onActivate { app.activated.append($0) })
  }

  var body: some View { make(self) }

  /// The same view in an application of its own.
  static func again(_ app: Files) -> Files {
    let copy = Files()
    copy.make = app.make
    copy.change = app.change
    return copy
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x") {
      change?(self)
    }
  }
}

private let down = InputEvent.key(Key(code: .down))
private let up = InputEvent.key(Key(code: .up))
private let right = InputEvent.key(Key(code: .right))
private let left = InputEvent.key(Key(code: .left))
private let enter = InputEvent.key(Key(code: .enter))
private let space = InputEvent.key(Key(code: .character(" ")))
private let change = InputEvent.key(Key(code: .character("x")))

private func click(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

@MainActor
private func rows(
  _ app: Files, _ events: [InputEvent] = [], columns: Int = 40, height: Int = 12
) async throws -> [String] {
  try await listScreen(of: { app }, columns: columns, rows: height, keys: events).textRows
    .map { String($0.reversed().drop(while: \.isWhitespace).reversed()) }
}

private let shut = "▸"
private let open = "▾"
private let mark = "▌"

/// The names of the rows drawn, without their glyphs.
private func names(_ rows: [String]) -> [String] {
  rows.map { $0.drop { !$0.isLetter }.description }.filter { !$0.isEmpty }
}

private func selected(_ rows: [String]) -> [String] {
  names(rows.filter { $0.hasPrefix(mark) })
}

/// An identity every value of which prints alike.
private struct Alike: Hashable, CustomStringConvertible {
  let number: Int
  var description: String { "alike" }
}

private struct Entry {
  let key: Alike
  let title: String
  var children: [Self]?  // swiftlint:disable:this discouraged_optional_collection
}

/// A tree of items that count how often their children and their row are asked for.
private final class Counted {
  let name: String
  private let below: [Counted]?  // swiftlint:disable:this discouraged_optional_collection
  private(set) var reads = 0
  var rows = 0
  var children: [Counted]? {  // swiftlint:disable:this discouraged_optional_collection
    reads += 1
    return below
  }

  // swiftlint:disable:next discouraged_optional_collection
  init(_ name: String, _ below: [Counted]? = nil) {
    self.name = name
    self.below = below
  }
}

@Suite
@MainActor
struct TreeViewTests {
  @Test
  func `the selection is read from the program and written back to it`() async throws {
    let app = Files()
    app.path = "Tests"
    let shown1 = try await rows(app)
    #expect(selected(shown1) == ["Tests"])

    let after = try await rows(app, [down])

    #expect(app.path == "README.md")
    #expect(selected(after) == ["README.md"])
  }

  @Test
  func `a tree with no selection given keeps its own and tells the program`()
    async throws
  {
    let app = Files()
    app.make = { app in
      AnyView(
        Tree(app.files, children: \.children) { TreeItem($0.name) }
          .onSelect { app.path = $0 })
    }

    let after = try await rows(app, [down, down])

    #expect(selected(after) == ["README.md"])
    #expect(app.path == "README.md")
  }

  @Test
  func `a constant selection stays while branches still fold`() async throws {
    let app = Files()
    app.make = { app in
      AnyView(
        Tree(app.files, children: \.children, selection: .constant("Sources")) {
          TreeItem($0.name)
        }
        .onActivate { app.activated.append($0) })
    }

    let after = try await rows(app, [down, down, enter, right])

    #expect(selected(after) == ["Sources"])
    #expect(names(after).contains("main.swift"))
    #expect(app.activated.isEmpty)
  }

  @Test
  func `the open branches are read from the program and written back to it`()
    async throws
  {
    let app = Files()
    app.open = ["Sources"]
    let shown2 = try await rows(app)
    #expect(names(shown2).contains("lib.swift"))

    let after = try await rows(app, [left])

    #expect(app.open.isEmpty)
    #expect(!names(after).contains("lib.swift"))

    _ = try await rows(app, [down, right])
    #expect(app.open == ["Tests"])
  }

  @Test
  func `a tree with no open set given starts as its items say and then keeps the folds`()
    async throws
  {
    let app = Files()
    app.make = { app in
      AnyView(
        Tree(app.files, children: \.children) { file in
          TreeItem(file.name).expanded(file.name == "Sources")
        })
    }
    let shown3 = try await rows(app)
    #expect(names(shown3).contains("lib.swift"))

    let after = try await rows(app, [left, change])

    #expect(!names(after).contains("lib.swift"))
  }

  @Test(arguments: [true, false])
  func `a branch filtered out and restored stays open`(isProgramKept: Bool) async throws {
    let app = Files()
    if !isProgramKept {
      app.make = { app in
        AnyView(Tree(app.files, children: \.children) { TreeItem($0.name) })
      }
    }
    var states: [[String]] = []
    app.change = { app in
      app.files = app.files.count == project.count ? Array(project.dropFirst()) : project
    }

    states.append(names(try await rows(app, [right, change])))
    states.append(names(try await rows(Files.again(app), [right, change, change])))

    #expect(!states[0].contains("Sources"))
    #expect(states[1].contains("lib.swift"))
  }

  @Test
  func `a removed selection moves to the row after it, or else the one before`()
    async throws
  {
    let app = Files()
    app.open = ["Sources"]
    app.path = "main.swift"
    app.change = { app in
      app.files[0].children?.removeAll { $0.name == "main.swift" }
    }
    let shown4 = try await rows(app, [change])
    #expect(selected(shown4) == ["lib.swift"])
    #expect(app.path == "lib.swift")

    app.path = "README.md"
    app.change = { $0.files.removeLast() }
    let shown5 = try await rows(app, [change])
    #expect(selected(shown5) == ["Tests"])
    #expect(app.path == "Tests")
  }

  @Test
  func `folding a branch over the selection by its chevron selects the branch`()
    async throws
  {
    let app = Files()
    app.open = ["Sources"]
    app.path = "lib.swift"

    let after = try await rows(app, [click(column: 2, row: 0)])

    #expect(app.path == "Sources")
    #expect(selected(after) == ["Sources"])
  }

  @Test
  func `a program that folds a branch over its selection keeps the selection`()
    async throws
  {
    let app = Files()
    app.open = ["Sources"]
    app.path = "lib.swift"
    app.change = { $0.open = [] }

    let after = try await rows(app, [change])

    #expect(app.path == "lib.swift")
    #expect(selected(after) == ["Sources"])
  }

  @Test
  func `values whose identities print alike are told apart`() async throws {
    let entries = [
      Entry(
        key: Alike(number: 1), title: "one",
        children: [
          Entry(key: Alike(number: 2), title: "two")
        ]),
      Entry(
        key: Alike(number: 3), title: "three",
        children: [
          Entry(key: Alike(number: 4), title: "four")
        ]),
    ]
    let app = Files()
    var path: Alike?
    var expanded: Set<Alike> = []
    app.make = { _ in
      AnyView(
        Tree(
          entries, id: \.key, children: \.children,
          selection: Binding(get: { path }, set: { path = $0 })
        ) { TreeItem($0.title) }
        .expanded(Binding(get: { expanded }, set: { expanded = $0 })))
    }

    let after = try await rows(app, [down, right, down])

    #expect(expanded == [Alike(number: 3)])
    #expect(path == Alike(number: 4))
    #expect(selected(after) == ["four"])
    #expect(!names(after).contains("two"))
  }

  @Test
  func `an empty tree shows its text and answers no key`() async throws {
    let app = Files()
    app.files = []
    app.make = { app in
      AnyView(
        Tree(
          app.files, children: \.children,
          selection: Binding(get: { app.path }, set: { app.path = $0 })
        ) { TreeItem($0.name) }
        .empty("No files")
        .onActivate { app.activated.append($0) })
    }

    let after = try await rows(app, [down, enter, right])

    #expect(after.contains { $0.contains("No files") })
    #expect(app.path == nil)
    #expect(app.activated.isEmpty)
  }

  @Test
  func `an item leads with its icon in its tone`() async throws {
    let app = Files()
    app.make = { app in
      AnyView(
        Tree(app.files, children: \.children, selection: "README.md") { file in
          TreeItem(file.name)
            .icon(file.children == nil ? .file : .folder)
            .tone(file.name == "Tests" ? .warning : nil)
        })
    }

    let screen = try await listScreen(
      of: { app }, columns: 40, rows: 12, profile: TerminalProfile(glyphs: .nerdFont))
    let lines = screen.textRows
    let folder = try #require(lines[0].first { !" ▸▌".contains($0) && !$0.isLetter })
    let file = try #require(lines[2].first { !" ▸▌".contains($0) && !$0.isLetter })
    let drawn = styles(of: folder, in: screen)

    #expect(folder != file)
    // The two folders, neither of them selected, differ only by the tone.
    #expect(drawn.count == 2 && drawn[0] != drawn[1])
  }

  @Test
  func `only a leaf is activated, and Enter folds a branch`() async throws {
    let app = Files()

    let after = try await rows(app, [enter])
    #expect(app.open == ["Sources"])
    #expect(app.activated.isEmpty)
    #expect(names(after).contains("main.swift"))

    _ = try await rows(app, [down, enter])
    #expect(app.activated == ["main.swift"])
  }

  @Test
  func `a disabled tree neither moves nor folds nor activates`() async throws {
    let app = Files()
    app.path = "README.md"
    app.make = { app in
      AnyView(
        Tree(
          app.files, children: \.children,
          selection: Binding(get: { app.path }, set: { app.path = $0 })
        ) { TreeItem($0.name) }
        .expanded(Binding(get: { app.open }, set: { app.open = $0 }))
        .onActivate { app.activated.append($0) }
        .disabled(true))
    }

    _ = try await rows(app, [up, enter, up, right, click(column: 2, row: 0)])

    #expect(app.path == "README.md")
    #expect(app.open.isEmpty)
    #expect(app.activated.isEmpty)
  }

  @Test(arguments: [40, 14, 8])
  func `a title too long for its row ends in a cut mark`(columns: Int) async throws {
    let app = Files()
    app.files = [File(name: "a very long file name that no narrow tree can hold.swift")]

    let after = try await rows(app, columns: columns)

    #expect(after[0].contains("…"))
    #expect(after[0].count <= columns)
    #expect(after.dropFirst().joined().isEmpty)
  }

  @Test
  func `the items under a closed branch are never read`() {
    let deep = Counted("deep")
    let inner = Counted("inner", [deep])
    let top = [Counted("shut", [inner]), Counted("leaf")]
    let app = Files()
    app.make = { _ in
      AnyView(
        Tree(top, id: \.name, children: \.children) { item in
          item.rows += 1
          return TreeItem(item.name)
        })
    }
    let press = running(app)

    press(.down)
    press(.up)

    #expect([inner.reads, inner.rows, deep.reads, deep.rows] == [0, 0, 0, 0])
  }

  @Test
  func `a key press builds the rows once`() {
    let top = (0..<20).map { Counted("item \($0)") }
    let app = Files()
    app.make = { _ in
      AnyView(Tree(top, id: \.name, children: \.children) { TreeItem($0.name) })
    }
    let press = running(app)
    press(.down)

    let before = top[19].reads
    press(.down)

    #expect(top[19].reads - before == 1)
  }
}

/// A laid out graph of `app` with its tree focused, and what presses a key on it.
@MainActor
private func running(_ app: Files) -> (KeyCode) -> Void {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 12))
  graph.layoutIfNeeded()
  let press = { (code: KeyCode) in
    _ = Step.run(
      app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
  }
  press(.tab)
  return press
}
