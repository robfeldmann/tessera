import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// The control a trail of `items` is, for what a test asks of the kind itself.
private func control(_ items: [BreadcrumbItem<BreadcrumbID>]) -> BreadcrumbControl {
  BreadcrumbControl(Breadcrumb(items).identified()).onSelect { _ in }
}

private enum BreadcrumbFixtures {
  static var path: [BreadcrumbItem<BreadcrumbID>] {
    [
      BreadcrumbItem("work", id: "work"),
      BreadcrumbItem("src", id: "src"),
      BreadcrumbItem("main.ts", id: "main"),
    ]
  }

  static var long: [BreadcrumbItem<BreadcrumbID>] {
    [
      BreadcrumbItem("observability-platform", id: "org"),
      BreadcrumbItem("ingest", id: "pipes"),
      BreadcrumbItem("observability-ingest-pipeline-eu-west", id: "leaf"),
    ]
  }

  /// The five crumbs of the `chevron` and `fold` states, with folder icons on the first
  /// three.
  static func clusters(icons: Bool) -> [BreadcrumbItem<BreadcrumbID>] {
    [
      BreadcrumbItem("vale", id: "vale", icon: icons ? .folder : nil),
      BreadcrumbItem("infra", id: "infra", icon: icons ? .folder : nil),
      BreadcrumbItem("k8s", id: "k8s", icon: icons ? .folder : nil),
      BreadcrumbItem("clusters", id: "clusters"),
      BreadcrumbItem("prod-eu", id: "prod-eu"),
    ]
  }

  static func chevron() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb([
        BreadcrumbItem("vale", id: "vale", icon: .folder),
        BreadcrumbItem("infra", id: "infra", icon: .folder),
        BreadcrumbItem("k8s", id: "k8s", icon: .folder),
        BreadcrumbItem("clusters", id: "clusters"),
        BreadcrumbItem(
          "prod-eu", id: "prod-eu", href: "https://console.example.com/clusters/prod-eu"),
      ]).onSelect { _ in }
        .active("clusters")
        .breadcrumbStyle(.chevron)
      Breadcrumb(path).onSelect { _ in }.breadcrumbStyle(.path)
    }
  }

  static func fold() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb(clusters(icons: false)).onSelect { _ in }.max(2).active("k8s")
        .breadcrumbStyle(.path)
      Breadcrumb(clusters(icons: true)).onSelect { _ in }.max(3).open().active("infra")
        .breadcrumbStyle(
          .chevron)
    }
  }

  static func preview() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Breadcrumb(clusters(icons: true)).onSelect { _ in }.active("clusters")
      Breadcrumb(path).onSelect { _ in }.breadcrumbStyle(.path)
      Breadcrumb(clusters(icons: true)).onSelect { _ in }.max(3)
    }
  }
}

/// An app holding a breadcrumb folded by `max`, and the ids the breadcrumb told it of.
private final class BreadcrumbApp: Application {
  var items = BreadcrumbFixtures.clusters(icons: true)
  var selected: [BreadcrumbID] = []
  var active: String? = "clusters"

  var body: some View {
    Breadcrumb(items)
      .max(3)
      .active(active)
      .onSelect { [self] id in
        selected.append(id)
        if case .string(let text) = id {
          active = text
        }
      }
  }

  func apply(_ event: InputEvent) {}
}

/// An app with a breadcrumb whose fold the program may open, over rows that take focus.
private final class FocusApp: Application {
  var open = false
  var max: Int? = 3
  var selected: [BreadcrumbID] = []
  var selection = "alpha"
  var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Breadcrumb(BreadcrumbFixtures.clusters(icons: true))
        .max(max)
        .open(open)
        .onSelect { [self] id in selected.append(id) }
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

/// An app with a breadcrumb the program holds open on a trail only the width folds.
private final class WidthFoldApp: Application {
  var selected: [BreadcrumbID] = []
  var icons = false
  var max: Int?
  var charset = Charset.unicode

  var body: some View {
    Breadcrumb(BreadcrumbFixtures.clusters(icons: icons))
      .max(max)
      .open()
      .onSelect { [self] id in selected.append(id) }
      .environment(\.charset, charset)
  }

