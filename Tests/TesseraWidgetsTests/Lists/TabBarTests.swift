import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Looks) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

private enum BarFixtures {
  /// The deploys group of the bar sections, with its four sub-items.
  static var deploys: Choice<String> {
    Text("Deploys").tag("deploys").menu {
      Text("Production").tag("production").hint("Live in each region").icon(.rocket)
      Text("History").tag("history").hint("Full history, undos").icon(.history)
      Text("Previews").tag("previews").count(12).icon(.eye)
      Text("Hooks").tag("hooks").hint("Smoke tests before a push").icon(.bolt)
    }
  }

  static var filledItems: [Choice<String>] {
    [
      Text("Overview").tag("overview").icon(.eye),
      deploys,
      Text("Usage").tag("usage").count("new"),
      Text("Issues").tag("issues").count(3),
    ]
  }

  static var underlinedItems: [Choice<String>] {
    [
      Text("Overview").tag("overview").icon(.eye),
      deploys,
      Text("Usage").tag("usage"),
      Text("Issues").tag("issues").icon(.warning).count(3),
      Text("Settings").tag("settings").icon(.run),
    ]
  }

  /// The sections of the preview: a group of two sub-items, a count, and an icon.
  static func previewItems(icons: Bool) -> [Choice<String>] {
    [
      Text("Overview").tag("overview").icon(.eye),
      Text("Deploys").tag("deploys").menu {
        Text("Production").tag("production").hint("Live in each region").icon(.rocket)
        Text("History").tag("history").hint("Full history, undos").icon(.history)
      },
      Text("Usage").tag("usage").count("new"),
      icons
        ? Text("Issues").tag("issues").icon(.warning).count(3) : filledItems[3],
    ]
  }

  static func filled(active: String, open: String?) -> some View {
    TabBar(selection: active) {
      for option in filledItems {
        option
      }
    }
    .keys(.digits).open(open).tabBarStyle(.filled)
  }

  static func underlined() -> some View {
    TabBar(selection: "production") {
      for option in underlinedItems {
        option
      }
    }
    .keys(.digits).open("deploys").tabBarStyle(.underlined)
  }

  @ViewBuilder
  static func preview() -> some View {
    TabBar(selection: "usage") {
      for option in previewItems(icons: false) {
        option
      }
    }
    .keys(.digits)
    TabBar(selection: "production") {
      for option in previewItems(icons: true) {
        option
      }
    }
    .keys(.digits).tabBarStyle(.underlined)
  }
}

/// An app holding a bar whose active item it owns, and the ids the bar told it of.
private final class BarApp: Application {
  var active: String? = "production"
  var open: String? = "deploys"
  var style = TabBarStyle.filled
  var selected: [String] = []

  var body: some View {
    TabBar(selection: active) {
      for option in BarFixtures.filledItems {
        option
      }
    }
    .keys(.digits)
    .open(open)
    .onSelect { [self] id in
      selected.append(id)
      active = id
      open = nil
    }
    .tabBarStyle(style)
  }

  func apply(_ event: InputEvent) {}
}

/// What an app's bar changed: the active item and what was selected.
private struct BarModelOfApp: Equatable {
  var active: String?
  var open: String?
  var selected: [String]

  init(_ app: BarApp) {
    active = app.active
    open = app.open
    selected = app.selected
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

/// The digit key `number`.
private func digit(_ number: Int) -> InputEvent {
  press(.character(Character(String(number))))
}

private func click(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

private func motion(column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

/// The bar's node of `graph`.
@MainActor
private func barIdentity(in graph: ViewGraph) throws -> NodeIdentity {
  try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "nav" }?.identity)
}

/// The `active` prop of the bar in the frame `graph` emits.
@MainActor
private func emittedActive(in graph: ViewGraph) throws -> String? {
  let node = try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "nav" })
  guard case .string(let id)? = node.viewDescription?.props["active"] else {
    return nil
  }
  return id
}

/// What the bar holds for itself, as the projection reads it.
@MainActor
private func heldState(in graph: ViewGraph) throws -> [String: DescriptionValue] {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "nav" })
    .viewState
}

