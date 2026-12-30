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

private enum MenuBarFixtures {
  /// The menus of the preview: File, View, and Help.
  static var previewMenus: [MenuBarMenu] {
    [
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: [
          MenuItem("zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem("zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          "-",
          MenuItem("sidebar", label: "Sidebar").checked(),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation")]),
    ]
  }

  /// The menus of the strip and the dock: File, Edit, View, Go, and Help.
  static var stripMenus: [MenuBarMenu] {
    [
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "Edit", id: "edit",
        items: [
          MenuItem("undo", label: "Undo").keyboardShortcut("cmd", "z"),
          "-",
          "copy",
          MenuItem("paste", label: "Paste").disabled(reason: "Clipboard is empty"),
        ]),
      MenuBarMenu(
        "View", id: "view",
        items: [
          MenuItem("zoom-in", label: "Zoom in").keyboardShortcut("cmd", "+"),
          MenuItem("zoom-out", label: "Zoom out").keyboardShortcut("cmd", "-"),
          MenuItem("actual", label: "Reset zoom").keyboardShortcut("cmd", "0"),
          "-",
          MenuItem("sidebar", label: "Sidebar").checked(),
          MenuItem("statusbar", label: "Footer").checked(),
        ]),
      MenuBarMenu(
        "Go", id: "go",
        items: [
          .header("Go to"),
          MenuItem("deploys", label: "Deploys", icon: .rocket)
            .detail("Production and previews"),
          MenuItem("logs", label: "Logs", icon: .list),
          "-",
          MenuItem("quit", label: "Quit").danger(),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation", icon: .file)]),
    ]
  }

  /// The section `menubar strip`: the strip with one menu open and a row highlighted.
  @MainActor @ViewBuilder
  static func stripMenuBar(open: String, active: String) -> some View {
    MenuBar(stripMenus)
      .open(open)
      .active(active)
      .menuBarStyle(.strip)
  }

  /// The section `menubar pill`: the floating pill, closed and then with a menu open.
  @MainActor @ViewBuilder
  static func pillMenuBar(open: String?, active: String?) -> some View {
    MenuBar([
      MenuBarMenu(
        "Deploys", id: "deploys",
        items: [
          MenuItem("deploy-prod", label: "Deploy to production", icon: .rocket)
            .keyboardShortcut("cmd", "d"),
          MenuItem("deploy-staging", label: "Deploy to staging", icon: .rocket),
          "-",
          MenuItem("rollback", label: "Roll back", icon: .undo)
            .disabled(reason: "No previous release"),
        ]),
      MenuBarMenu(
        "Services", id: "services",
        items: [
          MenuItem("all", label: "Every service", icon: .list),
          MenuItem("degraded", label: "Degraded", icon: .warning),
          MenuItem("paused", label: "Paused", icon: .history),
          "-",
          MenuItem("new", label: "New host…").keyboardShortcut("n"),
        ]),
      MenuBarMenu(
        "Logs", id: "logs",
        items: [MenuItem("tail", label: "Tail logs", icon: .list)]),
      MenuBarMenu(
        "Settings", id: "settings",
        items: [MenuItem("prefs", label: "Preferences").keyboardShortcut("cmd", ",")]),
    ])
    .icon(.bolt)
    .open(open)
    .active(active)
    .menuBarStyle(.pill)
  }

  /// The section `menubar dock`: a strip with two menus, the first open, as the reference
  /// docks it; the dock is the surface's, so the bar draws as it does in the main region.
  @MainActor @ViewBuilder
  static func dockMenuBar() -> some View {
    MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("new", label: "New terminal").keyboardShortcut("cmd", "n"),
          MenuItem("open", label: "Open…").keyboardShortcut("cmd", "o"),
          "-",
          MenuItem("close", label: "Close").keyboardShortcut("cmd", "w"),
        ]),
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem("docs", label: "Documentation", icon: .file)]),
    ])
    .docked()
    .open("file")
    .active("open")
  }

  /// The preview `menubar`: a quiet strip and a floating pill with the app's mark.
  @MainActor @ViewBuilder
  static func menuBarPreview() -> some View {
    MenuBar(previewMenus)
    MenuBar(previewMenus)
      .icon(.bolt)
      .menuBarStyle(.pill)
  }
}

/// Two rows whose keys differ only in case, and one that names Shift and a command.
private enum CapitalRows {
  static var menuBar: MenuBar {
    MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("redo", label: "Redo").keyboardShortcut("R"),
          MenuItem("refresh", label: "Refresh").keyboardShortcut("r"),
          MenuItem("both", label: "Both").keyboardShortcut("cmd", "N"),
        ])
    ])
    .open("file")
  }
}

