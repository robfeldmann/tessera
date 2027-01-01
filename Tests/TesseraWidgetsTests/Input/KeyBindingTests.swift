import Foundation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

// MARK: - Fixtures

private func declare(
  _ character: Character, _ label: String, priority: KeyLegendPriority = .standard
)
  -> KeyDeclaration
{
  KeyDeclaration(
    KeyPattern(.character(character)), label: label, event: DescribedEvent(name: label),
    priority: priority)
}

/// A view that declares keys, takes focus or not, and counts what it receives.
private struct Pane: InteractiveKind {
  static var role: String { "pane" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let text: String
  let takesFocus: Bool
  let keys: [KeyDeclaration]
  var takesCharacters = false
  var onReceive: () -> Void = {}

  var keyBindings: [KeyDeclaration] { keys }

  var body: some View {
    TextRows(text)
  }

  /// A pane that takes typed characters, as a text field does.
  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard takesCharacters, case .key(let key) = input, case .character = key.code,
      key.modifiers.isEmpty
    else {
      return nil
    }
    return DescribedEvent(name: "type")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    onReceive()
    return .handled
  }
}

/// A view that takes every key while it is visible, as an open menu does.
private struct Capturer: InteractiveKind {
  static var role: String { "capturer" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  var takesFocus: Bool { false }
  var capturesKeys: Bool { true }
  var keyBindings: [KeyDeclaration] { [declare("m", "choose", priority: 540)] }

  var body: some View {
    TextRows("menu")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// What a test counts while a screen runs.
private final class Tally {
  var quits = 0
  var clears = 0
  var panes: [String] = []
  var applied: [Character] = []
  var rows: [String] = []
}

@MainActor
private final class BindingApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root
  private let tally: Tally

  var body: some View { root() }

  init(_ tally: Tally, _ root: @escaping @MainActor () -> Root) {
    self.root = root
    self.tally = tally
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, case .character(let character) = key.code {
      tally.applied.append(character)
    }
  }
}

/// The legend row, the last of `rows`, before any key and after each key of `keys`.
@MainActor
private func legendRows(
  of root: @escaping @MainActor () -> some View,
  tally: Tally = Tally(),
  columns: Int = 60,
  rows height: Int = 3,
  keys: [KeyCode] = []
) async throws -> [String] {
  var registry = ApplicationRegistry()
  registry.register("bindings", viewports: [.desktop]) { BindingApp(tally, root) }
  var rows: [String] = []
  try await registry.withHeadlessHost(
    "bindings", at: .custom(TerminalSize(columns: columns, rows: height)),
    terminal: TerminalProfile()
  ) { host in
    rows.append(host.screen.textRows[height - 1])
    for code in keys {
      try await host.send(.key(Key(code: code)), queued: [])
      rows.append(host.screen.textRows[height - 1])
    }
  }
  return rows
}

// MARK: - Tests

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Program key bindings` {
  @Test
  func `a key without a label runs its action and is not listed`() async throws {
    let tally = Tally()
    let rows = try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Text("r Rows")
          Spacer()
          KeyLegend()
        }
        .keyBinding("r", label: "") { tally.clears += 1 }
        .keyBinding("q", label: "quit") { tally.quits += 1 }
      }, tally: tally, keys: [.character("r")])
    #expect(rows.allSatisfy { $0.trimmingCharacters(in: .whitespaces) == "q quit" })
    #expect(tally.clears == 1)
    #expect(tally.quits == 0)
  }

  @Test
  func `the legend lists a program's keys after the views' keys, each at its priority`()
    async throws
  {
    let tally = Tally()
    let rows = try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(
            text: "list", takesFocus: true, keys: [declare("j", "move", priority: 550)])
          Pane(
            text: "bar", takesFocus: false, keys: [declare("s", "save", priority: 520)])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 540) { tally.quits += 1 }
        .keyBinding("?", label: "help", priority: 510) {}
      }, tally: tally, keys: [.tab])

    #expect(
      rows == ["j move · s save · q quit · ? help", "j move · s save · q quit · ? help"])
  }

  @Test
  func `the legend drops a program's keys with the others, lowest priority first`()
    async throws
  {
    func rows(columns: Int) async throws -> String {
      try await legendRows(
        of: {
          VStack(alignment: .leading, spacing: 0) {
            Pane(
              text: "list", takesFocus: false, keys: [declare("j", "move", priority: 550)]
            )
            KeyLegend()
          }
          .keyBinding("q", label: "quit", priority: 540) {}
          .keyBinding("r", label: "refresh", priority: 510) {}
        }, columns: columns, rows: 2)[0]
    }

    #expect(try await rows(columns: 40) == "j move · q quit · r refresh")
    #expect(try await rows(columns: 25) == "j move · q quit")
    #expect(try await rows(columns: 20) == "j move · q quit")
  }

  /// The legend of a focused list that has pages and opens its rows, with two keys of the
  /// program's on it.
  private func listLegend(
    refresh: KeyLegendPriority, quit: KeyLegendPriority, quitLabel: String = "quit",
    columns: Int
  ) async throws -> String {
    try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") {
            Item("a").id("a")
            Item("b").id("b")
          }
          .max(.lines(1))
          .onSelect { _ in }
          .onActivate { _ in }
          KeyLegend()
        }
        .keyBinding("r", label: "refresh", priority: refresh) {}
        .keyBinding("q", label: quitLabel, priority: quit) {}
      }, columns: columns, rows: 2)[0]
  }

  @Test
  func `a key at a named level outlasts a view's keys or gives way to them`() async throws
  {
    let low = try await listLegend(refresh: .low, quit: .high, columns: 40)
    let high = try await listLegend(
      refresh: .low, quit: .high, quitLabel: "put the list away", columns: 20)

    // The low key goes before any of the list's, and the high one stays after all of them.
    #expect(low == "↑↓ move · ⇞/⇟ page · ⏎ open · q quit")
    #expect(high == "q put the list away")
  }

  @Test
  func `a key numbered between two of a list's keys drops between them`() async throws {
    var rows: [String] = []
    for columns in [40, 30, 20] {
      rows.append(try await listLegend(refresh: 540, quit: .required, columns: columns))
    }

    // Between the list's `open`, at 535, and its `move`, at 550.
    #expect(
      rows == [
        "↑↓ move · ⏎ open · r refresh · q quit",
        "↑↓ move · r refresh · q quit",
        "↑↓ move · q quit",
      ])
  }

  @Test
  func
    `a program's key runs its action once and the program's own handler never sees it`()
    async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: true, keys: [declare("j", "move")])
          KeyLegend()
        }
        .keyBinding("q", label: "quit") { tally.quits += 1 }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      try await host.send(.key(Key(code: .character("q"))), queued: [])
      try await host.send(.key(Key(code: .tab)), queued: [])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
      try await host.send(.key(Key(code: .character("x"))), queued: [])
    }

    #expect(tally.quits == 2)
    #expect(tally.applied == ["x"])
  }

  @Test
  func `a view's own key is offered first and the program's key of it is not listed`()
    async throws
  {
    let tally = Tally()
    let rows = try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(
            text: "dialog", takesFocus: true,
            keys: [declare("q", "close", priority: 530)]
          ) { tally.panes.append("dialog") }
          Pane(text: "other", takesFocus: true, keys: [])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 540) { tally.quits += 1 }
      }, tally: tally, keys: [.tab, .tab])

    // The dialog has focus at launch, then the other pane has it, then the dialog again: the
    // dialog's key is offered only while the dialog is focused.
    #expect(rows == ["q close", "q quit", "q close"])
  }

  @Test
  func `a key a view of the kinds declares runs for the view and not for the program`()
    async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Pane(
            text: "dialog", takesFocus: true, keys: [declare("q", "close")]
          ) { tally.panes.append("dialog") }
          Pane(text: "other", takesFocus: true, keys: [])
          KeyLegend()
        }
        .keyBinding("q", label: "quit") { tally.quits += 1 }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      try await host.send(.key(Key(code: .character("q"))), queued: [])
      try await host.send(.key(Key(code: .tab)), queued: [])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
    }

    #expect(tally.panes == ["dialog"])
    #expect(tally.quits == 1)
  }

  @Test
  func `a key scoped to focus is on offer only while the view holds the focused view`()
    async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    var rows: [String] = []
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Pane(
            text: "log", takesFocus: true, keys: [declare("j", "scroll", priority: 550)]
          )
          .keyBinding("c", label: "clear", priority: 530, when: .focused) {
            tally.clears += 1
          }
          Pane(
            text: "tail", takesFocus: true, keys: [declare("t", "follow", priority: 550)])
          KeyLegend()
        }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 60, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[2])
      for code in [KeyCode.character("c"), .tab, .character("c"), .tab] {
        try await host.send(.key(Key(code: code)), queued: [])
        rows.append(host.screen.textRows[2])
      }
    }

    // The log pane has focus at launch, so the scoped key is on offer; while the tail pane
    // has focus it is not, and goes on to the program.
    #expect(
      rows == [
        "j scroll · c clear", "j scroll · c clear", "t follow", "t follow",
        "j scroll · c clear",
      ])
    #expect(tally.clears == 1)
    #expect(tally.applied == ["c"])
  }

  @Test
  func `a key scoped to focus in a view with nothing focusable in it is never on offer`()
    async throws
  {
    let tally = Tally()
    let rows = try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "bar", takesFocus: false, keys: [])
            .keyBinding("c", label: "clear", when: .focused) { tally.clears += 1 }
          Pane(text: "list", takesFocus: true, keys: [declare("j", "move")])
          KeyLegend()
        }
      }, tally: tally, keys: [.tab])

    #expect(rows == ["j move", "j move"])
  }

  @Test
  func `a key that is not enabled is not listed and goes on to the program`() async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    var rows: [String] = []
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: false, keys: [declare("j", "move")])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", isEnabled: false) { tally.quits += 1 }
        .keyBinding("no such key", label: "never") { tally.quits += 1 }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[1])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
    }

    #expect(rows == ["j move"])
    #expect(tally.quits == 0)
    #expect(tally.applied == ["q"])
  }

  @Test
  func `a view that captures input takes the key and the legend lists its keys alone`()
    async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    var rows: [String] = []
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Capturer()
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 540) { tally.quits += 1 }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[1])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
    }

    #expect(rows == ["m choose"])
    #expect(tally.quits == 0)
    #expect(tally.applied.isEmpty)
  }

  @Test
  func `a key's label and action are the ones the model has now`() async throws {
    let tally = Tally()
    var registry = ApplicationRegistry()
    var rows: [String] = []
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        let count = tally.applied.count
        return VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: false, keys: [])
          KeyLegend()
        }
        .keyBinding("q", label: "quit \(count)") { tally.panes.append("q\(count)") }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 2)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[1])
      try await host.send(.key(Key(code: .character("x"))), queued: [])
      rows.append(host.screen.textRows[1])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
    }

    #expect(rows == ["q quit 0", "q quit 1"])
    #expect(tally.panes == ["q1"])
  }

  @Test
  func `a chord is one key and a program's key with a modifier is matched with it`()
    async throws
  {
    let tally = Tally()
    var registry = ApplicationRegistry()
    var rows: [String] = []
    registry.register("bindings", viewports: [.desktop]) {
      BindingApp(tally) {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: false, keys: [])
          KeyLegend()
        }
        .keyBinding("ctrl", "q", label: "quit") { tally.quits += 1 }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 40, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[1])
      try await host.send(.key(Key(code: .character("q"))), queued: [])
      try await host.send(
        .key(Key(code: .character("q"), modifiers: .control)), queued: [])
    }

    #expect(rows == ["⌃q quit"])
    #expect(tally.quits == 1)
    #expect(tally.applied == ["q"])
  }
}