/// The page's states by id, drawn from the catalogue's data.
@MainActor
private func state(_ id: String) -> AnyView {
  switch id {
  case "filled": AnyView(BarFixtures.filled(active: "production", open: "deploys"))
  case "filled-step-1": AnyView(BarFixtures.filled(active: "usage", open: nil))
  case "underlined": AnyView(BarFixtures.underlined())
  default: AnyView(VStack(alignment: .leading, spacing: 1) { BarFixtures.preview() })
  }
}

@MainActor
@Suite
struct `A tab bar with icons and menus` {
  @Test(
    arguments: ["filled", "filled-step-1", "underlined", "preview"], [80, 40])
  func `every state is the page's wireframe at 80 and at 40 columns`(
    id: String, columns: Int
  ) async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/tab-bar.md", "\(id)-\(columns)")
    let screen = try await screen(
      of: { state(id) }, columns: columns, rows: wireframe.rowCount, profile: probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(id) \(columns): \(difference.map { "\($0)" } ?? "")")
  }

  // MARK: Forms

  @Test(arguments: ["filled", "underlined"])
  func `the ASCII forms are the page's wireframes`(id: String) async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/tab-bar.md", "\(id)-ascii-40")
    let screen = try await screen(
      of: { state(id) }, columns: 40, rows: wireframe.rowCount,
      profile: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe))
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(id): \(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the active entry keeps its caps and turns reverse under NO_COLOR`() async throws {
    let picture = try await drawnPicture(
      state("filled-step-1"), columns: 40, rows: 1, profile: .noColor)

    #expect(picture.rows[0] == " ◉ Overview ▐Usage new▌ More 2 ˅")
    #expect(picture.styles.contains("reverse"))
  }

  @Test
  func `the active underlined entry keeps its bold and its underline under NO_COLOR`()
    async throws
  {
    let picture = try await drawnPicture(
      state("underlined"), columns: 40, rows: 2, profile: .noColor)

    #expect(picture.rows[1].contains("━━━━━━━━━━━"))
    #expect(picture.styles.contains("bold"))
  }

  @Test
  func `the neutral raised entry is the alternative look`() async throws {
    var looks = KindLooks()
    looks.tabBarChip = .neutralRaised
    let drawn = try await drawnPicture(state("filled-step-1"), columns: 40, rows: 1)
    let raised = try await drawnPicture(
      AnyView(state("filled-step-1").environment(\.kindLooks, looks)), columns: 40,
      rows: 1
    )

    #expect(raised.rows == drawn.rows)
    #expect(raised.styles != drawn.styles)
  }

  // MARK: Keys

  @Test
  func `a closed bar lists its digits and an open group the menu's keys`() {
    let items = BarFixtures.filledItems
    let closed = tabBarControl(items, selection: "usage").declaredKeys
    let open = tabBarControl(items, selection: "usage", open: "deploys").declaredKeys

    #expect(closed.map(\.key) == ["1", "2", "3", "4"].map { KeyPattern(.character($0)) })
    #expect(closed.allSatisfy { $0.label == "section" && $0.isListed })
    #expect(
      open.filter(\.isListed).map(\.key) == [
        KeyPattern(.up), KeyPattern(.down), KeyPattern(.escape), KeyPattern(.enter),
      ])
  }

  @Test
  func `a bar of one item that is no group declares no digit`() {
    let lone = tabBarControl(
      [Text("Overview").tag("overview")], selection: "overview")
    let group = tabBarControl([BarFixtures.deploys], selection: "production")

    #expect(lone.declaredKeys.isEmpty)
    #expect(
      group.declaredKeys.filter(\.isListed).map(\.key) == [KeyPattern(.character("1"))])
  }

  @Test
  func `an inert bar with its group open holds no key and asks for no pointer`() {
    var quits = 0
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          BarFixtures.filled(active: "production", open: "deploys").inert()
        }
        .keyBinding("q", label: "quit") { quits += 1 }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())
    #expect(entries.map(\.label) == ["quit"])
    #expect(graph.pointerInterest.isEmpty)
    _ = graph.dispatch(press(.character("q")))
    #expect(quits == 1)
  }

  @Test
  func `a digit past the bar's items stays the program's, which the legend lists`() {
    var sevens = 0
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          TabBar(selection: "overview") {
            for option in Array(BarFixtures.filledItems.prefix(2)) {
              option
            }
          }
          .keys(.digits).onSelect { _ in }
        }
        .keyBinding("7", label: "seven") { sevens += 1 }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())
    #expect(entries.map(\.label) == ["section", "seven"])
    _ = graph.dispatch(digit(7))

    #expect(sevens == 1)
  }

  @Test
  func
    `on a screen of two bars the second's items past the first's count take later digits`()
  {
    var chosen: [String] = []
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          TabBar(selection: "overview") {
            for option in Array(BarFixtures.filledItems.prefix(2)) {
              option
            }
          }
          .keys(.digits).onSelect { _ in }
          .onSelect { chosen.append("first " + $0) }
          TabBar(selection: "overview") {
            for option in BarFixtures.underlinedItems {
              option
            }
          }
          .keys(.digits)
          .onSelect { chosen.append("second " + $0) }
          .tabBarStyle(.underlined)
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())
    #expect(
      entries.map(\.keys) == [
        ["1", "2"].map { KeyPattern(.character($0)) },
        ["3", "4", "5"].map { KeyPattern(.character($0)) },
      ])
    for number in [2, 3, 5] {
      _ = graph.dispatch(digit(number))
    }

    #expect(chosen == ["first deploys", "second usage", "second settings"])
  }

  @Test
  func `an item's digit selects it, a hidden item's too`() {
    let app = BarApp()
    app.open = nil
    app.active = "overview"
    // At 24 columns the bar draws only Overview and `More 3`.
    let graph = makeGraph(for: app, columns: 24)

    Step.run(app, graph: graph, event: digit(3), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: digit(4), isolation: MainActor.shared)

    #expect(app.selected == ["usage", "issues"])
  }

  @Test
  func `the digit of a group that is not active selects the group`() {
    let app = BarApp()
    app.open = nil
    app.active = "overview"
    let graph = makeGraph(for: app)

    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)

    #expect(app.selected == ["deploys"])
  }

  @Test
  func `the active group's digit opens its menu and closes it again`() throws {
    let app = BarApp()
    app.open = nil
    let graph = makeGraph(for: app)

    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)
    #expect(try heldState(in: graph)["open"] == .string("deploys"))
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)

    #expect(try heldState(in: graph)["open"] == nil)
    #expect(app.selected.isEmpty)
  }

  @Test
  func `the active item's digit is taken and does nothing when it is no group`() throws {
    let app = BarApp()
    app.open = nil
    app.active = "usage"
    let graph = makeGraph(for: app)

    let result = Step.run(app, graph: graph, event: digit(3), isolation: MainActor.shared)

    #expect(result == .handled)
    #expect(app.selected.isEmpty)
    #expect(try heldState(in: graph).isEmpty)
  }

  @Test
  func `an open group's cursor starts on the active sub-item and stops at the ends`()
    throws
  {
    let app = BarApp()
    app.open = nil
    app.active = "history"
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)
    #expect(try heldState(in: graph)["cursor"] == .string("history"))

    var cursors: [DescriptionValue?] = []
    for code in [KeyCode.up, .up, .down, .down, .down, .down] {
      Step.run(app, graph: graph, event: press(code), isolation: MainActor.shared)
      cursors.append(try heldState(in: graph)["cursor"])
    }

    #expect(
      cursors
        == [
          "production", "production", "history", "previews", "hooks", "hooks",
        ].map { .string($0) })
  }

  @Test
  func `Enter on an open group chooses the row and closes the group`() throws {
    let app = BarApp()
    app.open = nil
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)

    Step.run(app, graph: graph, event: press(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: press(.enter), isolation: MainActor.shared)

    #expect(app.selected == ["history"])
    #expect(try heldState(in: graph)["open"] == nil)
  }

  @Test
  func `Esc and a click outside close an open group and choose nothing`() throws {
    let app = BarApp()
    app.open = nil
    let graph = makeGraph(for: app)

    var open: [DescriptionValue?] = []
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)
    open.append(try heldState(in: graph)["open"])
    Step.run(app, graph: graph, event: press(.escape), isolation: MainActor.shared)
    open.append(try heldState(in: graph)["open"])
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)
    open.append(try heldState(in: graph)["open"])
    Step.run(
      app, graph: graph, event: click(column: 70, row: 8), isolation: MainActor.shared)
    open.append(try heldState(in: graph)["open"])

    #expect(open == [.string("deploys"), nil, .string("deploys"), nil])
    #expect(app.selected.isEmpty)
  }

  @Test
  func `an open group takes every other key, a letter or another digit`() throws {
    let app = BarApp()
    app.open = nil
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: digit(2), isolation: MainActor.shared)

    let letter = Step.run(
      app, graph: graph, event: press(.character("q")), isolation: MainActor.shared)
    let other = Step.run(app, graph: graph, event: digit(3), isolation: MainActor.shared)

    #expect(letter == .handled)
    #expect(other == .handled)
    #expect(app.selected.isEmpty)
    #expect(try heldState(in: graph)["open"] == .string("deploys"))
  }

  @Test
  func `a bar takes no focus`() {
    #expect(tabBarControl(BarFixtures.filledItems, selection: nil).isFocusable == false)
  }

  // MARK: Pointer

  @Test
  func `a click on an item selects it, by pointer and by described event alike`() throws {
    let byClick = BarApp()
    byClick.open = nil
    let clickGraph = makeGraph(for: byClick)
    let byEvent = BarApp()
    byEvent.open = nil
    let eventGraph = makeGraph(for: byEvent)
    let node = try barIdentity(in: eventGraph)

    // `Usage` has its cells at 23 to 33 of the closed bar.
    let disposition = Step.run(
      byClick, graph: clickGraph, event: click(column: 26, row: 0),
      isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.select("usage").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)

    #expect(disposition == .handled)
    #expect(byClick.selected == ["usage"])
    #expect(BarModelOfApp(byClick) == BarModelOfApp(byEvent))
    #expect(try emittedActive(in: clickGraph) == byClick.active)
    #expect(try emittedActive(in: eventGraph) == byEvent.active)
  }

  @Test
  func `a click on a row of the open group selects it and closes the group`() throws {
    let byClick = BarApp()
    let clickGraph = makeGraph(for: byClick)
    let byEvent = BarApp()
    let eventGraph = makeGraph(for: byEvent)
    let node = try barIdentity(in: eventGraph)

    // `Hooks`, the fourth row of the menu, is at row 5.
    Step.run(
      byClick, graph: clickGraph, event: click(column: 20, row: 5),
      isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.select("hooks").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)

    #expect(byClick.selected == ["hooks"])
    #expect(byClick.open == nil)
    #expect(BarModelOfApp(byClick) == BarModelOfApp(byEvent))
    #expect(try emittedActive(in: clickGraph) == "hooks")
    #expect(try emittedActive(in: eventGraph) == "hooks")
  }

  @Test
  func
    `a double press on a row that closes the group acts once and the view beneath hears nothing`()
  {
    let app = BarApp()
    let probe = PressProbe()
    // `Hooks` is at row 5; the probe lies beneath it.
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          probe.view(from: 5)
          app.body
        }
      }, size: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    doublePress(app, in: graph, column: 20, row: 5)

    #expect(app.selected == ["hooks"])
    #expect(probe.heard == 0)
  }

  @Test
  func `a click on a group, a move over a row and a click outside select nothing`() {
    let app = BarApp()
    app.open = nil
    let graph = makeGraph(for: app)

    let group = Step.run(
      app, graph: graph, event: click(column: 14, row: 0), isolation: MainActor.shared)
    #expect(group == .handled)
    app.open = "deploys"
    Step.run(
      app, graph: graph, event: motion(column: 20, row: 3), isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: click(column: 70, row: 5), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: press(.escape), isolation: MainActor.shared)

    #expect(app.selected.isEmpty)
  }

  @Test
  func `a press on the ring of the open group is taken and changes nothing`() throws {
    let app = BarApp()
    let graph = makeGraph(for: app)
    let before = BarModelOfApp(app)
    let held = try heldState(in: graph)

    // The ring spans columns 12 to 55 and rows 1 to 6; its top border is row 1.
    let result = Step.run(
      app, graph: graph, event: click(column: 30, row: 1), isolation: MainActor.shared)

    #expect(result == .handled)
    #expect(BarModelOfApp(app) == before)
    #expect(try heldState(in: graph) == held)
  }

  @Test
  func `the program's open wins again once it differs from the one a person closed`() {
    let open = tabBarContents(
      BarFixtures.filledItems, selection: "usage", open: "deploys")
    let closed = tabBarContents(BarFixtures.filledItems, selection: "usage")
    let state = open.menu.applying(.toggle("deploys", open: false), to: OwnedMenuState())
      .state
    #expect(open.menu.openGroup(state) == nil)

    let reconciled = closed.menu.reconciled(state)
    #expect(reconciled == OwnedMenuState())
    #expect(open.menu.openGroup(open.menu.reconciled(reconciled))?.id == "deploys")
  }

  // MARK: Owned state

  @Test
  func `a click on a group, a move over a row and Esc end like their described events`()
    throws
  {
    let byPointer = BarApp()
    byPointer.open = nil
    let pointerGraph = makeGraph(for: byPointer)
    let byEvent = BarApp()
    byEvent.open = nil
    let eventGraph = makeGraph(for: byEvent)
    let node = try barIdentity(in: eventGraph)

    // `Deploys` has its cells at 12 to 22; `Hooks` is the fourth row of its menu.
    Step.run(
      byPointer, graph: pointerGraph, event: click(column: 14, row: 0),
      isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.toggle("deploys", open: true).described, to: node, graph: eventGraph,
      isolation: MainActor.shared)
    #expect(try heldState(in: pointerGraph)["open"] == .string("deploys"))
    #expect(try heldState(in: pointerGraph) == heldState(in: eventGraph))

    Step.run(
      byPointer, graph: pointerGraph, event: motion(column: 20, row: 5),
      isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.point("hooks").described, to: node, graph: eventGraph,
      isolation: MainActor.shared)
    #expect(try heldState(in: pointerGraph)["cursor"] == .string("hooks"))
    #expect(try heldState(in: pointerGraph) == heldState(in: eventGraph))

    Step.run(
      byPointer, graph: pointerGraph, event: press(.escape), isolation: MainActor.shared)
    try Step.deliver(
      OwnedMenuEvent.toggle("deploys", open: false).described, to: node,
      graph: eventGraph, isolation: MainActor.shared)
    #expect(try heldState(in: pointerGraph)["open"] == nil)
    #expect(try heldState(in: pointerGraph) == heldState(in: eventGraph))
    #expect(BarModelOfApp(byPointer) == BarModelOfApp(byEvent))
  }

  @Test
  func `a held open group the items lost and a cursor on a lost row start over`() {
    let bar = tabBarControl(BarFixtures.filledItems, selection: "usage")
    var gone = TabBarState(
      menu: OwnedMenuState(hasOpened: true, open: "nowhere", cursor: "hooks"))
    var lostRow = TabBarState(
      menu: OwnedMenuState(hasOpened: true, open: "deploys", cursor: "nowhere"))
    var kept = TabBarState(
      menu: OwnedMenuState(hasOpened: true, open: "deploys", cursor: "hooks"))

    bar.reconcile(&gone, isFocused: false)
    bar.reconcile(&lostRow, isFocused: false)
    bar.reconcile(&kept, isFocused: false)

    #expect(gone.menu == OwnedMenuState())
    #expect(lostRow.menu.cursor == nil)
    #expect(lostRow.menu.open == "deploys")
    #expect(kept.menu.cursor == "hooks")
  }

  @Test
  func `a group a person opened keeps its menu as the bar narrows past its label`() {
    let app = BarApp()
    app.active = "overview"
    app.open = nil
    let graph = makeGraph(for: app)
    // The label of `Deploys` covers column 14.
    Step.run(
      app, graph: graph, event: click(column: 14, row: 0), isolation: MainActor.shared)

    graph.resize(to: TerminalSize(columns: 12, rows: 10))
    graph.layoutIfNeeded()

    let rows = drawnRows(graph, columns: 12)
    #expect(rows.contains { $0.contains("Hooks") }, "\(rows)")
  }

  @Test
  func `a group the program opens past the bar's width shows and follows its label`()
    throws
  {
    let app = BarApp()
    app.active = "overview"
    let graph = makeGraph(for: app, columns: 12)
    let narrow = drawnRows(graph, columns: 12)

    graph.resize(to: TerminalSize(columns: 80, rows: 10))
    graph.layoutIfNeeded()

    #expect(narrow.contains { $0.contains("Hooks") }, "\(narrow)")
    let wide = drawnRows(graph, columns: 80)
    #expect(wide.contains { $0.contains("Hooks") }, "\(wide)")
    let column = try menuColumn(of: graph)
    #expect(column == 12)
  }

  @Test
  func `a click on a group opens it and a second click closes it`() {
    let menu = tabBarContents(
      BarFixtures.filledItems, selection: "usage"
    ).menu
    var state = OwnedMenuState()

    state = menu.applying(.toggle("deploys", open: true), to: state).state
    #expect(menu.openGroup(state)?.id == "deploys")
    state = menu.applying(.toggle("deploys", open: false), to: state).state
    #expect(menu.openGroup(state) == nil)
  }

  @Test
  func `a group the program holds open closes on Esc and stays closed`() {
    let menu = tabBarContents(
      BarFixtures.filledItems, selection: "production", open: "deploys"
    ).menu
    let start = OwnedMenuState()
    #expect(menu.openGroup(start)?.id == "deploys")

    let closed = menu.applying(.toggle("deploys", open: false), to: start).state

    #expect(menu.openGroup(closed) == nil)
  }

  @Test
  func `the cursor starts on the active sub-item and follows the pointer`() throws {
    let menu = tabBarContents(
      BarFixtures.filledItems, selection: "history", open: "deploys"
    ).menu
    var state = OwnedMenuState()
    let group = try #require(menu.openGroup(state))
    #expect(
      group.rows[try #require(menu.cursorIndex(in: group, state: state))] == "history")

    state = menu.applying(.point("hooks"), to: state).state
    #expect(state.cursor == "hooks")
    #expect(menu.applying(.point("nowhere"), to: state).isHandled == false)
  }

  @Test
  func `selecting a row closes its group and names the row`() {
    let menu = tabBarContents(
      BarFixtures.filledItems, selection: "usage", open: "deploys"
    ).menu

    let outcome = menu.applying(.select("previews"), to: OwnedMenuState())

    #expect(outcome.selected == "previews")
    #expect(menu.openGroup(outcome.state) == nil)
    #expect(menu.applying(.select("nowhere"), to: OwnedMenuState()).isHandled == false)
  }

  // MARK: Layout

  @Test
  func `a bar too narrow ends in More, and one too narrow for More is the active item`() {
    let model = tabBarContents(
      BarFixtures.filledItems, selection: "overview", look: .filled)
    let plan = TabBarPlan(
      model, state: OwnedMenuState(), width: 24, mark: .hairline, charset: .unicode,
      wording: Wording())

    #expect(plan.entries.map(\.index) == [0, nil])
    #expect(plan.hidden == [1, 2, 3])
    let narrow = TabBarPlan(
      model, state: OwnedMenuState(), width: 5, mark: .hairline, charset: .unicode,
      wording: Wording())
    #expect(narrow.entries.map(\.index) == [0])
    #expect(narrow.hidden == [1, 2, 3])
  }

  @Test
  func `a bar too narrow keeps the open group's item`() {
    let model = tabBarContents(
      BarFixtures.filledItems, selection: "issues", open: "deploys", look: .filled)
    let plan = TabBarPlan(
      model, state: OwnedMenuState(), width: 24, mark: .hairline, charset: .unicode,
      wording: Wording())

    #expect(plan.entries.map(\.index) == [1, 3, nil])
  }
}