/// An app whose open menu holds the rows of ``CapitalRows``.
private final class CapitalApp: Application {
  var acted: [String] = []

  var body: some View {
    CapitalRows.menuBar.onAction { [self] id in acted.append(id) }
  }

  func apply(_ event: InputEvent) {}
}

/// An app holding a menu bar whose open menu it owns, and the actions it was told of.
private final class BarApp: Application {
  var open: String?
  var acted: [String] = []
  var toggles: [String] = []
  var style = MenuBarStyle.strip

  var body: some View {
    MenuBar(MenuBarFixtures.stripMenus)
      .open(open)
      .onToggle { [self] id, isOpen in
        toggles.append("\(id) \(isOpen)")
        open = isOpen ? id : nil
      }
      .onAction { [self] id in
        acted.append(id)
      }
      .menuBarStyle(style)
  }

  func apply(_ event: InputEvent) {}
}

/// An app whose menu bar the program holds open: it never honours `toggle`, so only a
/// person's own close can end it. Shortcuts show on the rows of two menus.
private final class StubbornApp: Application {
  var open: String? = "file"
  var acted: [String] = []
  var toggles: [String] = []
  var applied: [InputEvent] = []

  var body: some View {
    MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("save", label: "Save").keyboardShortcut("ctrl", "s"),
          MenuItem("export", label: "Export").keyboardShortcut("ctrl", "e")
            .disabled(reason: "Nothing to export"),
        ]),
      MenuBarMenu(
        "Edit", id: "edit",
        items: [MenuItem("undo", label: "Undo").keyboardShortcut("ctrl", "z")]),
    ])
    .open(open)
    .onToggle { [self] id, isOpen in toggles.append("\(id) \(isOpen)") }
    .onAction { [self] id in acted.append(id) }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// An app with a menu bar over rows that take focus, both owned by the app.
private final class FocusApp: Application {
  var open: String?
  var acted: [String] = []
  var selection = "alpha"
  var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      MenuBar(MenuBarFixtures.stripMenus)
        .open(open)
        .onToggle { [self] id, isOpen in open = isOpen ? id : nil }
        .onAction { [self] id in
          acted.append(id)
          open = nil
        }
      SelectableRows(
        rows: ["alpha", "beta", "gamma"], selection: selection,
        select: setSelection)
    }
  }

  private func setSelection(_ id: String) {
    selection = id
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// What an app's menu bar changed: the open menu and what was chosen.
private struct BarModel: Equatable {
  var open: String?
  var acted: [String]
  var toggles: [String]

  init(_ app: BarApp) {
    open = app.open
    acted = app.acted
    toggles = app.toggles
  }
}

@MainActor
private func makeGraph(for app: BarApp, columns: Int = 80) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: 10))
  graph.layoutIfNeeded()
  return graph
}

private func press(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func click(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

private func motion(column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

/// The menu bar's node of `graph`.
@MainActor
private func menuBarIdentity(in graph: ViewGraph) throws -> NodeIdentity {
  try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "menubar" }?.identity)
}

/// The cursor the menu bar holds, as the projection reads it.
@MainActor
private func heldCursor(in graph: ViewGraph) throws -> DescriptionValue? {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "menubar" })
    .viewState["cursor"]
}

/// The page's states by id, drawn from the catalogue's data.
@MainActor
private func state(_ id: String) -> AnyView {
  switch id {
  case "strip": AnyView(MenuBarFixtures.stripMenuBar(open: "view", active: "zoom-out"))
  case "strip-step-1": AnyView(MenuBarFixtures.stripMenuBar(open: "file", active: "open"))
  case "pill": AnyView(MenuBarFixtures.pillMenuBar(open: nil, active: nil))
  case "pill-step-1":
    AnyView(MenuBarFixtures.pillMenuBar(open: "services", active: "degraded"))
  case "dock":
    // A docked bar is the last thing on the screen, so its menu opens above it.
    AnyView(
      VStack(alignment: .leading, spacing: 0) {
        Spacer()
        MenuBarFixtures.dockMenuBar()
      })
  default:
    AnyView(
      VStack(alignment: .leading, spacing: 1) { MenuBarFixtures.menuBarPreview() })
  }
}