  func apply(_ event: InputEvent) {}
}

/// The geometry of a trail drawn in `charset` at `width` columns, as the graph tells it.
private func laidOutGeometry(
  _ model: BreadcrumbModel, width: Int, charset: Charset
) -> LaidOutGeometry {
  let size = BreadcrumbPlan(
    model, state: BreadcrumbState(), width: width, roles: StyleRoles(), charset: charset
  ).size
  return LaidOutGeometry(
    size: size, visible: Rect(column: 0, row: 0, columns: size.columns, rows: size.rows),
    charset: charset)
}

@MainActor
private func makeGraph(for app: BreadcrumbApp, columns: Int = 80) -> ViewGraph {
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

/// The breadcrumb's node of `graph`.
@MainActor
private func breadcrumbIdentity(in graph: ViewGraph) throws -> NodeIdentity {
  try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "breadcrumb" }?.identity)
}

/// What the breadcrumb holds for itself, as the projection reads it.
@MainActor
private func heldState(in graph: ViewGraph) throws -> [String: DescriptionValue] {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "breadcrumb" })
    .viewState
}

/// The `active` prop of the breadcrumb in the frame `graph` emits.
@MainActor
private func emittedActive(in graph: ViewGraph) throws -> String? {
  let node = try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "breadcrumb" })
  guard case .string(let id)? = node.viewDescription?.props["active"] else {
    return nil
  }
  return id
}

/// The keys a state's screen is sent: in the states that show a chevron trail over a path,
/// a Tab takes the focus to the path, so the trail above draws at rest.
private func keys(for id: String) -> [InputEvent] {
  id == "chevron" || id == "preview" ? [press(.tab)] : []
}

/// The page's states by id, drawn from the catalogue's data.
@MainActor
private func state(_ id: String) -> AnyView {
  switch id {
  case "chevron": AnyView(BreadcrumbFixtures.chevron())
  case "fold": AnyView(BreadcrumbFixtures.fold())
  case "long": AnyView(Breadcrumb(BreadcrumbFixtures.long).onSelect { _ in })
  default: AnyView(BreadcrumbFixtures.preview())
  }
}

@MainActor
/// A trail that walks up its path, under another trail.
private final class WalkUpApp: @MainActor Application {
  var path = ["Zoo", "Aviary"]