// MARK: - Over content

/// A page of lines of `#` and their row number, `columns` wide.
@MainActor
private func content(rows: Int, columns: Int) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    ForEach(0..<rows, id: \.self) { index in
      Text("#\(index)" + String(repeating: "#", count: columns - 2))
    }
  }
}

/// The rows a closed bar keeps: one, and a second for the underlined style's hairline.
private func closedRows(_ variant: TabBarStyle) -> Int {
  variant == .underlined ? 2 : 1
}

private func items(_ variant: TabBarStyle) -> [Choice<String>] {
  variant == .underlined ? BarFixtures.underlinedItems : BarFixtures.filledItems
}

@MainActor
private func overContent(
  variant: TabBarStyle, open: String?, rows: Int, columns: Int
) -> some View {
  ZStack(alignment: .topLeading) {
    content(rows: rows, columns: columns)
      .padding(EdgeInsets(top: closedRows(variant), leading: 0, bottom: 0, trailing: 0))
    TabBar(selection: "production") {
      for option in items(variant) {
        option
      }
    }
    .keys(.digits).open(open).tabBarStyle(variant)
  }
}

/// Where a bar sits: bare, in a card, or in a scrolled region.
enum OverSetting: CaseIterable {
  case bare
  case card
  case scrolled
}

/// An app with a bar in a `ZStack` over buttons, in an `OverSetting`.
final class OverApp: Application {
  let setting: OverSetting
  let variant: TabBarStyle
  var open: String?
  var selected: [String] = []
  var presses = 0

