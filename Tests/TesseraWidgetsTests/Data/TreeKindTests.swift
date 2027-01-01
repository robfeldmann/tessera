import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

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
        "pages", id: "src/pages", icon: .folder,
        children: [TreeNode("menu.rs", id: "src/pages/menu.rs", icon: .fileCode)]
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
        "pages", id: "src/pages", icon: .folder,
        children: [TreeNode("menu.rs", id: "src/pages/menu.rs", icon: .fileCode)]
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
  let looks: KindLooks
  let owned: String?
  let isInert: Bool
  var toggles: [String] = []

  var body: some View {
    let tree = owned.map { TreeControl(nodes).cursor($0) } ?? TreeControl(nodes)
    tree.onToggle { id, collapsed in
      self.toggles.append("\(id) \(collapsed)")
    }
    .environment(\.kindLooks, looks)
    .inert(isInert)
  }

  /// The program, with the tree inert when `isInert` so that it never has focus.
  init(
    _ nodes: [TreeNode] = defaultNodes, looks: KindLooks = KindLooks(),
    cursor: String? = nil, isInert: Bool = false
  ) {
    self.nodes = nodes
    self.looks = looks
    self.owned = cursor
    self.isInert = isInert
  }

  func apply(_ event: InputEvent) {}
}

/// An application whose root is a tree of nodes it can replace, whose cursor it owns, and
/// everything the tree told it, in order.
///
/// It follows every cursor it hears of unless `follows` is false, and a `x` that no
/// handler took removes the cursor's row and states the one after it, as a program that
/// deletes the row it is on does. Without `reports` the tree has no cursor handler; with
/// `owns` false the program does not state the cursor at all.
@MainActor
private final class CursorApp: @MainActor Application {
  var nodes: [TreeNode]
  var cursor: String?
  var log: [String] = []
  var isShown = true
  var follows = true
  /// Which press on a row activates it.
  var activation = RowActivation.secondPress
  /// Whether the tree has an activation handler.
  var activates = false
  /// Whether the next cursor the tree reports puts a new row at the top.
  var insertsOnCursor = false
  let reports: Bool
  let owns: Bool

  var body: some View {
    if isShown {
      tree.rowActivates(on: activation)
    }
  }

  private var tree: TreeControl {
    var tree = TreeControl(nodes).onToggle { id, collapsed in
      self.log.append("toggle \(id) \(collapsed)")
    }
    if owns {
      tree = tree.cursor(cursor)
    }
    if activates {
      tree = tree.onActivate { id in self.log.append("activate \(id)") }
    }
    if reports {
      tree = tree.onCursor { id in
        self.log.append("cursor \(id)")
        if self.insertsOnCursor {
          self.insertsOnCursor = false
          self.nodes.insert(TreeNode("new", id: "new"), at: 0)
        }
        if self.follows {
          self.cursor = id
        }
      }
    }
    return tree
  }

  /// The folds the tree holds, as the nodes declare them.
  private var openFolds: [ValueKey: Bool] {
    TreeState().reconciled(with: nodes).open
  }

  init(
    _ nodes: [TreeNode] = defaultNodes, cursor: String? = "src", reports: Bool = true,
    owns: Bool = true
  ) {
    self.nodes = nodes
    self.cursor = cursor
    self.reports = reports
    self.owns = owns
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event, key.code == .character("x"), let cursor else {
      return
    }
    let rows = TreeRow.visible(of: nodes, open: openFolds)
    guard let index = rows.firstIndex(where: { $0.id == cursor }) else {
      return
    }
    nodes = removing(cursor, from: nodes)
    let rest = rows.filter { $0.id != cursor && !$0.id.hasPrefix(cursor + "/") }
    let after = rows[(index + 1)...].first { row in rest.contains { $0.id == row.id } }
    self.cursor = (after ?? rest.last)?.id
  }

  private func removing(_ id: String, from nodes: [TreeNode]) -> [TreeNode] {
    nodes.filter { $0.id != id }.map { node in
      node.children.isEmpty
        ? node
        : TreeNode(
          node.label, id: node.id, icon: node.icon,
          children: removing(id, from: node.children)
        ).open(node.isOpen ?? false)
    }
  }
}

/// What the app was told by `event`, run as a step of `graph`.
@MainActor
private func told(
  _ app: CursorApp, _ graph: ViewGraph, by event: InputEvent
) -> [String] {
  let count = app.log.count
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  return Array(app.log[count...])
}

