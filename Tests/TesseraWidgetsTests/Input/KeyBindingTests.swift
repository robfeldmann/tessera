import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

private func declare(_ character: Character, _ label: String, priority: Double = 0)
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
  var onReceive: () -> Void = {}

  var keyBindings: [KeyDeclaration] { keys }

  var body: some View {
    TesseraCore.Text(text)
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
  var keyBindings: [KeyDeclaration] { [declare("m", "choose", priority: 4)] }

  var body: some View {
    TesseraCore.Text("menu")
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
  func `the legend lists a program's keys after the views' keys, each at its priority`()
    async throws
  {
    let tally = Tally()
    let rows = try await legendRows(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Pane(text: "list", takesFocus: true, keys: [declare("j", "move", priority: 5)])
          Pane(text: "bar", takesFocus: false, keys: [declare("s", "save", priority: 2)])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 4) { tally.quits += 1 }
        .keyBinding("?", label: "help", priority: 1) {}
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
              text: "list", takesFocus: false, keys: [declare("j", "move", priority: 5)])
            KeyLegend()
          }
          .keyBinding("q", label: "quit", priority: 4) {}
          .keyBinding("r", label: "refresh", priority: 1) {}
        }, columns: columns, rows: 2)[0]
    }

    #expect(try await rows(columns: 40) == "j move · q quit · r refresh")
    #expect(try await rows(columns: 25) == "j move · q quit")
    #expect(try await rows(columns: 20) == "j move · q quit")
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
            keys: [declare("q", "close", priority: 3)]
          ) { tally.panes.append("dialog") }
          Pane(text: "other", takesFocus: true, keys: [])
          KeyLegend()
        }
        .keyBinding("q", label: "quit", priority: 4) { tally.quits += 1 }
      }, tally: tally, keys: [.tab, .tab])

    // Nothing has focus, then the dialog has it, then the other pane: the dialog's key is
    // offered only while the dialog is focused or nothing is.
    #expect(rows == ["q close", "q close", "q quit"])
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
      try await host.send(.key(Key(code: .tab)), queued: [])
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
          Pane(text: "log", takesFocus: true, keys: [declare("j", "scroll", priority: 5)])
            .keyBinding("c", label: "clear", priority: 3, when: .focused) {
              tally.clears += 1
            }
          Pane(
            text: "tail", takesFocus: true, keys: [declare("t", "follow", priority: 5)])
          KeyLegend()
        }
      }
    }
    try await registry.withHeadlessHost(
      "bindings", at: .custom(TerminalSize(columns: 60, rows: 3)),
      terminal: TerminalProfile()
    ) { host in
      rows.append(host.screen.textRows[2])
      try await host.send(.key(Key(code: .character("c"))), queued: [])
      for code in [KeyCode.tab, .character("c"), .tab, .character("c")] {
        try await host.send(.key(Key(code: code)), queued: [])
        rows.append(host.screen.textRows[2])
      }
    }

    // Nothing holds focus at first, so the scoped key is not on offer and goes on to the
    // program: only the log pane's focus puts it there.
    #expect(
      rows == [
        "j scroll · t follow", "j scroll · c clear", "j scroll · c clear", "t follow",
        "t follow",
      ])
    #expect(tally.clears == 1)
    #expect(tally.applied == ["c", "c"])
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
        .keyBinding("q", label: "quit", priority: 4) { tally.quits += 1 }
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
        .keyBinding("q", label: "quit", priority: 4) {}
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
  func `a program key that the graph answers by moving focus is flagged`() async throws {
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

    #expect(failures.count == 1)
    #expect(
      failures.first?.contains("the legend lists Tab (next) and it is not handled")
        == true)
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
        TesseraCore.Text("one")
        Pane(text: "two", takesFocus: false, keys: [])
      }
      .keyBinding("q", label: "quit") {})

    #expect(root.viewDescription?.role == "col")
    #expect(root.children.map { $0.viewDescription?.role } == [nil, "pane"])
  }
}