  var body: some View {
    switch setting {
    case .bare:
      makePage()
    case .card:
      Card("Page") { makePage() }
    case .scrolled:
      ScrollView(.vertical, offset: .constant(TerminalPosition(column: 0, row: 2))) {
        VStack(alignment: .leading, spacing: 0) {
          Text("above 0")
          Text("above 1")
          makePage()
        }
      }
    }
  }

  init(_ setting: OverSetting, _ variant: TabBarStyle, open: String? = "deploys") {
    self.setting = setting
    self.variant = variant
    self.open = open
  }

  func apply(_ event: InputEvent) {}

  private func makePage() -> some View {
    ZStack(alignment: .topLeading) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(0..<8, id: \.self) { index in
          Button("under \(index)") { [self] in presses += 1 }
        }
      }
      .padding(EdgeInsets(top: closedRows(variant), leading: 0, bottom: 0, trailing: 0))
      TabBar(selection: "production") {
        for option in items(variant) {
          option
        }
      }
      .keys(.digits)
      .open(open)
      .onSelect { [self] id in
        selected.append(id)
        open = nil
      }
      .tabBarStyle(variant)
    }
  }
}

private let overViewport = Viewport.custom(TerminalSize(columns: 60, rows: 16))

/// Runs `body` against `app` headless at the test's viewport.
@MainActor
private func withOverHost(
  _ app: OverApp, _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("over", viewports: [overViewport]) { app }
  try await registry.withHeadlessHost("over", at: overViewport, terminal: probe, body)
}