// MARK: - The legend check

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Program key bindings and the legend check` {
  private func failures(of root: @escaping @MainActor () -> some View, script: String)
    async throws -> [String]
  {
    var registry = ApplicationRegistry()
    registry.register("bindings", viewports: [.desktop]) { BindingApp(Tally(), root) }
    let report = await ScenarioPlayer.run(
      try ScenarioParser.parse(script, file: "t.scn", knownApps: ["bindings"]),
      name: "t.scn", registry: registry)
    return report.failures.map(\.message)
  }

  @Test
  func `every key a program declares is handled at every step`() async throws {
    let failures = try await failures(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: true, keys: [declare("j", "move")])
          Pane(text: "bar", takesFocus: false, keys: [declare("q", "close")])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 540) {}
        .keyBinding("c", label: "clear", when: .focused) {}
      },
      script: """
        app bindings
        size 40x4
        check legend-keys-handled
        key Tab
        check legend-keys-handled
        key Tab
        check legend-keys-handled
        """)

    #expect(failures.isEmpty)
  }

  @Test
  func
    `a program key that the graph answers by moving focus is neither listed nor flagged`()
    async throws
  {
    let failures = try await failures(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: true, keys: [])
          KeyLegend()
        }
        .keyBinding("Tab", label: "next") {}
      },
      script: """
        app bindings
        size 40x4
        check legend-keys-handled
        """)

    #expect(failures.isEmpty)
  }
}

// MARK: - The described tree

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Program key bindings in the described tree` {
  @Test
  func `a key binding is no node of the tree and its view's node stands in its place`()
    throws
  {
    let root = try describedRoot(
      VStack(alignment: .leading, spacing: 0) {
        TextRows("one")
        Pane(text: "two", takesFocus: false, keys: [])
      }
      .keyBinding("q", label: "quit") {})

    #expect(root.viewDescription?.role == "col")
    #expect(root.children.map { $0.viewDescription?.role } == [nil, "pane"])
  }
}