/// A mouse event of `kind` at a cell.
private func pointerInput(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent
{
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// What the app was told by `times` presses at a cell, each with its release, run as steps
/// of `graph`: one click when `times` is more than one, apart from any earlier press.
@MainActor
private func told(
  _ app: CursorApp, _ graph: ViewGraph, tapping column: Int, _ row: Int, times: Int = 1
) -> [String] {
  let count = app.log.count
  let position = TerminalPosition(column: column, row: row)
  for _ in 0..<times {
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      Step.run(
        app, graph: graph, event: .mouse(MouseEvent(kind: kind, position: position)),
        time: times > 1 ? .zero : nil, isolation: MainActor.shared)
    }
  }
  return Array(app.log[count...])
}

/// What the app was told by the described `event`, delivered to the tree's node.
@MainActor
private func told(
  _ app: CursorApp, _ graph: ViewGraph, byDescribed event: TreeEvent
) throws -> [String] {
  let count = app.log.count
  let node = try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" })
  try Step.deliver(
    event.described, to: node.identity, graph: graph, isolation: MainActor.shared)
  return Array(app.log[count...])
}

/// What the app was told by the nodes it replaced with `nodes`, in the update that follows.
@MainActor
private func told(
  _ app: CursorApp, _ graph: ViewGraph, byReplacing nodes: [TreeNode]
) -> [String] {
  let count = app.log.count
  app.nodes = nodes
  graph.update()
  return Array(app.log[count...])
}

/// A focused tree of `nodes` with its cursor moved to `id`, and the app that holds it.
@MainActor
private func focusedGraph(
  _ app: CursorApp, cursor id: String? = nil
) throws -> ViewGraph {
  let graph = makeGraph(for: app)
  Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
  if let id {
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" })
    try Step.deliver(
      TreeEvent.cursor(TreeName(id)).described, to: node.identity, graph: graph,
      isolation: MainActor.shared)
    app.log.removeAll()
  }
  return graph
}

/// A tree with folds above a flat one, and the folds each was told of.
@MainActor
private final class TwoTreesApp: @MainActor Application {
  var toggles: [String] = []

  var body: some View {
    VStack {
      tree(named: "upper")
      tree(named: "lower")
    }
  }

  func apply(_ event: InputEvent) {}

  private func tree(named name: String) -> TreeControl {
    TreeControl(
      name == "lower" ? [TreeNode("a", id: "a"), TreeNode("b", id: "b")] : defaultNodes
    )
    .onToggle { id, collapsed in
      self.toggles.append("\(name) \(id) \(collapsed)")
    }
  }
}

/// The styled grid of a tree drawn at `columns` by `rows`, the tree focused when `focused`.
@MainActor
private func grid(
  _ nodes: [TreeNode], columns: Int, rows: Int, profile: TerminalProfile, focused: Bool,
  looks: KindLooks = KindLooks(), cursor: String? = nil
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("tree", viewports: [.desktop]) {
    TreeApp(nodes, looks: looks, cursor: cursor, isInert: !focused)
  }
  let box = Box()
  try await registry.withHeadlessHost(
    "tree", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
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
private func makeGraph(for app: some Application, columns: Int = 40, rows: Int = 8)
  -> ViewGraph
{
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// The outcome of the key `code` on a focused tree of `nodes` whose state is `state`, and
/// the state it leaves; none when the tree declares no such key.
@MainActor
private func press(
  _ code: KeyCode, in state: inout TreeState, nodes: [TreeNode] = defaultNodes
) -> TreeOutcome? {
  var tree = TreeControl(nodes)
  tree.viewState = state
  guard let declared = tree.keyBindings.first(where: { $0.key == KeyPattern(code) }),
    let event = TreeEvent(declared.event)
  else {
    return nil
  }
  let outcome = state.applying(event, to: nodes)
  state = outcome.state
  return outcome
}

/// The codes of the keys a tree declares with its cursor on the row `event`
/// moves it to.
@MainActor
private func declaredKeys(for event: TreeEvent) -> [KeyCode] {
  var tree = TreeControl(defaultNodes)
  tree.viewState = TreeState().applying(event, to: defaultNodes).state
  return tree.keyBindings.map(\.key.code)
}

/// The row the tree's node last drew its bar on, none when it drew none.
@MainActor
private func drawnCursor(_ graph: ViewGraph) -> String? {
  let tree = graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" }
  guard case .string(let id)? = tree?.viewState["cursor"] else {
    return nil
  }
  return id
}

/// The codes of the keys the focused tree declares, in order.
@MainActor
private func declaredCodes(_ graph: ViewGraph) -> [KeyCode] {
  graph.keyDeclarations().map(\.declaration.key.code)
}

private func ids(_ rows: [TreeRow]) -> [String] {
  rows.map(\.id)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TreeKindTests {
  @Test
  func
    `the trailing-slash look ends every folder's label with a slash, an empty one too`()
    async throws
  {
    var looks = KindLooks()
    looks.treeFolders = .trailingSlash
    let text = try await grid(
      defaultNodes, columns: 40, rows: 6, profile: probe, focused: true, looks: looks)
    let rows = text.split(separator: "\n").dropFirst().prefix(6).map(String.init)
    #expect(rows[0].hasSuffix("src/"))
    #expect(rows[1].hasSuffix("main.rs"))
    #expect(rows[3].hasSuffix("pages/"))
    #expect(rows[4].hasSuffix("docs/"))
    #expect(rows[5].hasSuffix("Cargo.toml"))
  }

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
        │ ▸   pages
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
        │ ▸   pages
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
        | + [D] pages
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
        │ ▸   pages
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
        │ ▸   pages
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
        │ ▸   pages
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
        "src", "src/main.rs", "src/lib.rs", "src/pages", "docs", "Cargo.toml",
      ])
    #expect(state.cursor == "src")
  }

  @Test
  func `the cursor moves one row, to the ends, and leaves a move past them untaken`() {
    var state = TreeState()

    let down = press(.down, in: &state)
    let end = press(.end, in: &state)
    let past = press(.down, in: &state)
    let home = press(.home, in: &state)
    let above = press(.up, in: &state)

    #expect(down?.state.cursor == "src/main.rs")
    #expect(end?.state.cursor == "Cargo.toml")
    #expect(past?.state.cursor == "Cargo.toml")
    #expect(home?.state.cursor == "src")
    #expect(above?.state.cursor == "src")
    #expect(
      [down, end, home].allSatisfy {
        $0?.isHandled == true && $0?.toggled == nil
      }
    )
    #expect(past?.isHandled == false)
    #expect(above?.isHandled == false)
  }

  @Test
  func `right opens a closed parent, then steps into it, and declares nothing on a leaf`()
  {
    var state = TreeState()
    state = state.applying(.cursor("src/pages"), to: defaultNodes).state

    let open = press(.right, in: &state)
    let step = press(.right, in: &state)
    state = state.applying(.cursor("docs"), to: defaultNodes).state

    #expect(open?.toggled == TreeToggle(key: "src/pages", collapsed: false))
    #expect(step?.state.cursor == "src/pages/menu.rs")
    #expect(step?.toggled == nil)
    #expect(declaredKeys(for: .cursor("Cargo.toml")).contains(.right) == false)
    #expect(declaredKeys(for: .cursor("Cargo.toml")).contains(.enter) == false)
    #expect(declaredKeys(for: .cursor("src/pages")).contains(.right) == true)
  }

  @Test
  func
    `left closes an open parent, then steps out to its parent, and is not declared at the top`()
  {
    var state = TreeState()
    state = state.applying(.cursor("src/lib.rs"), to: defaultNodes).state

    let out = press(.left, in: &state)
    let close = press(.left, in: &state)
    let top = press(.left, in: &state)

    #expect(out?.state.cursor == "src")
    #expect(out?.toggled == nil)
    #expect(close?.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(top == nil)
    #expect(declaredKeys(for: .cursor("Cargo.toml")).contains(.left) == false)
  }

  @Test
  func `the arrows read open together on a parent and ← alone reads out`() {
    func arrows(at id: String) -> [String] {
      var tree = TreeControl(defaultNodes)
      tree.viewState = TreeState().applying(.cursor(TreeName(id)), to: defaultNodes).state
      return tree.keyBindings.filter { [.left, .right].contains($0.key.code) }
        .map { "\($0.key.code == .left ? "←" : "→") \($0.label)" }
    }

    #expect(arrows(at: "src") == ["→ open", "← open"])
    #expect(arrows(at: "src/pages") == ["→ open", "← out"])
    #expect(arrows(at: "src/main.rs") == ["← out"])
    #expect(arrows(at: "Cargo.toml").isEmpty)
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
  func
    `a cursor under a parent the program closes moves to that parent, not the first row`()
  {
    func nodes(pagesOpen: Bool) -> [TreeNode] {
      [
        TreeNode(
          "src", id: "src", icon: .folder,
          children: [
            TreeNode(
              "pages", id: "src/pages", icon: .folder,
              children: [TreeNode("menu.rs", id: "src/pages/menu.rs")]
            )
            .open(pagesOpen)
          ]
        )
        .open()
      ]
    }
    var state = TreeState().reconciled(with: nodes(pagesOpen: true))
    state = state.applying(.cursor("src/pages/menu.rs"), to: nodes(pagesOpen: true)).state
    let nodes = nodes(pagesOpen: false)

    let after = state.reconciled(with: nodes)

    #expect(after.cursor == "src/pages")
  }

  @Test
  func `enter and space toggle a parent and are not declared on a leaf`() {
    var state = TreeState()
    let enter = press(.enter, in: &state)
    var again = TreeState()
    let space = press(.character(" "), in: &again)

    #expect(enter?.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(space?.toggled == TreeToggle(key: "src", collapsed: true))
    #expect(declaredKeys(for: .cursor("Cargo.toml")).contains(.character(" ")) == false)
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
  func `an item that left the tree takes its cursor and keeps its fold for its return`() {
    var state = TreeState()
    state = state.applying(.cursor("src/main.rs"), to: defaultNodes).state

    let after = state.reconciled(with: [TreeNode("other", id: "other")])

    #expect(after.cursor == "other")
    #expect(after.reconciled(with: defaultNodes).open["src"] == true)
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
      model: TreeModel(rows: TreeRows(defaultNodes)), state: TreeState(),
      isFocused: true)

    // The gutter, the chevron and the icon slot before `Cargo.toml`.
    #expect(drawing.naturalWidth(in: EnvironmentValues()) == 2 + 2 + 2 + 10)
  }

  @Test
  func `a tree at its own width is as wide as its widest row`() throws {
    let graph = ViewGraph(
      root: {
        HStack {
          TreeControl(defaultNodes).shrink(0)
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
    #expect(app.toggles == ["src/pages false"])
    #expect(graph.focusedIdentity != nil)
  }

  @Test
  func `a key the focused tree passes on does not reach a tree beside it`() {
    let app = TwoTreesApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    let trees = graph.diagnostics.nodes
      .filter { $0.viewDescription?.role == "tree" }
      .sorted { $0.frame.origin.row < $1.frame.origin.row }
    #expect(trees.count == 2)
    #expect(graph.focusedIdentity == trees.last?.identity)

    Step.run(app, graph: graph, event: key(.enter), isolation: MainActor.shared)

    // The lower tree has only leaves and declares no Enter; the upper one is not focused.
    #expect(app.toggles.isEmpty)
  }

  @Test
  func `the pointer and the keys describe the same events`() {
    var tree = TreeControl(defaultNodes)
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

    tree.viewState =
      tree.viewState.applying(.cursor("src/main.rs"), to: defaultNodes).state
    let down = tree.keyBindings.first { $0.key.code == .down }
    #expect(down?.event == tree.describedEvent(for: press(9, 2)))
    #expect(down?.event == TreeEvent.cursor("src/lib.rs").described)
  }

  // MARK: Cursor reports

  @Test
  func `each key that moves the cursor tells the program the row it rests on`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(app.log.isEmpty)
    #expect(told(app, graph, by: key(.down)) == ["cursor src/main.rs"])
    #expect(told(app, graph, by: key(.down)) == ["cursor src/lib.rs"])
    #expect(told(app, graph, by: key(.end)) == ["cursor Cargo.toml"])
    #expect(told(app, graph, by: key(.home)) == ["cursor src"])
    #expect(told(app, graph, by: key(.right)) == ["cursor src/main.rs"])
    #expect(told(app, graph, by: key(.left)) == ["cursor src"])
    #expect(told(app, graph, by: key(.up)).isEmpty == true)
  }

  @Test
  func `k and j move the cursor as the arrows do, and g and G go where Home and End do`()
    throws
  {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.character("j"))) == ["cursor src/main.rs"])
    #expect(told(app, graph, by: key(.character("j"))) == ["cursor src/lib.rs"])
    #expect(told(app, graph, by: key(.character("G"))) == ["cursor Cargo.toml"])
    #expect(told(app, graph, by: key(.character("k"))) == ["cursor docs"])
    #expect(told(app, graph, by: key(.character("g"))) == ["cursor src"])
    #expect(told(app, graph, by: key(.character("k"))).isEmpty)
  }

  @Test
  func `the legend lists the arrows of a tree and not the letters that stand for them`()
    throws
  {
    let graph = try focusedGraph(CursorApp())

    let declared = graph.keyDeclarations().map(\.declaration.key)
    let listed = KeyLegendEntry.entries(from: graph.keyDeclarations()).flatMap(\.keys)

    for letter: Character in ["j", "k", "g", "G"] {
      #expect(declared.contains(KeyPattern(.character(letter))))
      #expect(!listed.contains(KeyPattern(.character(letter))))
    }
    #expect(listed.contains(KeyPattern(.up)))
    #expect(listed.contains(KeyPattern(.down)))
  }

  @Test
  func `a cursor the program owns and does not hear declares no move, letters included`()
  {
    let tree = TreeControl(defaultNodes).cursor("src")
    let codes = tree.keyBindings.map(\.key.code)

    #expect(codes.allSatisfy { ![.up, .down, .home, .end].contains($0) })
    #expect(
      codes.allSatisfy { code in
        ["j", "k", "g", "G"].allSatisfy { code != .character(Character($0)) }
      })
  }

  @Test
  func `a key that leaves the cursor on its row tells the program nothing`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.up)).isEmpty)
    #expect(told(app, graph, by: key(.home)).isEmpty)
    #expect(told(app, graph, by: key(.end)) == ["cursor Cargo.toml"])
    #expect(told(app, graph, by: key(.down)).isEmpty)
    #expect(told(app, graph, by: key(.end)).isEmpty)
    #expect(told(app, graph, by: key(.right)).isEmpty)
    #expect(told(app, graph, by: key(.left)).isEmpty)
  }

  @Test
  func `closing and opening a parent with the cursor on it tell only the fold`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.left)) == ["toggle src true"])
    #expect(told(app, graph, by: key(.right)) == ["toggle src false"])
    #expect(told(app, graph, by: key(.enter)) == ["toggle src true"])
  }

  @Test
  func `a click on a row tells the program its row once, and on that row again, nothing`()
    throws
  {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: click(column: 9, row: 2)) == ["cursor src/lib.rs"])
    #expect(told(app, graph, by: click(column: 9, row: 2)).isEmpty)
    #expect(told(app, graph, by: click(column: 9, row: 5)) == ["cursor Cargo.toml"])
  }

  @Test
  func `a click on a chevron tells the cursor's row before the fold`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(
      told(app, graph, by: click(column: 4, row: 3))
        == ["cursor src/pages", "toggle src/pages false"])
    #expect(told(app, graph, by: click(column: 4, row: 3)) == ["toggle src/pages true"])
  }

  @Test
  func `a fold that hides the cursor's row moves the cursor to the parent and says so`()
    throws
  {
    let app = CursorApp()
    let graph = try focusedGraph(app, cursor: "src/lib.rs")

    #expect(
      told(app, graph, by: click(column: 2, row: 0))
        == ["cursor src", "toggle src true"])

    let byEvent = CursorApp()
    let eventGraph = try focusedGraph(byEvent, cursor: "src/lib.rs")
    let log = try told(byEvent, eventGraph, byDescribed: .fold("src", collapsed: true))

    #expect(log == ["cursor src", "toggle src true"])
  }

  @Test
  func `the keys and the described events tell the program the same`() throws {
    let moves: [(InputEvent, TreeEvent)] = [
      (key(.down), .cursor("src/main.rs")),
      (key(.end), .cursor("Cargo.toml")),
      (key(.up), .cursor("docs")),
      (key(.home), .cursor("src")),
      (key(.left), .fold("src", collapsed: true)),
      (key(.right), .fold("src", collapsed: false)),
      (key(.right), .cursor("src/main.rs")),
      (key(.left), .cursor("src")),
    ]
    let byKeys = CursorApp()
    let keyGraph = try focusedGraph(byKeys)
    let byEvents = CursorApp()
    let eventGraph = try focusedGraph(byEvents)

    for (input, event) in moves {
      let keyed = told(byKeys, keyGraph, by: input)
      let delivered = try told(byEvents, eventGraph, byDescribed: event)
      #expect(keyed == delivered)
    }

    #expect(byKeys.log == byEvents.log)
    #expect(byKeys.log.isEmpty == false)
  }

  @Test
  func `the cursor event a move delivers is the one in the step's dispatch record`()
    throws
  {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    Step.run(app, graph: graph, event: key(.down), isolation: MainActor.shared)

    #expect(
      graph.lastDispatch?.describedEvent == TreeEvent.cursor("src/main.rs").described)
    #expect(graph.lastDispatch?.describedEvent?.name == "cursor")
    #expect(app.log == ["cursor src/main.rs"])
  }

  @Test
  func `a move the program does not follow leaves the bar where it is`() throws {
    let app = CursorApp()
    app.follows = false
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.down)) == ["cursor src/main.rs"])
    #expect(drawnCursor(graph) == "src")
    #expect(told(app, graph, by: key(.down)) == ["cursor src/main.rs"])
    #expect(told(app, graph, by: click(column: 9, row: 2)) == ["cursor src/lib.rs"])
    #expect(drawnCursor(graph) == "src")
    #expect(app.cursor == "src")
  }

  @Test
  func `the bar follows the cursor the program states`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    app.cursor = "docs"
    graph.update()

    #expect(drawnCursor(graph) == "docs")
    #expect(told(app, graph, by: key(.down)) == ["cursor Cargo.toml"])
    #expect(drawnCursor(graph) == "Cargo.toml")
  }

  // MARK: Rows the program takes away

  @Test
  func
    `a program that removes the cursor's row and states the next has it drawn at once`()
    throws
  {
    let app = CursorApp()
    let graph = try focusedGraph(app, cursor: "src/lib.rs")

    Step.run(app, graph: graph, event: key(.character("x")), isolation: MainActor.shared)

    #expect(app.nodes[0].children.map(\.id) == ["src/main.rs", "src/pages"])
    #expect(app.cursor == "src/pages")
    #expect(drawnCursor(graph) == "src/pages")

    Step.run(app, graph: graph, event: key(.character("x")), isolation: MainActor.shared)

    // The second removal takes the row the frame showed, not `src` and what is under it.
    #expect(app.nodes[0].children.map(\.id) == ["src/main.rs"])
    #expect(app.nodes.map(\.id) == ["src", "docs", "Cargo.toml"])
    #expect(app.cursor == "docs")
    #expect(drawnCursor(graph) == "docs")
    #expect(app.log.isEmpty)
  }

  @Test
  func `nodes emptied and filled again leave the program's cursor where it was`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app, cursor: "docs")

    #expect(told(app, graph, byReplacing: []).isEmpty)
    #expect(drawnCursor(graph) == nil)
    #expect(told(app, graph, byReplacing: defaultNodes).isEmpty)

    #expect(drawnCursor(graph) == "docs")
    #expect(app.cursor == "docs")
    #expect(told(app, graph, by: key(.down)) == ["cursor Cargo.toml"])
  }

  @Test
  func `a tree hidden and shown again draws the bar on the program's cursor`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app, cursor: "docs")

    app.isShown = false
    graph.update()
    app.isShown = true
    graph.update()

    #expect(drawnCursor(graph) == "docs")
    #expect(app.cursor == "docs")
    #expect(app.log.isEmpty)
  }

  @Test
  func `nodes that take the cursor's row away draw no bar and tell nothing`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app, cursor: "src/lib.rs")
    let fewer = [defaultNodes[1], defaultNodes[2]]

    #expect(told(app, graph, byReplacing: fewer).isEmpty)
    #expect(drawnCursor(graph) == nil)
    #expect(app.cursor == "src/lib.rs")
    #expect(told(app, graph, by: key(.down)) == ["cursor docs"])
  }

  // MARK: Cursors that are not on a row

  @Test
  func `focus on no cursor or an unknown one brings the cursor to the first row`() throws
  {
    for cursor in [nil, "nowhere"] as [String?] {
      let app = CursorApp(cursor: cursor)
      let graph = try focusedGraph(app)

      #expect(app.log == ["cursor src"])
      #expect(drawnCursor(graph) == "src")
      #expect(told(app, graph, by: key(.down)) == ["cursor src/main.rs"])
    }
  }

  @Test
  func `no cursor the program keeps draws no bar and a move comes to the first row`()
    throws
  {
    for cursor in [nil, "nowhere"] as [String?] {
      let app = CursorApp(cursor: cursor)
      app.follows = false
      let graph = try focusedGraph(app)
      app.log.removeAll()

      #expect(drawnCursor(graph) == nil)
      #expect(
        declaredCodes(graph) == [
          .up, .character("k"), .down, .character("j"), .home, .character("g"), .end,
          .character("G"),
        ])
      #expect(told(app, graph, by: key(.down)) == ["cursor src"])
      #expect(told(app, graph, by: key(.up)) == ["cursor Cargo.toml"])
      #expect(told(app, graph, by: key(.right)).isEmpty)
    }
  }

  @Test
  func `a cursor under a closed parent draws on that parent and nothing is written`()
    throws
  {
    let app = CursorApp(cursor: "src/pages/menu.rs")
    let graph = try focusedGraph(app)

    #expect(drawnCursor(graph) == "src/pages")
    #expect(app.cursor == "src/pages/menu.rs")
    #expect(app.log.isEmpty)
    // A move is from the parent that shows.
    #expect(told(app, graph, by: key(.down)) == ["cursor docs"])
  }

  @Test
  func `opening the parent that shows a hidden cursor brings the bar to its row`() throws
  {
    let app = CursorApp(cursor: "src/pages/menu.rs")
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.right)) == ["toggle src/pages false"])
    #expect(drawnCursor(graph) == "src/pages/menu.rs")
    #expect(app.cursor == "src/pages/menu.rs")
  }

  @Test
  func `the row that stands in for a hidden cursor can be asked for`() throws {
    let app = CursorApp(cursor: "src/pages/menu.rs")
    let graph = try focusedGraph(app)

    #expect(drawnCursor(graph) == "src/pages")
    #expect(told(app, graph, by: click(column: 9, row: 3)) == ["cursor src/pages"])
    #expect(app.cursor == "src/pages")
    // The row the program states is not asked for again.
    #expect(told(app, graph, by: click(column: 9, row: 3)).isEmpty)
  }

  @Test
  func `a cursor the program does not own is not heard and the tree keeps its own`()
    throws
  {
    let app = CursorApp(owns: false)
    let graph = try focusedGraph(app)

    #expect(declaredCodes(graph).contains(.down))
    #expect(told(app, graph, by: key(.down)).isEmpty)
    #expect(drawnCursor(graph) == "src/main.rs")
    #expect(told(app, graph, by: click(column: 9, row: 2)).isEmpty)
    #expect(drawnCursor(graph) == "src/lib.rs")
    #expect(told(app, graph, by: key(.left)).isEmpty)
    #expect(drawnCursor(graph) == "src")
    #expect(told(app, graph, by: key(.left)) == ["toggle src true"])
  }

  @Test
  func `an owned cursor with no handler moves nothing and still folds`() throws {
    let app = CursorApp(reports: false)
    let graph = try focusedGraph(app)

    #expect(
      declaredCodes(graph) == [.left, .character("h"), .enter, .character(" ")])
    #expect(told(app, graph, by: key(.left)) == ["toggle src true"])
    #expect(told(app, graph, by: key(.down)).isEmpty)
    #expect(drawnCursor(graph) == "src")
  }

  @Test
  func `a described cursor event for a row that is not shown is not taken`() throws {
    let app = CursorApp()
    let graph = try focusedGraph(app)

    #expect(try told(app, graph, byDescribed: .cursor("src/pages/menu.rs")).isEmpty)
    #expect(try told(app, graph, byDescribed: .cursor("nowhere")).isEmpty)
    #expect(try told(app, graph, byDescribed: .cursor("docs")) == ["cursor docs"])
  }

  // MARK: The tree's own cursor

  @Test
  func `a kept cursor goes to the nearest open parent when its row folds away`() {
    let nodes = [
      TreeNode("a", id: "a"),
      TreeNode(
        "p", id: "p", children: [TreeNode("c1", id: "p/c1"), TreeNode("c2", id: "p/c2")]
      )
      .open(true),
    ]
    var closed = nodes
    closed[1] = closed[1].open(false)
    let state = TreeState().applying(.cursor("p/c2"), to: nodes).state

    #expect(state.reconciled(with: closed).cursor == "p")
  }

  @Test
  func `a kept cursor starts on the first row again when the tree is emptied and filled`()
  {
    let state = TreeState().applying(.cursor("docs"), to: defaultNodes).state

    let emptied = state.reconciled(with: [])
    let filled = emptied.reconciled(with: defaultNodes)

    #expect(emptied.cursor == nil)
    #expect(filled.cursor == "src")
  }

  @Test
  func `a kept cursor goes to the first row when its row is gone`() {
    let nodes = [
      TreeNode("a", id: "a"),
      TreeNode(
        "p", id: "p", children: [TreeNode("c1", id: "p/c1"), TreeNode("c2", id: "p/c2")]
      )
      .open(true),
    ]
    let fewer = [
      nodes[0], TreeNode("p", id: "p", children: [nodes[1].children[0]]).open(),
    ]
    let state = TreeState().applying(.cursor("p/c2"), to: nodes).state

    #expect(state.reconciled(with: fewer).cursor == "a")
  }
}