@MainActor
@Suite
struct `MenuBar kind` {
  @Test(
    arguments: [
      "strip", "strip-step-1", "pill", "pill-step-1", "dock", "preview",
    ], [80, 40])
  func `every state is the page's wireframe at 80 and at 40 columns`(
    id: String, columns: Int
  ) async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/menubar.md", "\(id)-\(columns)")
    let screen = try await screen(
      of: { state(id) }, columns: columns, rows: wireframe.rowCount, profile: probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(id) \(columns): \(difference.map { "\($0)" } ?? "")")
  }

  // MARK: Forms

  @Test
  func `the strip's ASCII form is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/menubar.md", "strip-ascii-40")
    let screen = try await screen(
      of: { state("strip") }, columns: 40, rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the open title keeps its caps and turns reverse under NO_COLOR`() async throws {
    let picture = try await drawnPicture(
      state("strip-step-1"), columns: 40, rows: 8, profile: .noColor)

    #expect(picture.rows[0] == "▐File▌ Edit  View  Go  Help")
    #expect(picture.styles.contains("reverse"))
  }

  // MARK: Keys and events

  @Test
  func `a title past the bar's width keeps its menu open as a person steps to it`() {
    let app = BarApp()
    let graph = makeGraph(for: app, columns: 16)

    for code in [KeyCode.function(10), .right, .right, .right] {
      Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
    }

    #expect(app.toggles == ["file true", "edit true", "view true", "go true"])
    let rows = drawnRows(graph, columns: 16)
    #expect(rows.contains { $0.contains("Deploys") }, "\(rows)")
  }