// MARK: - Routing, graph level

@MainActor
private func routedGraph(
  columns: Int = 40, rows: Int = 8, @ViewBuilder _ root: () -> some View
) -> ViewGraph {
  let content = root()
  let graph = ViewGraph(
    root: { content }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press(_ graph: ViewGraph, _ code: KeyCode) -> DispatchRecord {
  let event = InputEvent.key(Key(code: code))
  _ = graph.dispatch(event)
  return graph.lastDispatch ?? DispatchRecord(event: event, disposition: .ignored)
}

@MainActor
private func legendLabels(_ graph: ViewGraph) -> [String] {
  DeclaredKey.legendKeys(from: graph.keyDeclarations()).map(\.declaration.label)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Program key bindings and the views that take keys` {
  @Test
  func `a key a view outside the focus path takes does not run the program's action`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "list", takesFocus: true, keys: [declare("j", "move")])
        Pane(text: "bar", takesFocus: false, keys: [declare("q", "close")]) {
          tally.panes.append("bar")
        }
      }
      .keyBinding("q", label: "quit") { tally.quits += 1 }
    }
    _ = press(graph, .tab)
    let record = press(graph, .character("q"))

    #expect(tally.quits == 0)
    #expect(tally.panes == ["bar"])
    #expect(record.stage == .declared)
  }

  @Test
  func `a key a button takes runs the button and not the program's action`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Save") { tally.panes.append("save") }.keyboardShortcut("q")
      }
      .keyBinding("q", label: "quit") { tally.quits += 1 }
    }
    let record = press(graph, .character("q"))

    #expect(tally.panes == ["save"])
    #expect(tally.quits == 0)
    #expect(record.stage == .declared)
  }

  @Test
  func `a key a busy button takes does nothing and does not run the program's action`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Save") { tally.panes.append("save") }.keyboardShortcut("q").busy()
      }
      .keyBinding("q", label: "quit") { tally.quits += 1 }
    }
    let record = press(graph, .character("q"))

    #expect(tally.panes.isEmpty)
    #expect(tally.quits == 0)
    #expect(record.stage == .declared)
  }

  @Test
  func
    `a program's key is listed beside a visible button of the same key only as the button`()
  {
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Save") {}.keyboardShortcut("q")
      }
      .keyBinding("q", label: "quit") {}
    }

    #expect(!legendLabels(graph).contains("quit"))
  }

  @Test
  func `a key drawn by a view that is not offered it does not hide the program's key`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(
          text: "row", takesFocus: true,
          keys: [
            KeyDeclaration(
              KeyPattern(.character("x")), label: "mark",
              event: DescribedEvent(name: "mark"), isDrawn: true)
          ])
        Pane(text: "other", takesFocus: true, keys: [])
      }
      .keyBinding("x", label: "extra") { tally.quits += 1 }
    }
    _ = press(graph, .tab)

    #expect(legendLabels(graph) == ["extra"])
    _ = press(graph, .character("x"))
    #expect(tally.quits == 1)
  }

  @Test
  func `a program key that the graph answers by moving focus is not listed`() {
    let withFocus = routedGraph {
      Pane(text: "list", takesFocus: true, keys: [])
        .keyBinding("Tab", label: "next") {}
    }
    let without = routedGraph {
      Pane(text: "list", takesFocus: false, keys: [])
        .keyBinding("Tab", label: "next") {}
    }

    #expect(legendLabels(withFocus).isEmpty)
    #expect(legendLabels(without) == ["next"])
  }

  @Test
  func `a program key a focused view takes as typed text is not listed and does not run`()
  {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "field", takesFocus: true, keys: []) {
          tally.panes.append("typed")
        }
        .typingCharacters()
        Pane(text: "other", takesFocus: true, keys: [])
      }
      .keyBinding("q", label: "quit") { tally.quits += 1 }
    }

    #expect(legendLabels(graph).isEmpty)
    _ = press(graph, .character("q"))
    #expect(tally.quits == 0)
    #expect(tally.panes == ["typed"])
  }

  @Test
  func `a key another view declares is not listed while the focused view types it`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(
          text: "tabs", takesFocus: false,
          keys: [
            declare("]", "view"),
            KeyDeclaration(
              KeyPattern(.function(2)), label: "rename",
              event: DescribedEvent(name: "rename")),
          ]
        )
        Pane(text: "field", takesFocus: true, keys: []) {
          tally.panes.append("typed")
        }
        .typingCharacters()
      }
    }

    #expect(legendLabels(graph) == ["rename"])
    _ = press(graph, .character("]"))
    #expect(tally.panes == ["typed"])
  }

  @Test
  func `views with the same key are offered it on the focus path first, innermost out`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "first", takesFocus: true, keys: [])
          .keyBinding("x", label: "first") { tally.panes.append("first") }
        Pane(text: "second", takesFocus: true, keys: [])
          .keyBinding("x", label: "second") { tally.panes.append("second") }
      }
      .keyBinding("x", label: "outer") { tally.panes.append("outer") }
    }
    _ = press(graph, .tab)

    #expect(legendLabels(graph) == ["second"])
    _ = press(graph, .character("x"))
    #expect(tally.panes == ["second"])
  }

  @Test
  func `views off the focus path are listed after those on it in innermost first order`()
  {
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "first", takesFocus: true, keys: [])
          .keyBinding("a", label: "first-a") {}
        Pane(text: "second", takesFocus: true, keys: [])
          .keyBinding("b", label: "second-b") {}
      }
      .keyBinding("c", label: "outer-c") {}
    }
    _ = press(graph, .tab)

    #expect(legendLabels(graph) == ["second-b", "outer-c", "first-a"])
  }

  @Test
  func `a view with no room neither lists nor runs its program key`() {
    let tally = Tally()
    let graph = routedGraph(rows: 1) {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("only row")
        TextRows("no room")
          .keyBinding("q", label: "quit") { tally.quits += 1 }
      }
    }
    _ = press(graph, .character("q"))

    #expect(legendLabels(graph).isEmpty)
    #expect(tally.quits == 0)
  }

  @Test
  func `a dispatch path holds only the identities the described tree has`() throws {
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "list", takesFocus: true, keys: [declare("j", "move")])
      }
      .keyBinding("q", label: "quit") {}
    }
    _ = press(graph, .tab)
    let record = press(graph, .character("q"))

    func identities(_ node: DescribedNode) -> [NodeIdentity] {
      [node.identity] + node.children.flatMap(identities)
    }
    let known = graph.describedNodes().flatMap(identities)
    #expect(record.stage == .program)
    #expect(record.path.allSatisfy(known.contains))
    #expect(record.handler.map(known.contains) == true)
  }

  @Test
  func `a button's key beside a view that holds a program key runs the button alone`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("a").keyBinding("q", label: "quit") { tally.quits += 1 }
        Button("Save") { tally.panes.append("save") }.keyboardShortcut("q")
      }
    }
    let record = press(graph, .character("q"))

    #expect(tally.panes == ["save"])
    #expect(tally.quits == 0)
    #expect(record.stage == .declared)
  }

  @Test
  func
    `a program key beside a button that draws another key is listed and the drawn one is not`()
  {
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Save") {}.keyboardShortcut("q")
      }
      .keyBinding("q", label: "quit") {}
      .keyBinding("r", label: "refresh") {}
    }

    #expect(legendLabels(graph) == ["refresh"])
  }

  @Test
  func `a program key on a collection names a node of the described tree`() {
    for (graph, name) in [
      (
        routedGraph {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<2, id: \.self) { TextRows("row \($0)") }
              .keyBinding("q", label: "quit") {}
          }
        }, "collection"
      ),
      (
        routedGraph {
          VStack(alignment: .leading, spacing: 0) {
            TextRows("one")
            Spacer().frame(width: 2, height: 1).keyBinding("q", label: "quit") {}
          }
        }, "childless"
      ),
    ] {
      let record = press(graph, .character("q"))
      func identities(_ node: DescribedNode) -> [NodeIdentity] {
        [node.identity] + node.children.flatMap(identities)
      }
      let known = graph.describedNodes().flatMap(identities)
      let declared = graph.keyDeclarations().map(\.node)

      #expect(record.stage == .program, "\(name)")
      #expect(record.handler.map(known.contains) == true, "\(name)")
      #expect(declared.allSatisfy(known.contains), "\(name)")
    }
  }

  @Test
  func `a program key with a kind's label on the same view joins the kind's entry`() {
    let graph = routedGraph {
      Pane(text: "list", takesFocus: false, keys: [declare("j", "move", priority: 550)])
        .keyBinding("x", label: "move") {}
    }
    let keys = DeclaredKey.legendKeys(from: graph.keyDeclarations())

    #expect(keys.map(\.declaration.label) == ["move", "move"])
    #expect(keys.map(\.declaration.priority) == [550, .standard])
  }

  @Test
  func `two keys on one view send events that tell them apart`() {
    let graph = routedGraph {
      TextRows("only")
        .keyBinding("a", label: "first") {}
        .keyBinding("b", label: "second") {}
    }
    let sent = [KeyCode.character("a"), .character("b")].map {
      press(graph, $0).describedEvent
    }

    #expect(sent[0] != sent[1])
    #expect(sent.allSatisfy { $0?.name == "keyBinding" })
  }

  @Test
  func `an unhandled key walks the tree once when the program declares no key`() {
    let graph = routedGraph(rows: 24) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(0..<20, id: \.self) { index in
          Pane(text: "row \(index)", takesFocus: false, keys: [declare("j", "move")])
        }
      }
    }
    let before = graph.inputWalkVisits
    _ = press(graph, .character("z"))

    #expect(graph.inputWalkVisits - before == graph.statistics.nodesCreated)
  }
}