  var body: some View {
    VStack(spacing: .none) {
      Breadcrumb(["a", "b"].map { BreadcrumbItem($0, value: $0) }).onSelect { _ in }
      Breadcrumb(path.map { BreadcrumbItem($0, value: $0) }).onSelect { place in
        self.path = Array(self.path.prefix { $0 != place }) + [place]
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Breadcrumb kind` {
  @Test(arguments: ["chevron", "fold", "long", "preview"], [80, 40])
  func `every state is the page's wireframe at 80 and at 40 columns`(
    id: String, columns: Int
  ) async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/breadcrumb.md", "\(id)-\(columns)")
    let screen = try await listScreen(
      of: { ListViewApp { state(id) } }, columns: columns, rows: wireframe.rowCount,
      profile: probe, keys: keys(for: id))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(id) \(columns): \(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `a parent cut through wide characters is cut no further than the room asks`()
    async throws
  {
    let items = [
      BreadcrumbItem("日本語日本語", id: "parent"),
      BreadcrumbItem("x", id: "current"),
    ]
    let screen = try await screen(
      of: { Breadcrumb(items) }, columns: 14, rows: 1, profile: probe)
    #expect(screen.textRows == ["日本…本語 › x"])
  }

  // MARK: Forms

  @Test
  func `the ASCII fold is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/breadcrumb.md", "fold-ascii-40")
    let screen = try await screen(
      of: { state("fold") }, columns: 40, rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the fold's labels line up beside an icon, an icon with no glyph and no icon`()
    async throws
  {
    // A folder has a glyph in a Nerd Font alone, and none in Unicode.
    let breadcrumb = Breadcrumb([
      BreadcrumbItem("vale", id: "vale"),
      BreadcrumbItem("infra", id: "infra", icon: .rocket),
      BreadcrumbItem("k8s", id: "k8s", icon: .folder),
      BreadcrumbItem("clusters", id: "clusters"),
      BreadcrumbItem("prod-eu", id: "prod-eu"),
    ]).onSelect { _ in }.max(2).open()
    let picture = try await drawnPicture(
      breadcrumb, columns: 30, rows: 6, profile: .unicode)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      vale › ▐…▌ › prod-eu
             ╭─────────────╮
             │▌ ⇑ infra    │
             │    k8s      │
             │    clusters │
             ╰─────────────╯
      """
    }
  }

  @Test
  func `an icon in the fold's menu takes the accent on the current row`() async throws {
    let breadcrumb = Breadcrumb([
      BreadcrumbItem("vale", id: "vale"),
      BreadcrumbItem("infra", id: "infra", icon: .warning),
      BreadcrumbItem("k8s", id: "k8s", icon: .warning),
      BreadcrumbItem("prod-eu", id: "prod-eu"),
    ]).onSelect { _ in }.max(2).open()
    let screen = try await listScreen(
      of: { ListViewApp { breadcrumb } }, columns: 30, rows: 5)

    // The current row, then one in the icon's own role.
    #expect(styles(of: "⚠", in: screen) == ["fg=accent bg=selection.fill", "fg=warning"])
  }

  @Test
  func `without colour the active crumb is reverse video and a link keeps its underline`()
    async throws
  {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/breadcrumb.md", "chevron-nocolor-40")
    let screen = try await listScreen(
      of: { ListViewApp { state("chevron") } }, columns: 40, rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .none), keys: keys(for: "chevron"))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  // MARK: Keys

  @Test
  func `Left and Right walk the parents and the fold, and Enter presses them`() throws {
    let app = BreadcrumbApp()
    let graph = makeGraph(for: app)
    func send(_ code: KeyCode) -> EventDisposition {
      Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
    }
    _ = send(.tab)

    // vale > [...] > clusters > prod-eu, `clusters` active: the first stop.
    #expect(send(.right) == .ignored)
    #expect(send(.enter) == .handled)
    #expect(app.selected == ["clusters"])
    #expect(send(.left) == .handled)
    #expect(try heldState(in: graph) == ["cursor": .name("fold")])
    #expect(send(.character("h")) == .handled)
    #expect(send(.left) == .ignored)
    #expect(send(.character(" ")) == .handled)
    #expect(app.selected == ["clusters", "vale"])
    #expect(send(.character("l")) == .handled)
    #expect(send(.enter) == .handled)
    #expect(try heldState(in: graph)["open"] == .bool(true))
    #expect(send(.down) == .handled)
    #expect(send(.character(" ")) == .handled)
    #expect(app.selected == ["clusters", "vale", "k8s"])
    #expect(try heldState(in: graph) == ["cursor": .name("fold")])
  }

  @Test
  func `without an active crumb the keys start on the nearest parent`() {
    let app = BreadcrumbApp()
    app.active = nil
    let graph = makeGraph(for: app)
    for code in [KeyCode.tab, .enter] {
      _ = Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
    }

    #expect(app.selected == ["clusters"])
  }

  @Test
  func `a click on a parent leaves the keys on it`() throws {
    let app = BreadcrumbApp()
    let graph = makeGraph(for: app)
    _ = Step.run(
      app, graph: graph, event: click(column: 1, row: 0), isolation: MainActor.shared)
    app.active = nil
    graph.update()

    let vale = BreadcrumbID.string("vale").descriptionValue
    #expect(try heldState(in: graph) == ["cursor": vale])
  }

  @Test
  func `only a trail with a parent takes focus`() {
    #expect(control(BreadcrumbFixtures.path).takesFocus)
    #expect(!control([BreadcrumbItem("work", id: "work")]).takesFocus)
  }

  @Test
  func `a trail with one crumb to press declares no arrow`() {
    let crumbs = control([
      BreadcrumbItem("work", id: "work"), BreadcrumbItem("src", id: "src"),
    ])

    #expect(
      crumbs.declaredKeys.map(\.key) == [
        KeyPattern(.enter), KeyPattern(.character(" ")),
      ])
  }

  @Test
  func `a closed fold declares the trail's keys and an open one the menu's`() {
    let closed = control(BreadcrumbFixtures.clusters(icons: true)).max(3)
    var open = closed.open()
    open.laidOut = laidOutGeometry(
      BreadcrumbModel(items: open.items, variant: nil, max: 3, isOpen: true, active: nil),
      width: 80, charset: .unicode)

    #expect(
      closed.declaredKeys.map(\.key) == [
        KeyPattern(.left), KeyPattern(.character("h")), KeyPattern(.enter),
        KeyPattern(.character(" ")),
      ])
    #expect(
      open.declaredKeys.map(\.key) == [
        KeyPattern(.up), KeyPattern(.down), KeyPattern(.escape), KeyPattern(.enter),
        KeyPattern(.character(" ")),
      ])
    #expect(open.declaredKeys.first?.event == BreadcrumbEvent.move(.previous).described)
    #expect(open.declaredKeys.last?.event == BreadcrumbEvent.select("infra").described)
  }

  @Test
  func `the keys and the described events of an open fold end in equal states`() throws {
    let byKey = BreadcrumbApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = BreadcrumbApp()
    let eventGraph = makeGraph(for: byEvent)
    let node = try breadcrumbIdentity(in: eventGraph)

    // The chip of `vale › ▐…▌ › clusters › prod-eu` is at 7 to 9.
    Step.run(
      byKey, graph: keyGraph, event: click(column: 8, row: 0), isolation: MainActor.shared
    )
    try Step.deliver(
      BreadcrumbEvent.toggle(open: true).described, to: node, graph: eventGraph,
      isolation: MainActor.shared)
    #expect(
      try heldState(in: keyGraph)["cursor"]
        == BreadcrumbID.string("infra").descriptionValue)
    #expect(try heldState(in: keyGraph) == heldState(in: eventGraph))

    Step.run(byKey, graph: keyGraph, event: press(.down), isolation: MainActor.shared)
    try Step.deliver(
      BreadcrumbEvent.move(.next).described, to: node, graph: eventGraph,
      isolation: MainActor.shared)
    #expect(
      try heldState(in: keyGraph)["cursor"] == BreadcrumbID.string("k8s").descriptionValue
    )
    #expect(try heldState(in: keyGraph) == heldState(in: eventGraph))

    Step.run(byKey, graph: keyGraph, event: press(.enter), isolation: MainActor.shared)
    try Step.deliver(
      BreadcrumbEvent.select("k8s").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)

    #expect(byKey.selected == ["k8s"])
    #expect(byKey.selected == byEvent.selected)
    #expect(byKey.active == byEvent.active)
    #expect(try emittedActive(in: keyGraph) == byKey.active)
    #expect(try emittedActive(in: eventGraph) == byEvent.active)
    #expect(try heldState(in: keyGraph) == ["cursor": .name("fold")])
    #expect(try heldState(in: keyGraph) == heldState(in: eventGraph))
  }

  @Test
  func `Esc closes the open fold and tells the program nothing`() throws {
    let app = BreadcrumbApp()
    let graph = makeGraph(for: app)
    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    #expect(try heldState(in: graph)["open"] == .bool(true))

    Step.run(app, graph: graph, event: press(.escape), isolation: MainActor.shared)

    #expect(try heldState(in: graph) == ["cursor": .name("fold")])
    #expect(app.selected.isEmpty)
  }

  @Test
  func `an open fold takes every key from the focused list under it until it closes`()
    throws
  {
    let app = FocusApp()
    app.open = true
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    app.open = false
    graph.update()
    _ = send(press(.tab))
    let list = try #require(graph.focusedIdentity)
    _ = send(press(.down))
    #expect(app.selection == "beta")

    app.open = true
    graph.update()
    let before = try heldState(in: graph)
    _ = send(press(.down))
    let moved = try heldState(in: graph)
    let tab = send(press(.tab))
    let unrelated = send(.key(Key(code: .character("q"))))

    #expect(app.selection == "beta")
    #expect(moved != before)
    #expect(tab == .handled)
    #expect(unrelated == .handled)
    #expect(app.applied.isEmpty)

    _ = send(press(.enter))
    #expect(app.selected.count == 1)
    #expect(graph.focusedIdentity == list)
    graph.update()
    _ = send(press(.down))
    #expect(app.selection == "gamma")

    _ = send(press(.escape))
    graph.update()
    #expect(graph.focusedIdentity == list)
    _ = send(press(.up))
    #expect(app.selection == "beta")
  }

  // MARK: Pointer

  @Test
  func `a click on a parent crumb selects it, as the described event does`() throws {
    let byClick = BreadcrumbApp()
    let clickGraph = makeGraph(for: byClick)
    let byEvent = BreadcrumbApp()
    let eventGraph = makeGraph(for: byEvent)
    let node = try breadcrumbIdentity(in: eventGraph)

    // `clusters` has its cells at 13 to 20 of the folded trail.
    let disposition = Step.run(
      byClick, graph: clickGraph, event: click(column: 15, row: 0),
      isolation: MainActor.shared)
    try Step.deliver(
      BreadcrumbEvent.select("clusters").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)

    #expect(disposition == .handled)
    #expect(byClick.selected == ["clusters"])
    #expect(byClick.selected == byEvent.selected)
  }

  @Test
  func `a click on a row of the open fold selects it and closes the fold`() throws {
    let app = BreadcrumbApp()
    let graph = makeGraph(for: app)

    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    // The menu holds `infra` at row 2 and `k8s` at row 3.
    Step.run(
      app, graph: graph, event: motion(column: 10, row: 3), isolation: MainActor.shared)
    #expect(
      try heldState(in: graph)["cursor"] == BreadcrumbID.string("k8s").descriptionValue)
    Step.run(
      app, graph: graph, event: click(column: 10, row: 3), isolation: MainActor.shared)

    #expect(app.selected == ["k8s"])
    #expect(try emittedActive(in: graph) == "k8s")
    #expect(try heldState(in: graph) == ["cursor": .name("fold")])
  }

  @Test
  func
    `a double press on a row that closes the fold acts once and the view beneath hears nothing`()
  {
    let app = BreadcrumbApp()
    let probe = PressProbe()
    // The open fold holds `k8s` at row 3; the probe lies beneath it.
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          probe.view(from: 3)
          app.body
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    doublePress(app, in: graph, column: 10, row: 3, at: .seconds(10))

    #expect(app.selected == ["k8s"])
    #expect(probe.heard == 0)
  }

  @Test
  func `a click on the current crumb, and one outside the open fold, select nothing`()
    throws
  {
    let app = BreadcrumbApp()
    let graph = makeGraph(for: app)

    let current = Step.run(
      app, graph: graph, event: click(column: 27, row: 0), isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: click(column: 8, row: 0), isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: click(column: 70, row: 6), isolation: MainActor.shared)

    #expect(current == .handled)
    #expect(app.selected.isEmpty)
    #expect(try heldState(in: graph) == ["cursor": .name("fold")])
  }

  @Test
  func `a click on the fold of a path opens nothing`() throws {
    let graph = ViewGraph(
      root: {
        Breadcrumb(BreadcrumbFixtures.clusters(icons: false)).max(2).breadcrumbStyle(
          .path)
      },
      size: TerminalSize(columns: 80, rows: 4))
    graph.layoutIfNeeded()

    #expect(try heldState(in: graph).isEmpty)
    let bar = control(BreadcrumbFixtures.clusters(icons: false)).max(2).holding(
      \.breadcrumbStyle, .path)
    let pointer = PointerEvent(
      kind: .press(.left), position: TerminalPosition(column: 7, row: 0),
      size: TerminalSize(columns: 80, rows: 1), charset: .unicode)
    #expect(bar.describedEvent(for: pointer) == nil)
  }

  @Test
  func `a modified press on a link crumb is left to the terminal, a plain one selects`() {
    let bar = control([
      BreadcrumbItem("vale", id: "vale", href: "https://console.example.com"),
      BreadcrumbItem("infra", id: "infra"),
      BreadcrumbItem("prod-eu", id: "prod-eu"),
    ])
    func press(modifiers: Modifiers, column: Int) -> DescribedEvent? {
      bar.describedEvent(
        for: PointerEvent(
          kind: .press(.left), position: TerminalPosition(column: column, row: 0),
          size: TerminalSize(columns: 80, rows: 1), modifiers: modifiers,
          charset: .unicode))
    }

    #expect(press(modifiers: [], column: 2) == BreadcrumbEvent.select("vale").described)
    #expect(press(modifiers: .control, column: 2) == nil)
    #expect(press(modifiers: .shift, column: 2) == nil)
    // A crumb without a link takes the modified press like the plain one.
    #expect(
      press(modifiers: .control, column: 10) == BreadcrumbEvent.select("infra").described)
    // Caps lock is no modifier.
    #expect(
      press(modifiers: .capsLock, column: 2) == BreadcrumbEvent.select("vale").described)
  }

  @Test
  func `the keys of a fold a person opened walk the crumbs its width folded`() {
    let model = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: false)).items, variant: nil,
      max: nil,
      isOpen: nil,
      active: nil)
    let opened = model.applying(
      .toggle(open: true, folded: ["infra"]), to: BreadcrumbState())
    var state = opened.state

    state = model.applying(.move(.next), to: state).state
    #expect(state.cursor == "infra")
    #expect(model.applying(.point("k8s"), to: state).isHandled == false)
    #expect(model.domain(state).map { model.items[$0].id } == ["infra"])
    // An event that names no crumbs holds the crumbs `max` folds, here none, so it opens
    // nothing.
    #expect(model.applying(.toggle(open: true), to: BreadcrumbState()).isHandled == false)
    var folding = model
    folding.max = 3
    let program = folding.applying(.toggle(open: true), to: BreadcrumbState()).state
    #expect(folding.domain(program).count == 2)
  }

  @Test
  func `a fold the program opens where nothing is folded takes no key and no click`()
    throws
  {
    let app = FocusApp()
    app.open = true
    app.max = nil
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 80, rows: 12))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let model = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: true)).items, variant: nil,
      max: nil,
      isOpen: true,
      active: nil)
    let bar = control(BreadcrumbFixtures.clusters(icons: true)).open()
    let pointer = PointerEvent(
      kind: .press(.left), position: TerminalPosition(column: 70, row: 0),
      size: TerminalSize(columns: 80, rows: 1), charset: .unicode)

    _ = send(press(.tab))
    _ = send(press(.down))
    let unrelated = send(.key(Key(code: .character("q"))))

    #expect(model.isFoldOpen(BreadcrumbState()) == false)
    #expect(!bar.keyBindings.map(\.key).contains(KeyPattern(.down)))
    #expect(bar.describedEvent(for: pointer) == nil)
    #expect(app.selection == "beta")
    #expect(unrelated == .ignored)
    #expect(app.applied.count == 1)
  }

  @Test
  func `Esc closes a fold the program holds open, and the keys go back to the app`()
    throws
  {
    let app = FocusApp()
    app.open = true
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let swallowed = send(.key(Key(code: .character("q"))))
    let escape = send(press(.escape))
    graph.update()
    _ = send(.key(Key(code: .character("q"))))

    #expect(swallowed == .handled)
    #expect(escape == .handled)
    #expect(app.applied.count == 1)
    #expect(try heldState(in: graph)["open"] == nil)

    app.open = false
    graph.update()
    app.open = true
    graph.update()
    let reopened = send(.key(Key(code: .character("q"))))
    #expect(reopened == .handled)
    #expect(app.applied.count == 1)
  }

  @Test
  func `a program's open on a trail the width folds walks the crumbs drawn in the ring`()
    throws
  {
    let app = WidthFoldApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 25, rows: 12))
    func send(_ event: InputEvent) -> EventDisposition {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let model = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: false)).items, variant: nil,
      max: nil,
      isOpen: true, active: nil)
    let plan = BreadcrumbPlan(
      model, state: BreadcrumbState(), width: 25, roles: StyleRoles(), charset: .unicode)
    let bar = control(BreadcrumbFixtures.clusters(icons: false)).open()

    // Before the first layout the fold declares no menu key rather than guess a width.
    #expect(!bar.keyBindings.map(\.key).contains(KeyPattern(.down)))
    graph.layoutIfNeeded()
    #expect(plan.folded == 1..<4)

    // The menu draws `infra`, `k8s` and `clusters`; the keys walk the three, though
    // `max` folds none.
    var cursors: [DescriptionValue?] = []
    for _ in 0..<2 {
      #expect(send(press(.down)) == .handled)
      cursors.append(try heldState(in: graph)["cursor"])
    }
    #expect(
      cursors == ["k8s", "clusters"].map { BreadcrumbID.string($0).descriptionValue })
    #expect(send(press(.enter)) == .handled)
    #expect(app.selected == ["clusters"])
  }

  @Test(arguments: [(Charset.unicode, Charset.ascii), (.ascii, .unicode)])
  func `a change of charset alone folds an open trail as a new one is folded`(
    from: Charset, to: Charset
  ) {
    // The widths about the whole trail's, where one charset folds and the other may not.
    for (icons, width) in [true, false].flatMap({ icons in (25...50).map { (icons, $0) } }
    ) {
      let size = TerminalSize(columns: width, rows: 12)
      let app = WidthFoldApp()
      app.icons = icons
      app.charset = from
      let graph = ViewGraph(root: { app.body }, size: size)
      graph.layoutIfNeeded()

      app.charset = to
      graph.update()
      graph.layoutIfNeeded()

      let fresh = ViewGraph(root: { app.body }, size: size)
      fresh.layoutIfNeeded()
      #expect(
        drawnRows(graph, columns: width) == drawnRows(fresh, columns: width),
        "at \(width) columns, icons \(icons)")
    }
  }

  @Test
  func `the crumbs the keys walk are the crumbs drawn in the ring at every width`() {
    for charset in Charset.allCases {
      for icons in [true, false] {
        for max in [nil, 3] {
          expectKeysWalkTheRing(charset: charset, icons: icons, max: max)
        }
      }
    }
  }

  /// At each width from the whole trail down to six columns, the keys of a fold the program
  /// holds open walk the crumbs the plan draws in the ring.
  private func expectKeysWalkTheRing(charset: Charset, icons: Bool, max: Int?) {
    let items = control(BreadcrumbFixtures.clusters(icons: icons)).items
    let model = BreadcrumbModel(
      items: items, variant: nil, max: max, isOpen: true, active: nil)
    let full = BreadcrumbPlan(
      model, state: BreadcrumbState(), width: nil, roles: StyleRoles(), charset: charset
    ).size.columns
    var folding = 0
    for width in stride(from: full, through: 6, by: -1) {
      let plan = BreadcrumbPlan(
        model, state: BreadcrumbState(), width: width, roles: StyleRoles(),
        charset: charset)
      guard plan.isOpen else {
        continue
      }
      folding += 1
      let ring = Array(plan.folded)
      // The first crumb of the ring, its last, and no crumb beyond it: the cursor stops.
      for downs in [0, ring.count - 1, ring.count + 1] {
        let app = WidthFoldApp()
        app.icons = icons
        app.max = max
        app.charset = charset
        let graph = ViewGraph(
          root: { app.body }, size: TerminalSize(columns: width, rows: 12))
        graph.layoutIfNeeded()
        for _ in 0..<downs {
          #expect(
            Step.run(
              app, graph: graph, event: press(.down), isolation: MainActor.shared)
              == .handled,
            "down at \(width) in \(charset), icons \(icons), max \(String(describing: max))"
          )
        }
        _ = Step.run(
          app, graph: graph, event: press(.enter), isolation: MainActor.shared)
        let walked = ring[Swift.min(downs, ring.count - 1)]
        #expect(
          app.selected == [items[walked].id],
          "\(downs) downs at \(width) columns in \(charset), icons \(icons), max \(String(describing: max))"
        )
      }
    }
    #expect(folding > 0)
  }

  @Test
  func `the program's open wins again once it differs from the one a person closed`() {
    let open = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: false)).items, variant: nil,
      max: 3,
      isOpen: true,
      active: nil)
    var closed = open
    closed.isOpen = false
    let size = laidOutGeometry(open, width: 80, charset: .unicode)
    let state = open.applying(.toggle(open: false), to: BreadcrumbState(), laidOut: size)
      .state
    #expect(!open.isFoldOpen(state, laidOut: size))

    // The program closes the fold, and then opens it again: the person's close is gone.
    let reconciled = closed.reconciled(state)
    #expect(reconciled == BreadcrumbState())
    #expect(open.isFoldOpen(open.reconciled(reconciled), laidOut: size))
  }

  @Test
  func `a click on the fold chip of an ASCII trail opens the fold`() throws {
    let app = BreadcrumbApp()
    let graph = ViewGraph(
      root: { app.body.environment(\.charset, .ascii) },
      size: TerminalSize(columns: 40, rows: 7))
    graph.layoutIfNeeded()

    // The ASCII trail is `[D] vale > [...] > clusters > prod-eu`, the chip at c11 to c15;
    // the Unicode trail is narrower, and puts another crumb at c13.
    Step.run(
      app, graph: graph, event: click(column: 13, row: 0), isolation: MainActor.shared)

    #expect(app.selected.isEmpty)
    #expect(try heldState(in: graph)["open"] == .bool(true))
  }

  // MARK: State

  @Test
  func `a held cursor on a crumb the fold does not hold starts over`() {
    let bar = control(BreadcrumbFixtures.clusters(icons: true)).max(3)
    let folded: [BreadcrumbID] = ["infra", "k8s"]
    var gone = BreadcrumbState(
      hasOpened: true, isOpen: true, cursor: "prod-eu", folded: folded)
    var kept = BreadcrumbState(
      hasOpened: true, isOpen: true, cursor: "k8s", folded: folded)

    bar.reconcile(&gone, isFocused: false)
    bar.reconcile(&kept, isFocused: false)

    #expect(gone.cursor == nil)
    #expect(gone.isOpen)
    #expect(kept.cursor == "k8s")
  }

  @Test
  func `the cursor starts on the active crumb when it is folded, else on the first`() {
    let model = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: true)).items, variant: nil,
      max: 3, isOpen: true,
      active: "k8s")
    var plain = model
    plain.active = "prod-eu"

    let size = laidOutGeometry(model, width: 80, charset: .unicode)
    #expect(model.cursorID(state: BreadcrumbState(), laidOut: size) == "k8s")
    #expect(plain.cursorID(state: BreadcrumbState(), laidOut: size) == "infra")
  }

  // MARK: Layout

  @Test
  func `a trail too narrow folds its middle crumbs before it cuts any label`() {
    let model = BreadcrumbModel(
      items: control(BreadcrumbFixtures.clusters(icons: false)).items, variant: nil,
      max: nil,
      isOpen: nil,
      active: nil)
    let plan = BreadcrumbPlan(
      model, state: BreadcrumbState(), width: 25, roles: StyleRoles(), charset: .unicode)

    #expect(plan.folded == 1..<4)
    #expect(plan.size.columns <= 25)
    #expect(plan.entries.map { $0.parts.map(\.text).joined() }.last == "prod-eu")
  }
}

@MainActor
@Suite
struct `Breadcrumb in a scroll view` {
  @Test
  func `an open menu in a scroll view shows whole`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        ScrollView {
          Breadcrumb(BreadcrumbFixtures.clusters(icons: false)).onSelect { _ in }.max(3)
            .open().active(
              "infra")
        }
        .frame(height: 1)
        ForEach(0..<7, id: \.self) { _ in Text(String(repeating: ".", count: 50)) }
      }, columns: 50, rows: 8)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
      vale › ▐…▌ › clusters › prod-eu
      .......╭────────╮.................................
      .......│▌ infra │.................................
      .......│  k8s   │.................................
      .......╰────────╯.................................
      ..................................................
      ..................................................
      ..................................................
      """
    }
  }
}

/// A place of a trail whose values are not the ids they are sent as.
private struct Room: Hashable {
  let number: Int
}

@MainActor
private final class RoomsApp: @MainActor Application {
  var chosen: [Room] = []

  var body: some View {
    Breadcrumb([
      BreadcrumbItem("cage", value: Room(number: 1)),
      BreadcrumbItem("cage", value: Room(number: 2)),
      BreadcrumbItem("perch", value: Room(number: 3)),
    ])
    .onSelect { self.chosen.append($0) }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `A breadcrumb of values` {
  @Test
  func `a crumb reports its own value, though another has its label`() {
    let app = RoomsApp()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()
    func press(_ code: KeyCode) {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    }

    press(.tab)
    press(.enter)
    press(.left)
    press(.enter)

    #expect(app.chosen == [Room(number: 2), Room(number: 1)])
  }

  @Test
  func `walking up to the first crumb keeps focus until the reader moves on`() throws {
    let app = WalkUpApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 2))
    graph.layoutIfNeeded()
    func send(_ code: KeyCode) -> EventDisposition {
      let disposition = Step.run(
        app, graph: graph, event: press(code), isolation: MainActor.shared)
      graph.update()
      return disposition
    }
    let other = graph.focusedIdentity
    _ = send(.tab)
    let trail = graph.focusedIdentity
    #expect(trail != other)

    #expect(send(.enter) == .handled)

    #expect(app.path == ["Zoo"])
    #expect(graph.focusedIdentity == trail)
    func zooStyle() -> Style {
      var buffer = Buffer(size: TerminalSize(columns: 40, rows: 2))
      var cursor: TerminalPosition?
      withUnsafeMutablePointer(to: &buffer) { buffer in
        withUnsafeMutablePointer(to: &cursor) { cursor in
          graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
        }
      }
      return buffer[1, 0].style
    }
    let focused = zooStyle()
    for code in [KeyCode.enter, .character(" "), .left, .right] {
      #expect(send(code) == .ignored)
    }
    _ = send(.tab)
    #expect(graph.focusedIdentity == other)
    #expect(zooStyle() != focused)
    _ = send(.tab)
    #expect(graph.focusedIdentity == other)
  }
}