  @Test
  func `a menu the program opens past the bar's width shows and moves to its title`()
    throws
  {
    let app = BarApp()
    app.open = "go"
    let graph = makeGraph(for: app, columns: 16)

    #expect(app.toggles.isEmpty)
    let rows = drawnRows(graph, columns: 16)
    #expect(rows.contains { $0.contains("Deploys") }, "\(rows)")

    graph.resize(to: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    let column = try menuColumn(of: graph)
    #expect(column == 18)
  }

  @Test
  func `a closed menu bar declares F10 and an open one declares the keys of its menu`()
    throws
  {
    let menus = MenuBarFixtures.stripMenus
    let closed = MenuBar(menus).declaredKeys
    let open = MenuBar(menus).open("file").declaredKeys

    #expect(closed.map(\.key) == [KeyPattern(.function(10))])
    #expect(closed.map(\.event) == [OwnedMenuEvent.toggle("file", open: true).described])
    #expect(
      open.map(\.key) == [
        KeyPattern(.left), KeyPattern(.right), KeyPattern(.up), KeyPattern(.down),
        KeyPattern(.escape), KeyPattern(.enter),
        KeyPattern(.character("n"), modifiers: .super),
        KeyPattern(.character("o"), modifiers: .super),
        KeyPattern(.character("w"), modifiers: .super),
      ])
    // The rows draw their keys, so the legend leaves them out.
    #expect(
      open.map(\.isDrawn) == [Bool](repeating: false, count: 6) + [true, true, true])
    #expect(open.first?.event == OwnedMenuEvent.toggle("help", open: true).described)
    #expect(
      open.dropFirst().first?.event == OwnedMenuEvent.toggle("edit", open: true).described
    )
  }

  @Test
  func `the names of a row's chord spell the key it binds`() {
    #expect(
      KeyPattern(chord: ["ctrl", "s"]) == KeyPattern(.character("s"), modifiers: .control)
    )
    #expect(
      KeyPattern(chord: ["cmd", "shift", "C"])
        == KeyPattern(.character("C"), modifiers: .super))
    // Shift and a lower case letter is the capital a terminal sends.
    #expect(KeyPattern(chord: ["shift", "r"]) == KeyPattern(.character("R")))
    #expect(KeyPattern(chord: ["shift", "R"]) == KeyPattern(.character("R")))
    #expect(KeyPattern(chord: ["R"]) == KeyPattern(.character("R")))
    #expect(KeyPattern(chord: ["r"]) == KeyPattern(.character("r")))
    #expect(
      KeyPattern(chord: ["cmd", "enter"]) == KeyPattern(.enter, modifiers: .super))
    #expect(KeyPattern(chord: ["F5"]) == KeyPattern(.function(5)))
    #expect(KeyPattern(chord: []) == nil)
    #expect(KeyPattern(chord: ["hyper", "x"]) == nil)
    #expect(KeyPattern(chord: ["ctrl", "nonsense"]) == nil)
  }

  @Test
  func `a capital on a row draws as Shift and the letter and binds the capital`()
    async throws
  {
    let keys = CapitalRows.menuBar.declaredKeys.filter(\.isDrawn).map(\.key)
    #expect(
      keys == [
        KeyPattern(.character("R")), KeyPattern(.character("r")),
        KeyPattern(.character("N"), modifiers: .super),
      ])

    let unicode = try await drawnPicture(
      CapitalRows.menuBar, columns: 24, rows: 6, profile: .noColor)
    let ascii = try await drawnPicture(
      CapitalRows.menuBar.environment(\.charset, .ascii), columns: 28, rows: 6,
      profile: .noColor)
    func row(_ picture: DrawnPicture, _ label: String) throws -> String {
      try #require(picture.rows.first { $0.contains(label) })
    }
    #expect(try row(unicode, "Redo") == "│▌ Redo      ⇧r │")
    #expect(try row(unicode, "Refresh") == "│  Refresh    r │")
    #expect(try row(unicode, "Both") == "│  Both     ⌘⇧n │")
    #expect(try row(ascii, "Redo") == "|> Redo         shift-r |")
    #expect(try row(ascii, "Refresh") == "|  Refresh            r |")
    #expect(try row(ascii, "Both") == "|  Both     cmd-shift-n |")
  }

  @Test
  func `rows that spell one capital three ways declare one key`() {
    let menuBar = MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem("a", label: "A").keyboardShortcut("R"),
          MenuItem("b", label: "B").keyboardShortcut("shift", "r"),
          MenuItem("c", label: "C").keyboardShortcut("shift", "R"),
        ])
    ])
    .open("file")
    let drawn = menuBar.declaredKeys.filter(\.isDrawn)

    #expect(drawn.map(\.key) == [KeyPattern(.character("R"))])
    #expect(drawn.map(\.label) == ["A"])
  }

  @Test(
    arguments: [
      ("a legacy capital", Key(code: .character("R"))),
      (
        "a Shift-R the kitty protocol reports as r with Shift",
        Key(code: .character("r"), modifiers: .shift, shiftedCode: .character("R"))
      ),
    ])
  func `Shift-R chooses the capital row and r the lower case row`(
    name: String, shifted: Key
  ) {
    func choose(_ key: Key) -> [String] {
      let app = CapitalApp()
      let graph = ViewGraph(
        root: { app.body }, size: TerminalSize(columns: 40, rows: 10))
      graph.layoutIfNeeded()
      _ = Step.run(
        app, graph: graph, event: .key(key), isolation: MainActor.shared)
      return app.acted
    }

    #expect(choose(shifted) == ["redo"], "\(name)")
    #expect(choose(Key(code: .character("r"))) == ["refresh"])
  }

  @Test
  func `the keys of a menu bar and its described events end in equal models`() throws {
    let byKey = BarApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = BarApp()
    let eventGraph = makeGraph(for: byEvent)
    let node = try menuBarIdentity(in: eventGraph)

    let dispositions = [press(.function(10)), press(.right), press(.enter)].map {
      Step.run(byKey, graph: keyGraph, event: $0, isolation: MainActor.shared)
    }
    for event in [
      OwnedMenuEvent.toggle("file", open: true), .toggle("edit", open: true),
      .select("undo"),
    ] {
      try Step.deliver(
        event.described, to: node, graph: eventGraph, isolation: MainActor.shared)
    }

    #expect(dispositions == [.handled, .handled, .handled])
    #expect(BarModel(byKey).acted == ["undo"])
    #expect(BarModel(byKey).open == nil)
    #expect(BarModel(byKey) == BarModel(byEvent))
  }

  @Test
  func `the cursor a key moves and the one a pointer moves end in equal held states`()
    throws
  {
    let byKey = BarApp()
    byKey.open = "file"
    let keyGraph = makeGraph(for: byKey)
    let byEvent = BarApp()
    byEvent.open = "file"
    let eventGraph = makeGraph(for: byEvent)
    let node = try menuBarIdentity(in: eventGraph)

    #expect(try heldCursor(in: keyGraph) == .string("new"))
    Step.run(byKey, graph: keyGraph, event: press(.down), isolation: MainActor.shared)
    Step.run(byKey, graph: keyGraph, event: press(.down), isolation: MainActor.shared)
    for event in [OwnedMenuEvent.move(.next), .move(.next)] {
      try Step.deliver(
        event.described, to: node, graph: eventGraph, isolation: MainActor.shared)
    }

    #expect(try heldCursor(in: keyGraph) == .string("close"))
    #expect(try heldCursor(in: keyGraph) == heldCursor(in: eventGraph))
    #expect(BarModel(byKey) == BarModel(byEvent))
  }

  @Test
  func `Enter chooses the row the held cursor is on`() throws {
    let app = BarApp()
    app.open = "file"
    let graph = makeGraph(for: app)

    Step.run(app, graph: graph, event: press(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: press(.enter), isolation: MainActor.shared)

    #expect(app.acted == ["open"])
  }

  @Test
  func `a held cursor on a row the open menu does not have starts over`() {
    let bar = MenuBar(MenuBarFixtures.stripMenus).open("edit")
    var gone = OwnedMenuState(cursor: "close")
    var kept = OwnedMenuState(cursor: "undo")

    bar.reconcile(&gone, isFocused: false)
    bar.reconcile(&kept, isFocused: false)

    #expect(gone.cursor == nil)
    #expect(kept.cursor == "undo")
  }

  @Test
  func `escape closes the open menu and the left arrow wraps to the last title`() {
    let app = BarApp()
    app.open = "file"
    let graph = makeGraph(for: app)

    Step.run(app, graph: graph, event: press(.left), isolation: MainActor.shared)
    #expect(app.open == "help")
    Step.run(app, graph: graph, event: press(.escape), isolation: MainActor.shared)
    #expect(app.open == nil)
    #expect(app.toggles == ["help true", "help false"])
  }

  // MARK: Pointer

  @Test
  func `clicking a title toggles its menu`() {
    let app = BarApp()
    let graph = makeGraph(for: app)

    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    #expect(app.open == "edit")
    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    #expect(app.open == nil)
  }

  @Test
  func `a click on a row chooses it and closes the menu like Enter`() {
    let byClick = BarApp()
    byClick.open = "file"
    let clickGraph = makeGraph(for: byClick)
    let byKey = BarApp()
    byKey.open = "file"
    let keyGraph = makeGraph(for: byKey)

    // The File menu's first row, `New terminal`, under the strip's two rows and the ring.
    Step.run(
      byClick, graph: clickGraph, event: click(column: 4, row: 3),
      isolation: MainActor.shared)
    Step.run(byKey, graph: keyGraph, event: press(.enter), isolation: MainActor.shared)

    #expect(BarModel(byClick).acted == ["new"])
    #expect(BarModel(byClick) == BarModel(byKey))
  }

  @Test
  func
    `a double press on a row that closes the menu acts once and the view beneath hears nothing`()
  {
    let app = BarApp()
    app.open = "file"
    let probe = PressProbe()
    // `New terminal` is at row 3; the probe lies beneath it.
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          probe.view(from: 3)
          app.body
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    doublePress(app, in: graph, column: 4, row: 3)

    #expect(app.acted == ["new"])
    #expect(probe.heard == 0)
  }

  @Test
  func `moving over another title opens it while a menu is open`() {
    let app = BarApp()
    app.open = "file"
    let graph = makeGraph(for: app)

    Step.run(
      app, graph: graph, event: motion(column: 14, row: 0), isolation: MainActor.shared)

    #expect(app.open == "view")
  }

  @Test
  func `a click outside an open menu closes it and a click on a disabled row does not`() {
    let app = BarApp()
    app.open = "edit"
    let graph = makeGraph(for: app)

    // `Paste` is disabled.
    Step.run(
      app, graph: graph, event: click(column: 10, row: 6), isolation: MainActor.shared)
    #expect(app.open == "edit")
    #expect(app.acted.isEmpty)
    Step.run(
      app, graph: graph, event: click(column: 70, row: 9), isolation: MainActor.shared)
    #expect(app.open == nil)
  }

  @Test
  func `a press beside a button outside an open menu only closes the menu`() {
    let app = BarApp()
    app.open = "edit"
    var presses = 0
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          Button("Save") { presses += 1 }
            .padding(EdgeInsets(top: 9, leading: 40, bottom: 0, trailing: 0))
          app.body
        }
        .buttonPressArea(.adjacentRows)
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    func press() {
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        let mouse = MouseEvent(
          kind: kind, position: TerminalPosition(column: 42, row: 8))
        Step.run(app, graph: graph, event: .mouse(mouse), isolation: MainActor.shared)
      }
    }

    press()
    #expect(app.open == nil)
    #expect(presses == 0)

    press()
    #expect(presses == 1)
  }

  @Test
  func `a press on the ring, a separator or a disabled row is taken and changes nothing`()
    throws
  {
    let app = BarApp()
    app.open = "edit"
    let graph = makeGraph(for: app)
    let before = BarModel(app)
    let bar = MenuBar(MenuBarFixtures.stripMenus).open("edit")

    // The ring spans columns 6 to 19 and rows 2 to 7: its top border, `Undo`, a separator,
    // `Copy`, the disabled `Paste`, and its bottom border. Its layer starts on the row
    // above, which it leaves undrawn.
    let edit = try #require(MenuBarFixtures.stripMenus.first { $0.id == "edit" })
    let menu = bar.popover(of: edit, dismiss: OwnedMenuEvent.consume.described)
    for (column, row) in [(10, 2), (10, 4), (10, 6), (6, 5), (10, 7)] {
      let pointer = PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column - 6, row: row - 1),
        size: TerminalSize(columns: 14, rows: 7), charset: .unicode)
      #expect(menu.describedEvent(for: pointer)?.name == "consume", "\(column) \(row)")
    }
    for (column, row) in [(10, 2), (10, 4), (10, 6), (6, 5), (10, 7)] {
      let result = Step.run(
        app, graph: graph, event: click(column: column, row: row),
        isolation: MainActor.shared)
      #expect(result == .handled, "\(column) \(row)")
    }
    #expect(BarModel(app) == before)
  }

  @Test
  func `a click inside the wider ASCII ring chooses its row instead of closing the menu`()
  {
    let app = BarApp()
    app.open = "view"
    let graph = ViewGraph(
      root: { app.body.environment(\.charset, .ascii) },
      size: TerminalSize(columns: 40, rows: 10))
    graph.layoutIfNeeded()

    // The chords are `cmd-+` in ASCII, so the ring spans c12 to c35 where the Unicode ring
    // ends at c32.
    Step.run(
      app, graph: graph, event: click(column: 34, row: 3), isolation: MainActor.shared)

    #expect(app.acted == ["zoom-in"])
  }

  @Test
  func `an open menu takes every key from the focused list under it until it closes`()
    throws
  {
    let app = FocusApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    _ = send(press(.tab))
    let list = try #require(graph.focusedIdentity)
    _ = send(press(.down))
    #expect(app.selection == "beta")

    app.open = "file"
    graph.update()
    let bar = try heldCursor(in: graph)
    _ = send(press(.down))
    let moved = try heldCursor(in: graph)
    let tab = send(press(.tab))
    let unrelated = send(.key(Key(code: .character("q"))))

    #expect(app.selection == "beta")
    #expect(moved != bar)
    #expect(tab == .handled)
    #expect(unrelated == .handled)
    #expect(app.applied.isEmpty)

    _ = send(press(.enter))
    #expect(app.acted == ["open"])
    #expect(app.open == nil)
    graph.update()
    #expect(graph.focusedIdentity == list)
    _ = send(press(.down))
    #expect(app.selection == "gamma")

    app.open = "file"
    graph.update()
    _ = send(press(.escape))
    graph.update()
    #expect(app.open == nil)
    #expect(graph.focusedIdentity == list)
    _ = send(press(.up))
    #expect(app.selection == "beta")
  }

  @Test
  func
    `Esc and an outside click close a menu the program holds open and ignores toggle for`()
    throws
  {
    let app = StubbornApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let quit = InputEvent.key(Key(code: .character("q")))

    let swallowed = send(quit)
    let escape = send(press(.escape))
    graph.update()
    let freed = send(quit)

    #expect(swallowed == .handled)
    #expect(escape == .handled)
    #expect(freed == .ignored)
    #expect(app.applied == [quit])
    #expect(app.toggles == ["file false"])
    #expect(try heldCursor(in: graph) == nil)

    // The program's `open` wins once it changes, and a click outside closes that menu too.
    app.open = "edit"
    graph.update()
    #expect(send(quit) == .handled)
    _ = send(click(column: 70, row: 8))
    graph.update()
    #expect(send(quit) == .ignored)
    #expect(app.applied == [quit, quit])
    #expect(app.toggles == ["file false", "edit false"])
  }

  @Test
  func `a key shown on a row of the open menu chooses it, as Enter on it does`() throws {
    let byKey = StubbornApp()
    let keyGraph = ViewGraph(
      root: { byKey.body }, size: TerminalSize(columns: 80, rows: 10))
    keyGraph.layoutIfNeeded()
    let byEvent = StubbornApp()
    let eventGraph = ViewGraph(
      root: { byEvent.body }, size: TerminalSize(columns: 80, rows: 10))
    eventGraph.layoutIfNeeded()
    let node = try menuBarIdentity(in: eventGraph)

    let chosen = Step.run(
      byKey, graph: keyGraph,
      event: .key(Key(code: .character("s"), modifiers: .control)),
      isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.select("save").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)

    #expect(chosen == .handled)
    #expect(byKey.acted == ["save"])
    #expect(byKey.toggles == ["file false"])
    #expect(byKey.applied.isEmpty)
    #expect(byKey.acted == byEvent.acted)
    #expect(byKey.toggles == byEvent.toggles)
    #expect(try heldCursor(in: keyGraph) == heldCursor(in: eventGraph))
  }

  @Test
  func `a shortcut of a disabled row or of a row in another menu is swallowed`() throws {
    let app = StubbornApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()
    func send(_ code: Character) -> EventDisposition {
      Step.run(
        app, graph: graph, event: .key(Key(code: .character(code), modifiers: .control)),
        isolation: MainActor.shared)
    }

    let disabled = send("e")
    let other = send("z")

    #expect(disabled == .handled)
    #expect(other == .handled)
    #expect(app.acted.isEmpty)
    #expect(app.toggles.isEmpty)
    #expect(app.applied.isEmpty)
    // With the menu closed, the same keys reach the app.
    app.open = nil
    graph.update()
    #expect(send("z") == .ignored)
    #expect(app.applied.count == 1)
  }

  // MARK: The cursor

  @Test
  func
    `the cursor starts on the active row and moves over enabled rows without wrapping`()
  {
    let model = MenuBarModel(
      menus: MenuBarFixtures.stripMenus, variant: .strip, icon: nil, open: "edit",
      active: "copy")
    let start = OwnedMenuState()

    var state = model.applying(.move(.next), to: start).state
    // `Paste` is disabled, so the row after `Copy` is none: the cursor stays.
    #expect(state.cursor == "copy")
    state = model.applying(.move(.previous), to: state).state
    #expect(state.cursor == "undo")
    state = model.applying(.move(.previous), to: state).state
    #expect(state.cursor == "undo")
  }

  @Test
  func `choosing a row reports its action and then the menu closing`() {
    let model = MenuBarModel(
      menus: MenuBarFixtures.stripMenus, variant: nil, icon: nil, open: "file",
      active: nil)

    let outcome = model.applying(.select("open"), to: OwnedMenuState())
    let none = model.applying(.select("paste"), to: OwnedMenuState())

    #expect(outcome.reports == [.action("open"), .toggle("file", open: false)])
    #expect(none.isHandled == false)
    #expect(none.reports.isEmpty)
  }
}