/// The letters a row kind takes for ↑, ↓, Home and End, and the row of `a`, `b` and `c`
/// the list below moves to from `b` for each.
private let rowLetters: [(letter: Character, row: String)] = [
  ("j", "c"), ("k", "a"), ("g", "a"), ("G", "c"),
]

/// A list of three rows with `b` selected whose selection the tally records.
@MainActor
private func rowList(_ tally: Tally, reads: Bool = true) -> some View {
  let list = List(selection: "b") {
    Item("a").id("a")
    Item("b").id("b")
    Item("c").id("c")
  }
  return reads ? list.onSelect { tally.rows.append($0) } : list
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Program keys and the letters a row kind takes` {
  @Test(arguments: rowLetters)
  func `a list focused from launch takes the letter and the program's key does not run`(
    letter: Character, row: String
  ) {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        rowList(tally)
      }
      .keyBinding(String(letter), label: "mine") { tally.quits += 1 }
    }
    let record = press(graph, .character(letter))

    #expect(tally.rows == [row])
    #expect(tally.quits == 0)
    #expect(record.stage == .focused)
  }

  @Test(arguments: rowLetters)
  func `an inert list leaves the letter to the program's key`(
    letter: Character, row: String
  ) {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        rowList(tally).inert()
      }
      .keyBinding(String(letter), label: "mine") { tally.quits += 1 }
    }
    let record = press(graph, .character(letter))

    #expect(tally.rows.isEmpty)
    #expect(tally.quits == 1)
    #expect(record.stage == .program)
  }

  @Test(arguments: rowLetters)
  func `a list beside the focused view leaves the letter to the program`(
    letter: Character, row: String
  ) {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "field", takesFocus: true, keys: [])
        rowList(tally)
      }
      .keyBinding(String(letter), label: "mine") { tally.quits += 1 }
    }
    let record = press(graph, .character(letter))

    #expect(tally.rows.isEmpty)
    #expect(tally.quits == 1)
    #expect(record.stage == .program)
  }

  @Test(arguments: rowLetters)
  func `a list the program does not read leaves the letter to the program`(
    letter: Character, row: String
  ) {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        rowList(tally, reads: false)
      }
      .keyBinding(String(letter), label: "mine") { tally.quits += 1 }
    }
    let nothing = press(graph, .character(letter))
    _ = press(graph, .tab)
    let focused = press(graph, .character(letter))

    #expect(tally.quits == 2)
    #expect(nothing.stage == .program)
    #expect(focused.stage == .program)
  }

  @Test
  func `a button's key of the letter loses to the focused list`() {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Down") { tally.panes.append("down") }.keyboardShortcut("j")
        rowList(tally)
      }
    }
    _ = press(graph, .tab)
    let record = press(graph, .character("j"))

    #expect(tally.rows == ["c"])
    #expect(tally.panes.isEmpty)
    #expect(record.stage == .focused)
  }

  @Test
  func
    `the list has focus from launch and takes the letter before or after a button of it`()
  {
    let before = Tally()
    let buttonFirst = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Button("Down") { before.panes.append("down") }.keyboardShortcut("j")
        rowList(before)
      }
    }
    let after = Tally()
    let listFirst = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        rowList(after)
        Button("Down") { after.panes.append("down") }.keyboardShortcut("j")
      }
    }
    let first = press(buttonFirst, .character("j"))
    let second = press(listFirst, .character("j"))

    #expect(before.rows == ["c"])
    #expect(before.panes.isEmpty)
    #expect(first.stage == .focused)
    #expect(after.rows == ["c"])
    #expect(after.panes.isEmpty)
    #expect(second.stage == .focused)
  }

  @Test
  func
    `a button beside the focused view takes the letter and the list beside it does not`()
  {
    let tally = Tally()
    let graph = routedGraph {
      VStack(alignment: .leading, spacing: 0) {
        Pane(text: "field", takesFocus: true, keys: [])
        rowList(tally)
        Button("Down") { tally.panes.append("down") }.keyboardShortcut("j")
      }
    }
    let record = press(graph, .character("j"))

    #expect(tally.panes == ["down"])
    #expect(tally.rows.isEmpty)
    #expect(record.stage == .declared)
  }

  @Test
  func `a table and a tree have focus from launch and take the letters as a list does`() {
    let tally = Tally()
    let graph = routedGraph(rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        TableControl(
          columns: [TableControlColumn("name", head: "Name", grow: 1)],
          rows: ["a", "b", "c"].map { TableControlRow($0, cells: ["name": .text($0)]) }
        )
        .selectable()
        .selected("b")
        .onSelect { tally.rows.append($0) }
      }
      .keyBinding("j", label: "mine") { tally.quits += 1 }
    }
    let down = press(graph, .character("j"))
    let last = press(graph, .character("G"))

    #expect(tally.rows == ["c", "c"])
    #expect(tally.quits == 0)
    #expect(down.stage == .focused)
    #expect(last.stage == .focused)

    let tree = routedGraph(rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        TreeControl([TreeNode("a", id: "a"), TreeNode("b", id: "b")])
          .cursor("a")
          .onCursor { tally.rows.append($0) }
      }
      .keyBinding("j", label: "mine") { tally.quits += 1 }
    }
    let next = press(tree, .character("j"))

    #expect(tally.rows == ["c", "c", "b"])
    #expect(tally.quits == 0)
    #expect(next.stage == .focused)
  }
}

extension Pane {
  fileprivate func typingCharacters() -> Self {
    var copy = self
    copy.takesCharacters = true
    return copy
  }
}
