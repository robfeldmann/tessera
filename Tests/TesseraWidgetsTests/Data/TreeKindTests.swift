import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let mono = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

private func muted(_ text: String) -> TextSpan {
  TextSpan(text, tokens: [.muted])
}

/// The default state: an open folder holding two files and a closed folder, an open folder
/// with no children, and a file.
private let defaultNodes = [
  TreeNode(
    "src", id: "src", icon: .folder,
    children: [
      TreeNode("main.rs", id: "src/main.rs", icon: .fileCode),
      TreeNode([muted("lib.rs")], id: "src/lib.rs", icon: .fileCode),
      TreeNode(
        "kinds", id: "src/kinds", icon: .folder,
        children: [TreeNode("data.rs", id: "src/kinds/data.rs", icon: .fileCode)]
      )
      .open(false),
    ]
  )
  .open(),
  TreeNode("docs", id: "docs", icon: .folder, children: []).open(),
  TreeNode("Cargo.toml", id: "Cargo.toml", icon: .file),
]

/// The preview: an open folder with a file and a closed folder, and a file.
private let previewNodes = [
  TreeNode(
    "src", id: "src", icon: .folder,
    children: [
      TreeNode("main.rs", id: "src/main.rs", icon: .fileCode),
      TreeNode(
        "kinds", id: "src/kinds", icon: .folder,
        children: [TreeNode("data.rs", id: "src/kinds/data.rs", icon: .fileCode)]
      )
      .open(false),
    ]
  )
  .open(),
  TreeNode("Cargo.toml", id: "Cargo.toml", icon: .file),
]

/// An application whose root is a tree, and the folds it was told of.
@MainActor
private final class TreeApp: @MainActor Application {
  let nodes: [TreeNode]
  var toggles: [String] = []

  var body: some View {
    Tree(nodes).onToggle { id, collapsed in
      self.toggles.append("\(id) \(collapsed)")
    }
  }

  init(_ nodes: [TreeNode] = defaultNodes) {
    self.nodes = nodes
  }

  func apply(_ event: InputEvent) {}
}

/// The styled grid of a tree drawn at `columns` by `rows`, the tree focused when `focused`.
@MainActor
private func grid(
  _ nodes: [TreeNode], columns: Int, rows: Int, profile: TerminalProfile, focused: Bool
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("tree", viewports: [.desktop]) { TreeApp(nodes) }
  let box = Box()
  try await registry.withHeadlessHost(
    "tree", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
    if focused {
      try await host.send(tab, queued: [])
    }
    box.text = try host.screen.styledGridText()
  }
  return box.text
}

private final class Box {
  var text = ""
}