@MainActor
@Suite
struct `MenuBar over content` {
  @Test
  func `a press on the bar's row under a menu's title closes the menu`() {
    let app = BarApp()
    app.open = "file"
    let graph = makeGraph(for: app)

    Step.run(
      app, graph: graph, event: click(column: 2, row: 1), isolation: MainActor.shared)

    #expect(app.toggles == ["file false"])
  }

  @Test
  func `a docked menu bar opens its menu above it with room below`() throws {
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<10, id: \.self) { _ in Text("") }
          MenuBarFixtures.dockMenuBar()
          ForEach(0..<12, id: \.self) { _ in Text("") }
        }
      }, size: TerminalSize(columns: 60, rows: 26))
    graph.layoutIfNeeded()

    let nodes = graph.diagnostics.nodes
    let bar = try #require(nodes.first { $0.viewDescription?.role == "menubar" }).frame
    let menu = try #require(nodes.first { $0.viewDescription?.role == "menuPopover" })
      .frame

    #expect(menu.origin.row < bar.origin.row, "\(menu) \(bar)")
  }

  @Test
  func `an open menu covers what is beneath its ring and pushes nothing down`()
    async throws
  {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        MenuBar(MenuBarFixtures.stripMenus).open("file")
        ForEach(0..<10, id: \.self) { index in
          Text("c\(index)" + String(repeating: "c", count: 38))
        }
      }, columns: 40, rows: 10)

    // The bar's two rows and the ring's five cover rows 0 to 7, and no `c` shows inside
    // the ring's width of 21 cells.
    for row in picture.rows[0..<8] {
      #expect(!row.prefix(21).contains("c"), "\(row)")
    }
    // Below and beside the ring the content is where it is without the menu: row 2 holds
    // `c0`, under the two rows of the bar.
    #expect(picture.rows[8].hasPrefix("c6c"))
    #expect(picture.rows[9].hasPrefix("c7c"))
    #expect(picture.rows[2].dropFirst(21).hasPrefix("c"))
  }

  @Test
  func `labels line up beside an icon, an icon with no glyph and no icon`() async throws {
    // A file has a glyph in a Nerd Font alone, and none in Unicode.
    let menuBar = MenuBar([
      MenuBarMenu(
        "Deploy", id: "deploy",
        items: [
          MenuItem("promote", label: "Promote", icon: .rocket),
          MenuItem("copy", label: "Copy URL", icon: .file),
          MenuItem("logs", label: "Logs"),
        ])
    ]).open("deploy")
    let unicode = try await drawnPicture(menuBar, columns: 20, rows: 7, profile: .unicode)
    let ascii = try await drawnPicture(menuBar, columns: 20, rows: 7, profile: .ascii)

    assertInlineSnapshot(of: unicode.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐Deploy▌
      ────────────────────
      ╭─────────────╮
      │▌ ⇑ Promote  │
      │    Copy URL │
      │    Logs     │
      ╰─────────────╯
      """
    }
    // ASCII draws no icons, so no row keeps room for one.
    assertInlineSnapshot(of: ascii.rows.joined(separator: "\n"), as: .lines) {
      """
      [Deploy]
      --------------------
      +-----------+
      |> Promote  |
      |  Copy URL |
      |  Logs     |
      +-----------+
      """
    }
  }

  @Test
  func `a menu wider than its window cuts its labels and keeps its ring`() async throws {
    let menuBar = MenuBar([
      MenuBarMenu(
        "Deploy", id: "deploy",
        items: [
          MenuItem("promote", label: "Promote", icon: .rocket),
          MenuItem("restart", label: "Restart all pods"),
        ])
    ]).open("deploy")
    let picture = try await drawnPicture(menuBar, columns: 21, rows: 6, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐Deploy▌
      ─────────────────────
      ╭───────────────────╮
      │▌ ⇑ Promote        │
      │    Restart all p… │
      ╰───────────────────╯
      """
    }
  }

  @Test
  func `an icon takes the accent on the current row and dims on a disabled one`()
    async throws
  {
    let menuBar = MenuBar([
      MenuBarMenu(
        "Alerts", id: "alerts",
        items: [
          MenuItem("open", label: "Open", icon: .warning),
          MenuItem("muted", label: "Muted", icon: .warning).disabled(),
          MenuItem("degraded", label: "Degraded", icon: .warning),
        ])
    ]).open("alerts")
    let screen = try await listScreen(
      of: { ListViewApp { menuBar } }, columns: 20, rows: 7)

    // The rows top first: the current one, the disabled one, and one in the icon's own role.
    #expect(
      styles(of: "⚠", in: screen)
        == ["fg=accent bg=selection.fill", "fg=disabled", "fg=warning"])
  }

  @Test
  func `a checked row shows its mark in the icon's place`() async throws {
    let menuBar = MenuBar([
      MenuBarMenu(
        "View", id: "view",
        items: [
          MenuItem("sidebar", label: "Sidebar", icon: .list).checked(),
          MenuItem("zoom", label: "Zoom in", icon: .rocket),
          MenuItem("pods", label: "Pods", icon: .rocket).radio("tab").checked(),
          MenuItem("logs", label: "Logs", icon: .list).radio("tab").checked(false),
        ])
    ]).open("view")
    let picture = try await drawnPicture(menuBar, columns: 20, rows: 8, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐View▌
      ────────────────────
      ╭────────────╮
      │▌ ✔ Sidebar │
      │  ⇑ Zoom in │
      │  ◉ Pods    │
      │    Logs    │
      ╰────────────╯
      """
    }
  }

  @Test
  func `a menu with no icons keeps no room for them`() async throws {
    let menuBar = MenuBar([
      MenuBarMenu(
        "Help", id: "help",
        items: [MenuItem("keys", label: "Keys"), MenuItem("about", label: "About")])
    ]).open("help")
    let picture = try await drawnPicture(menuBar, columns: 20, rows: 6, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐Help▌
      ────────────────────
      ╭────────╮
      │▌ Keys  │
      │  About │
      ╰────────╯
      """
    }
  }

  @Test
  func `an open menu in a scroll view shows whole`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        ScrollView {
          MenuBar(MenuBarFixtures.stripMenus).open("file")
        }
        .frame(height: 2)
        ForEach(0..<8, id: \.self) { _ in Text(String(repeating: ".", count: 30)) }
      }, columns: 30, rows: 10)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      ▐File▌ Edit  View  Go  Help
      ──────────────────────────────
      ╭───────────────────╮.........
      │▌ New terminal  ⌘n │.........
      │  Open…         ⌘o │.........
      ├───────────────────┤.........
      │  Close         ⌘w │.........
      ╰───────────────────╯.........
      ..............................
      ..............................
      """
    }
  }
}