/// The nodes of a tree whose rows after the first each carry one tone on a file icon.
private let tonedNodes = [
  TreeNode("plain", id: "plain", icon: .fileCode),
  TreeNode("success", id: "success", icon: .fileCode, tone: .success),
  TreeNode("warning", id: "warning", icon: .fileCode, tone: .warning),
  TreeNode("error", id: "error", icon: .fileCode, tone: .error),
  TreeNode("info", id: "info", icon: .fileCode, tone: .info),
  TreeNode("pending", id: "pending", icon: .fileCode, tone: .pending),
  TreeNode("muted", id: "muted", icon: .fileCode, tone: .muted),
  TreeNode("neutral", id: "neutral", icon: .fileCode, tone: .neutral),
  TreeNode("accent", id: "accent", icon: .fileCode, tone: .accent),
  TreeNode("user", id: "user", icon: .fileCode, tone: .user),
]

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TreeToneTests {
  @Test
  func `a tone colours the icon in the tone's role and leaves the label in primary`()
    async throws
  {
    let text = try await grid(
      tonedNodes, columns: 20, rows: 10, profile: probe, focused: false)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌   ▯ plain
          ▯ success
          ▯ warning
          ▯ error
          ▯ info
          ▯ pending
          ▯ muted
          ▯ neutral
          ▯ accent
          ▯ user
      ── style ──
      ABBBCBDDDDDBBBBBBBBB
      ....E.FFFFFFF
      ....G.FFFFFFF
      ....H.FFFFF
      ....I.FFFF
      ....J.FFFFFFF
      ....A.FFFFF
      ....F.FFFFFFF
      ....K.FFFFFF
      ....L.FFFF
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=accent bg=selection.inactive
      D  fg=primary bg=selection.inactive
      E  fg=success
      F  fg=primary
      G  fg=warning
      H  fg=error
      I  fg=info
      J  fg=pending
      K  fg=accent
      L  fg=user

      """
    }
  }

  @Test
  func `a tone with no icon colours the label, and a span that names a colour keeps it`()
    async throws
  {
    let nodes = [
      TreeNode("plain", id: "plain"),
      TreeNode("success", id: "success", tone: .success),
      TreeNode("error", id: "error", tone: .error),
      TreeNode([muted("muted span")], id: "span", tone: .warning),
      TreeNode(
        [TextSpan("bold", tokens: [.strong]), TextSpan(" part")], id: "bold", tone: .info),
    ]
    let text = try await grid(nodes, columns: 20, rows: 5, profile: probe, focused: false)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌     plain
            success
            error
            muted span
            bold part
      ── style ──
      ABBBBBCCCCCBBBBBBBBB
      ......DDDDDDD
      ......EEEEE
      ......AAAAAAAAAA
      ......FFFFGGGGG
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=primary bg=selection.inactive
      D  fg=success
      E  fg=error
      F  fg=primary bold
      G  fg=info

      """
    }
  }

  @Test
  func `an icon with no glyph in the charset colours the label, as no icon does`()
    async throws
  {
    // `rocket` has an ASCII form; `fileCode` has none.
    let nodes = [
      TreeNode("plain", id: "plain"),
      TreeNode("rocket", id: "rocket", icon: .rocket, tone: .success),
      TreeNode("file", id: "file", icon: .fileCode, tone: .success),
    ]
    let text = try await grid(
      nodes, columns: 20, rows: 3, profile: asciiColour, focused: false)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      >       plain
          ^   rocket
              file
      ── style ──
      ABBBBBBBCCCCCBBBBBBB
      ....D...EEEEEE
      ........DDDD
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=primary bg=selection.inactive
      D  fg=success
      E  fg=primary

      """
    }
  }

  @Test
  func `a toned icon draws in the Nerd Font charset`() async throws {
    let nodes = [
      TreeNode("plain", id: "plain", icon: .fileCode),
      TreeNode("success", id: "success", icon: .fileCode, tone: .success),
      TreeNode("enabled", id: "enabled", icon: .enabled, tone: .error),
      TreeNode("bare", id: "bare", tone: .warning),
    ]
    let text = try await grid(
      nodes, columns: 20, rows: 4, profile: nerdColour, focused: false)
    assertInlineSnapshot(of: text, as: .lines) {
      """
      ── chars ──
      ▌   ▯ plain
          ▯ success
           enabled
            bare
      ── style ──
      ABBBCBDDDDDBBBBBBBBB
      ....E.FFFFFFF
      ....GGFFFFFFF
      ......HHHH
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=accent bg=selection.inactive
      D  fg=primary bg=selection.inactive
      E  fg=success
      F  fg=primary
      G  fg=error
      H  fg=warning

      """
    }
  }

  @Test
  func `the cursor row keeps its tone over the selection fill`() async throws {
    let nodes = [
      TreeNode("success", id: "success", icon: .fileCode, tone: .success),
      TreeNode("error", id: "error", tone: .error),
    ]
    let focused = try await grid(
      nodes, columns: 20, rows: 2, profile: probe, focused: true)
    assertInlineSnapshot(of: focused, as: .lines) {
      """
      ── chars ──
      ▌   ▯ success
            error
      ── style ──
      ABBBCBDDDDDDDBBBBBBB
      ......EEEEE
      ── legend ──
      .  default
      A  fg=accent
      B  bg=selection.fill
      C  fg=success bg=selection.fill
      D  fg=primary bg=selection.fill
      E  fg=error

      """
    }
    let unfocused = try await grid(
      nodes.reversed(), columns: 20, rows: 2, profile: probe, focused: false)
    assertInlineSnapshot(of: unfocused, as: .lines) {
      """
      ── chars ──
      ▌     error
          ▯ success
      ── style ──
      ABBBBBCCCCCBBBBBBBBB
      ....D.EEEEEEE
      ── legend ──
      .  default
      A  fg=secondary
      B  bg=selection.inactive
      C  fg=error bg=selection.inactive
      D  fg=success
      E  fg=primary

      """
    }
  }

  @Test
  func `a toned row keeps its tone under a cursor the program owns and on its stand-in`()
    async throws
  {
    let nodes = [
      TreeNode("ok", id: "ok", icon: .rocket, tone: .success),
      TreeNode(
        "pkg", id: "pkg", icon: .warning, tone: .warning,
        children: [TreeNode("inner", id: "inner", icon: .xmarkCircle, tone: .error)]
      )
      .open(false),
    ]
    let owned = try await grid(
      nodes, columns: 20, rows: 2, profile: probe, focused: true, cursor: "ok")
    let standIn = try await grid(
      nodes, columns: 20, rows: 2, profile: probe, focused: true, cursor: "inner")
    // The bar is on the toned parent for a cursor its closed fold hides, as on a row
    // the program names: the icon keeps the tone's role over the selection fill.
    #expect(owned.contains("fg=success bg=selection.fill"))
    #expect(!owned.contains("fg=warning bg=selection.fill"))
    #expect(standIn.contains("fg=warning bg=selection.fill"))
    #expect(!standIn.contains("fg=success bg=selection.fill"))
    #expect(!standIn.contains("fg=error"))
  }

  @Test
  func `a tone is part of the node's description and no tone is not`() {
    let toned = TreeNode("a", id: "a", icon: .file, tone: .warning)
    let plain = TreeNode("a", id: "a", icon: .file)

    #expect(
      toned.descriptionValue
        == .record([
          "id": .string("a"), "label": .spans(["a"]),
          "icon": IconName.file.descriptionValue, "tone": Tone.warning.descriptionValue,
        ]))
    #expect(plain.descriptionValue != toned.descriptionValue)
    #expect(TreeNode.fields.contains("tone"))
    #expect(
      TreeNode("p", id: "p", tone: .error, children: [toned]).descriptionValue
        != TreeNode("p", id: "p", children: [toned]).descriptionValue)
  }
}

/// A terminal with ASCII glyphs and every role told apart.
private let asciiColour = TerminalProfile(
  colors: .truecolor, glyphs: .ascii, theme: .probe)

/// A terminal with Nerd Font glyphs and every role told apart.
private let nerdColour = TerminalProfile(
  colors: .truecolor, glyphs: .nerdFont, theme: .probe)

// MARK: - Scrolling

/// A flat tree of `count` rows named `n01`, `n02` and on.
private func flatNodes(_ count: Int = 30) -> [TreeNode] {
  (1...count).map { index in
    let id = "n" + String(repeating: "0", count: index < 10 ? 1 : 0) + String(index)
    return TreeNode(id, id: id)
  }
}

/// An open folder `dir` of twelve files above the flat rows `n01` to `n19`.
private func foldedNodes() -> [TreeNode] {
  [
    TreeNode(
      "dir", id: "dir",
      children: (1...12).map { TreeNode("f\($0)", id: "f\($0)") }
    ).open()
  ] + flatNodes(19)
}

/// A tree of six rows three lines high above two rows of text, in a scroll view with no
/// binding four lines high.
@MainActor
private final class ScrolledTreeApp: @MainActor Application {
  var body: some View {
    ScrollView {
      VStack(spacing: .none) {
        TreeControl(flatNodes(6)).frame(height: 3)
        Text("end\nend")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// How far the scroll view of `graph` is scrolled.
@MainActor
private func outerScroll(_ graph: ViewGraph) -> DescriptionValue? {
  graph.diagnostics.nodes
    .first { $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<") }?
    .viewState["scroll"]
}

/// A turn of the wheel over the tree's rows.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 3, row: 2)))
}

/// The tree's node of `graph`.
@MainActor
private func treeNode(_ graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "tree" })
}

/// The state the tree of `graph` reports for `key`.
@MainActor
private func reported(_ key: String, _ graph: ViewGraph) throws -> DescriptionValue? {
  try treeNode(graph).viewState[key]
}

/// The characters of a styled grid, without its styles.
private func treeChars(_ grid: String) -> String {
  grid.components(separatedBy: "── style ──")[0]
    .replacingOccurrences(of: "── chars ──\n", with: "")
}

/// The styled grid of a focused tree of `nodes` after `keys`, drawn at `columns` by `rows`.
@MainActor
private func scrolledGrid(
  _ nodes: [TreeNode], keys: [InputEvent] = [], columns: Int, rows: Int
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("tree", viewports: [.desktop]) {
    CursorApp(nodes, cursor: nil, reports: false, owns: false)
  }
  let box = Box()
  try await registry.withHeadlessHost(
    "tree", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: probe
  ) { host in
    try await host.send(tab, queued: [])
    for event in keys {
      try await host.send(event, queued: [])
    }
    box.text = try host.screen.styledGridText()
  }
  return box.text
}

/// A focused tree of `nodes` laid out at 40 columns by `rows`, with its app.
@MainActor
private func scrollingGraph(
  _ nodes: [TreeNode] = flatNodes(), rows: Int = 6, cursor: String? = "n01"
) -> (CursorApp, ViewGraph) {
  let app = CursorApp(nodes, cursor: cursor)
  let graph = makeGraph(for: app, columns: 40, rows: rows)
  Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
  return (app, graph)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TreeScrollTests {
  @Test
  func `rows that overflow the height scroll beside a scroll mark`() async throws {
    let top = try await scrolledGrid(flatNodes(), columns: 40, rows: 6)
    let wheeled = try await scrolledGrid(
      flatNodes(), keys: [wheel(.down)], columns: 40, rows: 6)
    let end = try await scrolledGrid(
      flatNodes(), keys: [key(.end)], columns: 40, rows: 6)

    assertInlineSnapshot(
      of: treeChars(top) + treeChars(wheeled) + treeChars(end), as: .lines
    ) {
      """
      ▌     n01                              █
            n02                              │
            n03                              │
            n04                              │
            n05                              │
            n06                              │
            n04                              █
            n05                              │
            n06                              │
            n07                              │
            n08                              │
            n09                              │
            n25                              │
            n26                              │
            n27                              │
            n28                              │
            n29                              │
      ▌     n30                              █

      """
    }
  }

  @Test
  func `the wheel scrolls the rows three at a notch and leaves the cursor where it is`()
    throws
  {
    let (app, graph) = scrollingGraph()

    #expect(
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
        == .handled)
    #expect(try reported("scroll", graph) == .integer(3))
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(try reported("scroll", graph) == .integer(6))
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)

    #expect(try reported("scroll", graph) == .integer(3))
    #expect(try reported("cursor", graph) == .string("n01"))
    #expect(try reported("selectedRow", graph) == .integer(0))
    #expect(try reported("content", graph) == .integer(30))
    #expect(try reported("viewport", graph) == .integer(6))
    #expect(try reported("wheeled", graph) == .bool(true))
    #expect(app.log.isEmpty)
  }

  @Test
  func `the wheel at either end is left to what is behind the tree`() throws {
    let (app, graph) = scrollingGraph()

    #expect(
      Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
        == .ignored)
    for _ in 0..<8 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(try reported("scroll", graph) == .integer(24))
    #expect(
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
        == .ignored)
  }

  @Test
  func `a tree that can still scroll takes a turn from the scroll view that holds it`()
    throws
  {
    let app = ScrolledTreeApp()
    let graph = makeGraph(for: app, rows: 4)

    let disposition = Step.run(
      app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(disposition == .handled)
    #expect(try reported("scroll", graph) == .integer(3))
    #expect(outerScroll(graph) == .integer(0))
  }

  @Test
  func `a tree at its last row passes a turn to the scroll view that holds it`() throws {
    let app = ScrolledTreeApp()
    let graph = makeGraph(for: app, rows: 4)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    let disposition = Step.run(
      app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(disposition == .handled)
    #expect(try reported("scroll", graph) == .integer(3))
    #expect(outerScroll(graph) == .integer(1))
  }

  @Test
  func `a tree's arrows move its cursor inside a scroll view and pass on at its ends`()
    throws
  {
    let app = ScrolledTreeApp()
    let graph = makeGraph(for: app, rows: 4)
    func press(_ code: KeyCode) throws -> (
      cursor: DescriptionValue?, outer: DescriptionValue?
    ) {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return (try reported("cursor", graph), outerScroll(graph))
    }
    _ = try press(.tab)

    let atLastRow = try press(.end)
    let pastLastRow = try press(.down)
    let legendAtEnd = KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
    let backUp = try press(.up)
    _ = try press(.home)
    let atFirstRow = try press(.down)
    _ = try press(.up)
    let pastFirstRow = try press(.up)

    #expect(atLastRow.cursor == .string("n06") && atLastRow.outer == .integer(0))
    #expect(pastLastRow.cursor == .string("n06") && pastLastRow.outer == .integer(1))
    #expect(legendAtEnd.contains("move"))
    #expect(backUp.cursor == .string("n05") && backUp.outer == .integer(1))
    // Home puts the cursor on the tree's top line, under the page's first row, which
    // brings it back.
    #expect(atFirstRow.cursor == .string("n02") && atFirstRow.outer == .integer(0))
    #expect(pastFirstRow.cursor == .string("n01") && pastFirstRow.outer == .integer(0))
  }

  @Test
  func `a key at the last row brings back a cursor the wheel scrolled away`() throws {
    let app = ScrolledTreeApp()
    let graph = makeGraph(for: app, rows: 4)
    func step(_ event: InputEvent) -> EventDisposition {
      let disposition = Step.run(
        app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }
    _ = step(.key(Key(code: .tab)))
    _ = step(.key(Key(code: .end)))
    _ = step(wheel(.up))
    let hidden = try reported("scroll", graph)

    let disposition = step(.key(Key(code: .down)))

    #expect(hidden == .integer(0))
    #expect(disposition == .handled)
    #expect(try reported("scroll", graph) == .integer(3))
    #expect(try reported("cursor", graph) == .string("n06"))
    #expect(outerScroll(graph) == .integer(0))
  }

  @Test
  func `a tree whose rows fit leaves the wheel to what is behind it`() {
    func turn(rows: Int) -> PointerEvent {
      PointerEvent(
        kind: .scroll(.down), position: TerminalPosition(column: 3, row: 1),
        size: TerminalSize(columns: 40, rows: rows), charset: .unicode)
    }

    #expect(TreeControl(flatNodes(6)).describedEvent(for: turn(rows: 6)) == nil)
    #expect(TreeControl(flatNodes(7)).describedEvent(for: turn(rows: 6)) != nil)
  }

  @Test
  func `the cursor at each end shows its row and the rows scroll to the end`() throws {
    let (app, graph) = scrollingGraph()

    Step.run(app, graph: graph, event: key(.end), isolation: MainActor.shared)
    #expect(try reported("cursor", graph) == .string("n30"))
    #expect(try reported("selectedRow", graph) == .integer(29))
    #expect(try reported("scroll", graph) == .integer(24))
    #expect(try reported("wheeled", graph) == .bool(false))

    Step.run(app, graph: graph, event: key(.home), isolation: MainActor.shared)
    #expect(try reported("cursor", graph) == .string("n01"))
    #expect(try reported("scroll", graph) == .integer(0))
  }

  @Test
  func `a page key moves the cursor a page less one and scrolls as far`() throws {
    let (app, graph) = scrollingGraph()

    #expect(
      Step.run(app, graph: graph, event: key(.pageDown), isolation: MainActor.shared)
        == .handled)
    #expect(try reported("cursor", graph) == .string("n06"))
    #expect(try reported("scroll", graph) == .integer(5))
    Step.run(app, graph: graph, event: key(.pageUp), isolation: MainActor.shared)
    #expect(try reported("cursor", graph) == .string("n01"))
    #expect(try reported("scroll", graph) == .integer(0))
  }

  @Test
  func `a page key at the last or first row shows a cursor the wheel scrolled away`()
    throws
  {
    let (app, graph) = scrollingGraph()
    Step.run(app, graph: graph, event: key(.end), isolation: MainActor.shared)

    #expect(
      Step.run(app, graph: graph, event: key(.pageDown), isolation: MainActor.shared)
        == .ignored)
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    #expect(try reported("scroll", graph) == .integer(21))
    #expect(
      Step.run(app, graph: graph, event: key(.pageDown), isolation: MainActor.shared)
        == .handled)
    #expect(try reported("scroll", graph) == .integer(24))
    #expect(try reported("cursor", graph) == .string("n30"))

    Step.run(app, graph: graph, event: key(.home), isolation: MainActor.shared)
    #expect(
      Step.run(app, graph: graph, event: key(.pageUp), isolation: MainActor.shared)
        == .ignored)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(
      Step.run(app, graph: graph, event: key(.pageUp), isolation: MainActor.shared)
        == .handled)
    #expect(try reported("scroll", graph) == .integer(0))
  }

  @Test
  func `a tree whose rows fit declares no page keys`() {
    var tree = TreeControl(flatNodes(5))
    tree.viewState = TreeState()

    #expect(!tree.keyBindings.contains { $0.key.code == .pageDown })
  }

  @Test
  func `a fold brings the row it folds into view`() throws {
    let (app, graph) = scrollingGraph(foldedNodes(), cursor: "n19")
    #expect(try reported("scroll", graph) == .integer(26))
    let node = try treeNode(graph)

    try Step.deliver(
      TreeEvent.fold("dir", collapsed: true).described, to: node.identity, graph: graph,
      isolation: MainActor.shared)

    #expect(try reported("content", graph) == .integer(20))
    #expect(try reported("cursor", graph) == .string("dir"))
    #expect(try reported("selectedRow", graph) == .integer(0))
    #expect(try reported("scroll", graph) == .integer(0))
    #expect(app.log == ["cursor dir", "toggle dir true"])
  }

  @Test
  func
    `a click after the wheel on a tree the program owns keeps the rows where they are`()
    throws
  {
    let (app, graph) = scrollingGraph()
    for _ in 0..<3 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(try reported("scroll", graph) == .integer(9))

    Step.run(
      app, graph: graph, event: click(column: 8, row: 2), isolation: MainActor.shared)

    #expect(app.cursor == "n12")
    #expect(try reported("scroll", graph) == .integer(9))
    #expect(try reported("wheeled", graph) == .bool(false))
  }

  @Test
  func `a key after the wheel ends at the same rows whoever owns the cursor`() throws {
    var offsets: [DescriptionValue?] = []
    for owns in [true, false] {
      let app = CursorApp(
        flatNodes(), cursor: owns ? "n01" : nil, reports: owns, owns: owns)
      let graph = makeGraph(for: app, columns: 40, rows: 6)
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
      for _ in 0..<3 {
        Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
      }
      Step.run(app, graph: graph, event: key(.down), isolation: MainActor.shared)
      #expect(try reported("cursor", graph) == .string("n02"))
      offsets.append(try reported("scroll", graph))
    }

    #expect(offsets == [.integer(1), .integer(1)])
  }

  @Test
  func `a fold after the wheel brings the cursor back and clears wheeled`() throws {
    let (app, graph) = scrollingGraph(foldedNodes(), cursor: "dir")
    for _ in 0..<2 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(try reported("scroll", graph) == .integer(6))
    #expect(try reported("wheeled", graph) == .bool(true))

    Step.run(app, graph: graph, event: key(.enter), isolation: MainActor.shared)

    #expect(app.log == ["toggle dir true"])
    #expect(try reported("selectedRow", graph) == .integer(0))
    #expect(try reported("scroll", graph) == .integer(0))
    #expect(try reported("wheeled", graph) == .bool(false))
  }

  @Test
  func `rows added above the cursor scroll it into view`() throws {
    let (app, graph) = scrollingGraph(cursor: "n30")
    #expect(try reported("scroll", graph) == .integer(24))

    app.nodes = (1...4).map { TreeNode("x\($0)", id: "x\($0)") } + flatNodes()
    graph.update()
    graph.layoutIfNeeded()

    #expect(try reported("selectedRow", graph) == .integer(33))
    #expect(try reported("scroll", graph) == .integer(28))
  }

  @Test
  func `a height that shrinks scrolls the cursor into view unless the wheel moved it`()
    throws
  {
    let (_, graph) = scrollingGraph(rows: 12, cursor: "n11")
    #expect(try reported("scroll", graph) == .integer(0))
    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()
    #expect(try reported("scroll", graph) == .integer(5))

    let (app, wheeled) = scrollingGraph(rows: 12, cursor: "n01")
    Step.run(app, graph: wheeled, event: wheel(.down), isolation: MainActor.shared)
    wheeled.resize(to: TerminalSize(columns: 40, rows: 6))
    wheeled.layoutIfNeeded()
    #expect(try reported("scroll", wheeled) == .integer(3))
    #expect(try reported("cursor", wheeled) == .string("n01"))
  }

  @Test
  func `a key after the wheel lets a shrink show the cursor it moved`() throws {
    let (app, graph) = scrollingGraph(rows: 12)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    for _ in 0..<10 {
      Step.run(app, graph: graph, event: key(.down), isolation: MainActor.shared)
    }
    #expect(try reported("wheeled", graph) == .bool(false))

    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    #expect(try reported("cursor", graph) == .string("n11"))
    #expect(try reported("scroll", graph) == .integer(5))
  }

  @Test
  func `rows that shrink while wheeled to the end keep the last rows in view`() throws {
    let (app, graph) = scrollingGraph()
    for _ in 0..<8 {
      Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    }
    #expect(try reported("scroll", graph) == .integer(24))

    app.nodes = flatNodes(12)
    graph.update()
    graph.layoutIfNeeded()

    #expect(try reported("scroll", graph) == .integer(6))
    #expect(try reported("content", graph) == .integer(12))
  }

  @Test
  func `a press lands on the row drawn under it and the scroll mark takes none`() {
    var tree = TreeControl(flatNodes())
    tree.viewState.scroll = ListScroll(offset: 10)
    tree.viewState.shown = "n01"
    tree.viewState.wheeled = true
    func press(column: Int, row: Int) -> DescribedEvent? {
      tree.describedEvent(
        for: PointerEvent(
          kind: .press(.left), position: TerminalPosition(column: column, row: row),
          size: TerminalSize(columns: 40, rows: 6), charset: .unicode))
    }

    #expect(press(column: 10, row: 2) == TreeEvent.cursor("n13").described)
    #expect(press(column: 39, row: 2) == nil)
  }

  @Test
  func `scrolling by keys and by the events they describe reach the same state`()
    async throws
  {
    let (keyed, byKeys) = scrollingGraph()
    let keys: [KeyCode] = [.pageDown, .pageDown, .end, .pageUp, .up]
    for code in keys {
      Step.run(keyed, graph: byKeys, event: key(code), isolation: MainActor.shared)
    }

    let (described, byEvents) = scrollingGraph()
    let node = try treeNode(byEvents)
    let events: [TreeEvent] = [
      .page("n06", rows: 5), .page("n11", rows: 5), .cursor("n30"),
      .page("n25", rows: -5), .cursor("n24"),
    ]
    for event in events {
      try Step.deliver(
        event.described, to: node.identity, graph: byEvents, isolation: MainActor.shared)
    }

    #expect(try treeNode(byKeys).viewState == treeNode(byEvents).viewState)
    #expect(try reported("cursor", byKeys) == .string("n24"))
    #expect(keyed.log == described.log)
  }
}

/// The default nodes as a tree draws them 40 columns wide: `src` on row 0 with its chevron
/// at columns 2 and 3, `src/main.rs` and `src/lib.rs` on rows 1 and 2, `src/pages` on row 3
/// with its chevron at columns 4 and 5, and `Cargo.toml` on row 5.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TreeActivationTests {
  @Test
  func
    `Enter on a leaf activates it when onActivate is set and is not declared otherwise`()
    throws
  {
    let reading = CursorApp(cursor: "src/main.rs")
    reading.activates = true
    let readingGraph = try focusedGraph(reading)
    let unread = CursorApp(cursor: "src/main.rs")
    let unreadGraph = try focusedGraph(unread)

    #expect(declaredCodes(readingGraph).contains(.enter))
    #expect(told(reading, readingGraph, by: key(.enter)) == ["activate src/main.rs"])
    #expect(!declaredCodes(unreadGraph).contains(.enter))
    #expect(told(unread, unreadGraph, by: key(.enter)).isEmpty)
  }

  @Test
  func `Enter on a group folds it and never activates`() throws {
    let app = CursorApp(cursor: "src")
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(told(app, graph, by: key(.enter)) == ["toggle src true"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `a press on a chevron folds under both values and never activates`(
    activation: RowActivation
  ) throws {
    let app = CursorApp(cursor: "src")
    app.activation = activation
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(
      told(app, graph, tapping: 4, 3) == ["cursor src/pages", "toggle src/pages false"])
  }

  @Test
  func
    `under firstPress a press on a leaf moves a program-owned cursor once and activates`()
    throws
  {
    let app = CursorApp(cursor: "src")
    app.activation = .firstPress
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(
      told(app, graph, tapping: 9, 2) == ["cursor src/lib.rs", "activate src/lib.rs"])
  }

  @Test
  func
    `under firstPress a press on the stated cursor's leaf activates without reporting onCursor`()
    throws
  {
    let app = CursorApp(cursor: "src/lib.rs")
    app.activation = .firstPress
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(told(app, graph, tapping: 9, 2) == ["activate src/lib.rs"])
  }

  @Test
  func `under firstPress a double press on a leaf activates once`() throws {
    let app = CursorApp(cursor: "src")
    app.activation = .firstPress
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(
      told(app, graph, tapping: 9, 2, times: 2)
        == ["cursor src/lib.rs", "activate src/lib.rs"])
  }

  @Test
  func
    `under firstPress a double press on a leaf that shows a card over it opens it once`()
  {
    let app = CursorApp(cursor: "src")
    app.activation = .firstPress
    app.activates = true
    let probe = PressProbe()
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          app.body
          probe.view(from: 2, when: app.log.contains("activate src/lib.rs"))
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    doublePress(app, in: graph, column: 9, row: 2)

    #expect(app.log == ["cursor src/lib.rs", "activate src/lib.rs"])
    #expect(probe.heard == 0)
  }

  @Test
  func `under secondPress a double press on a leaf activates`() throws {
    let app = CursorApp(cursor: "src")
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(told(app, graph, tapping: 9, 2) == ["cursor src/lib.rs"])
    #expect(told(app, graph, tapping: 9, 2).isEmpty)
    #expect(
      told(app, graph, tapping: 9, 5, times: 2) == [
        "cursor Cargo.toml", "activate Cargo.toml",
      ])
  }

  @Test
  func
    `a press on a group's label folds it on its release under firstPress and on the second press under secondPress`()
    throws
  {
    let first = CursorApp(cursor: "src")
    first.activation = .firstPress
    first.activates = true
    let firstGraph = try focusedGraph(first)
    let second = CursorApp(cursor: "src")
    second.activates = true
    let secondGraph = try focusedGraph(second)

    #expect(told(first, firstGraph, tapping: 7, 0) == ["toggle src true"])
    #expect(told(second, secondGraph, tapping: 7, 0).isEmpty)
    #expect(told(second, secondGraph, tapping: 7, 0, times: 2) == ["toggle src true"])
  }

  @Test
  func `under firstPress a release on another row activates nothing`() throws {
    let app = CursorApp(cursor: "src")
    app.activation = .firstPress
    app.activates = true
    let graph = try focusedGraph(app)

    let pressed = told(
      app, graph,
      by: .mouse(
        MouseEvent(kind: .press(.left), position: TerminalPosition(column: 9, row: 2))))
    let released = told(
      app, graph,
      by: .mouse(
        MouseEvent(kind: .release(.left), position: TerminalPosition(column: 9, row: 1))))

    #expect(pressed == ["cursor src/lib.rs"])
    #expect(released.isEmpty)
  }

  @Test
  func
    `under firstPress a release after the wheel brought another row under it activates nothing`()
    throws
  {
    let app = CursorApp((0..<12).map { TreeNode("f\($0)", id: "f\($0)") }, cursor: "f0")
    app.activation = .firstPress
    app.activates = true
    let graph = try focusedGraph(app)

    let told =
      told(app, graph, by: pointerInput(.press(.left), 7, 1))
      + told(app, graph, by: pointerInput(.scroll(.down), 7, 1))
      + told(app, graph, by: pointerInput(.release(.left), 7, 1))

    #expect(told == ["cursor f1"])
  }

  @Test
  func
    `under firstPress a release after the press's onCursor added a row above activates nothing`()
    throws
  {
    let app = CursorApp(cursor: "src")
    app.activation = .firstPress
    app.activates = true
    app.insertsOnCursor = true
    let graph = try focusedGraph(app)

    let told =
      told(app, graph, by: pointerInput(.press(.left), 9, 2))
      + told(app, graph, by: pointerInput(.release(.left), 9, 2))

    #expect(told == ["cursor src/lib.rs"])
  }

  @Test
  func `under secondPress a triple press on a leaf activates once`() throws {
    let app = CursorApp(cursor: "src")
    app.activates = true
    let graph = try focusedGraph(app)

    #expect(
      told(app, graph, tapping: 9, 2, times: 3)
        == ["cursor src/lib.rs", "activate src/lib.rs"])
  }

  @Test
  func `a described activate is refused for a group, a hidden row or an unknown id`() {
    let state = TreeState()

    #expect(state.applying(.activate("src"), to: defaultNodes).isHandled == false)
    #expect(
      state.applying(.activate("src/pages/menu.rs"), to: defaultNodes).isHandled == false)
    #expect(state.applying(.activate("nope"), to: defaultNodes).isHandled == false)
    #expect(
      state.applying(.activate("src/lib.rs"), to: defaultNodes).activated == "src/lib.rs")
    #expect(
      TreeEvent(TreeEvent.activate("src/lib.rs").described) == .activate("src/lib.rs"))
  }
}