private let tab = InputEvent.key(Key(code: .tab))

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func click(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

@MainActor
private func makeGraph(for app: TreeApp, columns: Int = 40, rows: Int = 8) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

private func ids(_ rows: [TreeRow]) -> [String] {
  rows.map(\.id)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TreeKindTests {
  @Test
  func `the default state draws as its wireframes at 80 columns`() async throws {
    let text = try await grid(
      defaultNodes, columns: 80, rows: 6, profile: probe, focused: true)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌ ▾   src
        │   ▯ main.rs
        │   ▯ lib.rs
        │ ▸   kinds
            docs
            Cargo.toml
      ── style ──
      ABCBBBDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..E...A.FFFFFFF
      ..E...A.GGGGGG
      ..E.G...FFFFF
      ......FFFF
      ......FFFFFFFFFF
      ── legend ──
      .  default
      A  fg=accent
      B  bg=selection.fill
      C  fg=secondary bg=selection.fill
      D  fg=primary bg=selection.fill
      E  fg=border
      F  fg=primary
      G  fg=secondary

      """
    }
  }

  @Test
  func `the default state draws as its wireframe at 40 columns`() async throws {
    let text = try await grid(
      defaultNodes, columns: 40, rows: 6, profile: probe, focused: true)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌ ▾   src
        │   ▯ main.rs
        │   ▯ lib.rs
        │ ▸   kinds
            docs
            Cargo.toml
      ── style ──
      ABCBBBDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..E...A.FFFFFFF
      ..E...A.GGGGGG
      ..E.G...FFFFF
      ......FFFF
      ......FFFFFFFFFF
      ── legend ──
      .  default
      A  fg=accent
      B  bg=selection.fill
      C  fg=secondary bg=selection.fill
      D  fg=primary bg=selection.fill
      E  fg=border
      F  fg=primary
      G  fg=secondary

      """
    }
  }

  @Test
  func `the default state in ASCII draws four-cell icon slots and plain guides`()
    async throws
  {
    let text = try await grid(
      defaultNodes, columns: 40, rows: 6, profile: ascii, focused: true)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      > - [D] src
        |       main.rs
        |       lib.rs
        | + [D] kinds
          [D] docs
          [F] Cargo.toml
      ── style ──
      ABCBDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..E
      ..E.......EEEEEE
      ..E.E.AAA
      ....AAA
      ....AAA
      ── legend ──
      .  default
      A  bold
      B  reverse
      C  dim reverse
      D  bold reverse
      E  dim

      """
    }
  }

  @Test
  func `the default state without colour fills the cursor row in reverse video`()
    async throws
  {
    let text = try await grid(
      defaultNodes, columns: 40, rows: 6, profile: mono, focused: true)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌ ▾   src
        │   ▯ main.rs
        │   ▯ lib.rs
        │ ▸   kinds
            docs
            Cargo.toml
      ── style ──
      ABCBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..D...A
      ..D...A.DDDDDD
      ..D.D
      ── legend ──
      .  default
      A  bold
      B  reverse
      C  dim reverse
      D  dim

      """
    }
  }

  @Test
  func `the preview draws an unfocused tree at 80 and 40 columns`() async throws {
    let wide = try await grid(
      previewNodes, columns: 80, rows: 4, profile: probe, focused: false)
    let narrow = try await grid(
      previewNodes, columns: 40, rows: 4, profile: probe, focused: false)
    assertInlineSnapshot(of: wide, as: .lines) {
      """
      ── chars ──
      ▌ ▾   src
        │   ▯ main.rs
        │ ▸   kinds
            Cargo.toml
      ── style ──
      ABCBBBDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..E...F.GGGGGGG
      ..E.A...GGGGG
      ......GGGGGGGGGG
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=secondary bg=selection.inactive
      D  fg=primary bg=selection.inactive
      E  fg=border
      F  fg=accent
      G  fg=primary

      """
    }
    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
      ▌ ▾   src
        │   ▯ main.rs
        │ ▸   kinds
            Cargo.toml
      ── style ──
      ABCBBBDDDBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ..E...F.GGGGGGG
      ..E.A...GGGGG
      ......GGGGGGGGGG
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=secondary bg=selection.inactive
      D  fg=primary bg=selection.inactive
      E  fg=border
      F  fg=accent
      G  fg=primary

      """
    }
  }

  @Test
  func `a label wider than the tree ends in the truncation mark`() async throws {
    let nodes = [TreeNode("a-very-long-file-name.rs", id: "long", icon: .fileCode)]
    let text = try await grid(nodes, columns: 20, rows: 1, profile: mono, focused: false)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌   ▯ a-very-long-f…
      ── style ──
      AAAABAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  dim
      B  bold dim

      """
    }
  }

  // MARK: State

  @Test
  func `a closed parent hides its children and a declared open parent shows them`() {
    let state = TreeState().reconciled(with: defaultNodes)

    let rows = TreeRow.visible(of: defaultNodes, open: state.open)

    #expect(
      ids(rows) == [
        "src", "src/main.rs", "src/lib.rs", "src/kinds", "docs", "Cargo.toml",
      ])
    #expect(state.cursor == "src")
  }

  @Test
  func `the cursor moves one row, to the ends, and stops at them without an event`() {
    var state = TreeState()
    func send(_ event: TreeEvent) -> TreeOutcome {
      let outcome = state.applying(event, to: defaultNodes)
      state = outcome.state
      return outcome
    }

    let down = send(.next)
    let end = send(.last)
    let past = send(.next)
    let home = send(.first)
    let above = send(.previous)

    #expect(down.state.cursor == "src/main.rs")
    #expect(end.state.cursor == "Cargo.toml")
    #expect(past.state.cursor == "Cargo.toml")
    #expect(home.state.cursor == "src")
    #expect(above.state.cursor == "src")
    #expect(
      [down, end, past, home, above].allSatisfy { $0.isHandled && $0.toggled == nil })
  }

  @Test
  func `right opens a closed parent, then steps into it, and passes on a leaf`() {
    var state = TreeState()
    func send(_ event: TreeEvent) -> TreeOutcome {
      let outcome = state.applying(event, to: defaultNodes)
      state = outcome.state
      return outcome
    }
    _ = send(.cursor("src/kinds"))

    let open = send(.into)
    let step = send(.into)
    _ = send(.cursor("docs"))
    let leaf = send(.into)

    #expect(open.toggled == TreeToggle(key: "src/kinds", collapsed: false))
    #expect(step.state.cursor == "src/kinds/data.rs")
    #expect(step.toggled == nil)
    #expect(leaf.isHandled == false)
  }

  @Test
  func `left closes an open parent, then steps out to its parent, and passes at the top`()
  {
    var state = TreeState()
    func send(_ event: TreeEvent) -> TreeOutcome {
      let outcome = state.applying(event, to: defaultNodes)
      state = outcome.state
      return outcome
    }
    _ = send(.cursor("src/lib.rs"))

    let out = send(.out)
    let close = send(.out)
    let top = send(.out)

    #expect(out.state.cursor == "src")
    #expect(out.toggled == nil)
    #expect(close.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(top.isHandled == false)
  }

  @Test
  func `the cursor moves to the parent that folds over it`() {
    var state = TreeState()
    state = state.applying(.cursor("src/lib.rs"), to: defaultNodes).state

    let folded = state.applying(.fold("src", collapsed: true), to: defaultNodes)

    #expect(folded.state.cursor == "src")
    #expect(folded.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(
      ids(TreeRow.visible(of: defaultNodes, open: folded.state.open)) == [
        "src", "docs", "Cargo.toml",
      ])
  }

  @Test
  func `enter and space toggle a parent and pass on a leaf`() {
    let state = TreeState()
    let toggled = state.applying(.toggle, to: defaultNodes)
    let leaf = state.applying(.cursor("Cargo.toml"), to: defaultNodes).state
      .applying(.toggle, to: defaultNodes)

    #expect(toggled.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(leaf.isHandled == false)
  }

  @Test
  func `a reader's toggle holds until the declared open changes`() {
    var state = TreeState().reconciled(with: previewNodes)
    state = state.applying(.fold("src", collapsed: true), to: previewNodes).state
    let same = state.reconciled(with: previewNodes)
    var changed = previewNodes
    changed[0] = changed[0].open(false)
    let reopened = same.reconciled(with: changed)
    changed[0] = changed[0].open(true)
    let again = reopened.reconciled(with: changed)

    #expect(same.open["src"] == false)
    #expect(reopened.open["src"] == false)
    #expect(again.open["src"] == true)
  }

  @Test
  func `an item that left the tree takes its fold and its cursor with it`() {
    var state = TreeState()
    state = state.applying(.cursor("src/main.rs"), to: defaultNodes).state

    let after = state.reconciled(with: [TreeNode("other", id: "other")])

    #expect(after.cursor == "other")
    #expect(after.open.isEmpty)
  }

  // MARK: Graph

  @Test
  func `a key and the described event it declares report the same fold`() throws {
    let byKey = TreeApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = TreeApp()
    let eventGraph = makeGraph(for: byEvent)

    let keyed = [tab, key(.enter)].map {
      Step.run(byKey, graph: keyGraph, event: $0, isolation: MainActor.shared)
    }
    let node = try #require(
      eventGraph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" })
    try Step.deliver(
      TreeEvent.fold("src", collapsed: true).described, to: node.identity,
      graph: eventGraph,
      isolation: MainActor.shared)

    #expect(keyed == [.handled, .handled])
    #expect(byKey.toggles == ["src true"])
    #expect(byEvent.toggles == byKey.toggles)
  }

  @Test
  func `a tree measured with no width is as wide as its widest row`() {
    let drawing = TreeDrawing(
      nodes: defaultNodes, state: TreeState(), isFocused: true)

    // The gutter, the chevron and the icon slot before `Cargo.toml`.
    #expect(drawing.naturalWidth(in: EnvironmentValues()) == 2 + 2 + 2 + 10)
  }

  @Test
  func `a tree in a row takes the width of its widest row and leaves the rest`() throws {
    let graph = ViewGraph(
      root: {
        Row {
          Tree(defaultNodes)
          Text("beside")
        }
      },
      size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    let tree = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" })
    #expect(tree.frame.size == TerminalSize(columns: 16, rows: 6))
  }

  @Test
  func `a click on a chevron folds and a click on a label only moves the cursor`() {
    let app = TreeApp()
    let graph = makeGraph(for: app)

    let label = Step.run(
      app, graph: graph, event: click(column: 8, row: 1), isolation: MainActor.shared)
    let chevron = Step.run(
      app, graph: graph, event: click(column: 4, row: 3), isolation: MainActor.shared)
    let blank = Step.run(
      app, graph: graph, event: click(column: 4, row: 1), isolation: MainActor.shared)

    #expect(label == .handled)
    #expect(chevron == .handled)
    #expect(blank == .handled)
    #expect(app.toggles == ["src/kinds false"])
    #expect(graph.focusedIdentity != nil)
  }

  @Test
  func `the pointer and the keys describe the same events`() {
    var tree = Tree(defaultNodes)
    tree.viewState = tree.viewState.reconciled(with: defaultNodes)
    let press = { (column: Int, row: Int) in
      PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column, row: row),
        size: TerminalSize(columns: 40, rows: 6), charset: .unicode)
    }

    #expect(
      tree.describedEvent(for: press(2, 0))
        == TreeEvent.fold("src", collapsed: true).described)
    #expect(
      tree.describedEvent(for: press(9, 2)) == TreeEvent.cursor("src/lib.rs").described)
    #expect(tree.describedEvent(for: press(2, 9)) == nil)
    #expect(tree.keys.map(\.event.name) == Array(repeating: "move", count: 8))
  }
}