/// The harness's projection of `host`, as JSON.
@MainActor
private func projectionJSON(of host: any ScenarioHost) throws -> [String: Any] {
  let data = try JSONEncoder().encode(host.projection)
  return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

/// The place `key` names on `entry`: its `column` and `row`.
private func place(_ entry: [String: Any], _ key: String) -> (column: Int, row: Int) {
  let value = entry[key] as? [String: Int] ?? [:]
  return (value["column"] ?? -1, value["row"] ?? -1)
}

private func entries(
  _ list: String, role: String, label: String, in projection: [String: Any]
) -> [[String: Any]] {
  let all = projection[list] as? [[String: Any]] ?? []
  return all.filter { $0["role"] as? String == role && $0["label"] as? String == label }
}

private func releaseEvent(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

private func pressEvent(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

@MainActor
@Suite
struct `A tab bar over content` {
  @Test(arguments: [TabBarStyle.filled, .underlined])
  func `an open group covers the content beneath its ring and moves none of it`(
    variant: TabBarStyle
  ) async throws {
    let open = try await drawnPicture(
      overContent(variant: variant, open: "deploys", rows: 12, columns: 60),
      columns: 60, rows: 12, profile: .noColor)
    let closed = try await drawnPicture(
      overContent(variant: variant, open: nil, rows: 12, columns: 60),
      columns: 60, rows: 12, profile: .noColor)

    let first = closedRows(variant)
    let top = Array(open.rows[first])
    let left = try #require(top.firstIndex(of: "╭"))
    let right = try #require(top.firstIndex(of: "╮"))
    for row in first..<first + 6 {
      let line = Array(open.rows[row])
      let other = Array(closed.rows[row])
      #expect(!line[left...right].contains("#"), "\(open.rows[row])")
      #expect(line[..<left] == other[..<left])
      #expect(line[(right + 1)...] == other[(right + 1)...])
    }
    // Below the ring the page is where it was with the group closed.
    for row in first + 6..<12 {
      #expect(open.rows[row] == closed.rows[row])
    }
  }

  @Test
  func `a menu wider and taller than the screen is cut at its edges`() async throws {
    let picture = try await drawnPicture(
      overContent(variant: .filled, open: "deploys", rows: 4, columns: 40),
      columns: 40, rows: 4, profile: .noColor)

    #expect(picture.rows.count == 4)
    #expect(picture.rows.allSatisfy { $0.count <= 40 })
    #expect(picture.rows[1].hasPrefix("╭"))
    #expect(picture.rows[2].contains("Production"))
    #expect(picture.rows[3].contains("History"))
  }

  @Test(arguments: OverSetting.allCases, [TabBarStyle.filled, .underlined])
  func `a row of the menu is a part where it is drawn and a press on it chooses it`(
    setting: OverSetting, variant: TabBarStyle
  ) async throws {
    let app = OverApp(setting, variant)
    try await withOverHost(app) { host in
      let projection = try projectionJSON(of: host)
      let part = try #require(
        entries("parts", role: "tabMenuItem", label: "Hooks", in: projection).first)
      // The part's frame holds the label as drawn.
      let frame = place(part, "frame")
      #expect(host.screenRows[frame.row].contains("Hooks"), "\(host.screenRows)")
      let cell = place(part, "press")
      #expect(cell.row == frame.row)

      try await host.send(pressEvent(cell.column, cell.row), queued: [])

      #expect(app.selected == ["hooks"])
      #expect(app.presses == 0)
      #expect(app.open == nil)
    }
  }

  @Test(arguments: OverSetting.allCases, [TabBarStyle.filled, .underlined])
  func `with the group closed a press on the same cell reaches the content`(
    setting: OverSetting, variant: TabBarStyle
  ) async throws {
    let app = OverApp(setting, variant, open: nil)
    try await withOverHost(app) { host in
      let projection = try projectionJSON(of: host)
      let button = try #require(
        entries("nodes", role: "button", label: "under 3", in: projection).first)
      let frame = place(button, "frame")

      try await host.send(
        pressEvent(frame.column + 1, frame.row),
        queued: [releaseEvent(frame.column + 1, frame.row)])

      #expect(app.presses == 1)
      #expect(app.selected.isEmpty)
    }
  }
}

@MainActor
@Suite
struct `A tab bar in a scroll view` {
  @Test
  func `an open menu in a scroll view shows whole`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        ScrollView {
          TabBar(selection: "production") {
            for option in BarFixtures.filledItems {
              option
            }
          }
          .keys(.digits).open("deploys")
        }
        .frame(height: 1)
        ForEach(0..<7, id: \.self) { _ in Text(String(repeating: ".", count: 60)) }
      }, columns: 60, rows: 8)

    assertInlineSnapshot(of: picture.rows.joined(separator: "\n"), as: .lines) {
      """
       ◉ Overview ▐Deploys ˄▌ Usage new  Issues 3
      ............╭──────────────────────────────────────────╮....
      ............│▌ ⇑ Production        Live in each region │....
      ............│  ↺ History           Full history, undos │....
      ............│  ◉ Previews                           12 │....
      ............│  ϟ Hooks       Smoke tests before a push │....
      ............╰──────────────────────────────────────────╯....
      ............................................................
      """
    }
  }
}
