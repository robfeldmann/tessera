import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The dashboard's settings sections: at 40 columns `General` and `Environments` fit with
/// `More 3`, and the other three go into it.
private let sections = [
  TabBarItem("General", value: "general").icon(.eye),
  TabBarItem("Environments", value: "environments")
    .menu([
      TabBarMenuItem("Production", value: "production"),
      TabBarMenuItem("Staging", value: "staging"),
    ]),
  TabBarItem("Hooks", value: "hooks"),
  TabBarItem("Secrets", value: "secrets").count(2),
  TabBarItem("Access", value: "access"),
]

/// A bar of the sections whose active item the app owns, and what the bar told it of.
@MainActor
private final class SectionsApp: @MainActor Application {
  var items = sections
  var active: String
  var selected: [String] = []
  var style: TabBarStyle

  var body: some View {
    TabBar(selection: active, items: items)
      .keys(.digits)
      .onSelect { [self] id in
        selected.append(id)
        active = id
      }
      .tabBarStyle(style)
  }

  init(active: String = "general", style: TabBarStyle = .automatic) {
    self.active = active
    self.style = style
  }

  func apply(_ event: InputEvent) {}
}

/// The text of the first `count` rows `app` shows at `columns` after `keys`.
@MainActor
private func rows<App: Application>(
  _ count: Int, of app: @escaping @MainActor () -> App, columns: Int,
  profile: TerminalProfile = listProbe, keys: [InputEvent] = []
) async throws -> [String] {
  let screen = try await listScreen(
    of: app, columns: columns, rows: 8, profile: profile, keys: keys)
  return Array(screen.textRows.prefix(count)).map { row in
    String(row.reversed().drop { $0 == " " }.reversed())
  }
}

@MainActor
private func graph<App: Application>(for app: App, columns: Int) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: 8))
  graph.layoutIfNeeded()
  return graph
}

/// The first row `graph` draws, `columns` wide.
@MainActor
private func drawn(_ graph: ViewGraph, columns: Int) -> String {
  drawnRows(graph, columns: columns)[0]
}

/// Every row `graph` draws, `columns` wide, without the blanks at their ends.
@MainActor
private func screen(_ graph: ViewGraph, columns: Int) -> [String] {
  drawnRows(graph, columns: columns).map { row in
    String(row.reversed().drop { $0 == " " }.reversed())
  }
}

/// The column the open menu of `graph` starts at.
@MainActor
func menuColumn(of graph: ViewGraph) throws -> Int {
  try #require(
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "menuPopover" }
  ).frame.origin.column
}

/// Every row `graph` draws, `columns` wide.
@MainActor
func drawnRows(_ graph: ViewGraph, columns: Int) -> [String] {
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: 8))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<8).map { row in
    String(
      (0..<columns).map { column -> Character in
        if case .grapheme(let text)? = buffer.cell(row: row, column: column)?.content {
          return text.first ?? " "
        }
        return " "
      })
  }
}

/// The rule breaches `app` shows at `size` after `events`, where its frames lie outside
/// what they were offered or outside their parents, and the rows it shows then.
@MainActor
private func checked<App: Application>(
  _ app: @escaping @MainActor () -> App, size: TerminalSize, events: [InputEvent]
) async throws -> (violations: [String], rows: [String]) {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { app() }
  var result: (violations: [String], rows: [String]) = ([], [])
  try await registry.withHeadlessHost("view", at: .custom(size)) { host in
    for event in events {
      try await host.send(event, queued: [])
    }
    result = (
      Checker.run([.frameInsideClip, .measuredWithinProposal], on: host.projection)
        .map(\.text),
      host.screenRows
    )
  }
  return result
}

@MainActor
@discardableResult
private func run<App: Application>(
  _ event: InputEvent, on app: App, in graph: ViewGraph
) -> EventDisposition {
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

/// What the node of `role` holds for itself, as the projection reads it.
@MainActor
private func held(_ role: String, in graph: ViewGraph) throws -> [String:
  DescriptionValue]
{
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == role })
    .viewState
}

@MainActor
@Suite
struct `A tab bar's More` {
  // MARK: Fit

  @Test
  func `a bar whose items fit shows them all and no More`() {
    let fit = OverflowFit.fitting(
      widths: [7, 12, 8], kept: [0], within: 27
    ) { _ in 10 }

    #expect(fit == OverflowFit(shown: [0, 1, 2], hidden: []))
  }

  @Test
  func `the longest run from the start that fits with More shows, the active one in it`()
  {
    let fit = OverflowFit.fitting(
      widths: [10, 10, 10, 10], kept: [1], within: 35
    ) { _ in 10 }

    #expect(fit == OverflowFit(shown: [0, 1], hidden: [2, 3]))
  }

  @Test
  func `an active item past the run takes the run's last place and More keeps the order`()
  {
    let fit = OverflowFit.fitting(
      widths: [10, 10, 10, 10, 10], kept: [4], within: 35
    ) { _ in 10 }

    #expect(fit == OverflowFit(shown: [0, 4], hidden: [1, 2, 3]))
  }

  @Test
  func `More's width counts the items it holds`() {
    // Four items fit in 40 beside `More 1`, but the count of nine takes a cell more.
    let widths = [8, 8, 8, 8] + Array(repeating: 8, count: 9)
    let fit = OverflowFit.fitting(
      widths: widths, kept: [], within: 41
    ) { OverflowItem.width(count: $0, label: "More") }

    #expect(OverflowItem.width(count: 9, label: "More") == 10)
    #expect(OverflowItem.width(count: 10, label: "More") == 11)
    #expect(fit.shown == [0, 1, 2])
    #expect(fit.hidden.count == 10)
  }

  @Test
  func `a bar too narrow for the active item and More still shows both`() {
    let kept = OverflowFit.fitting(
      widths: [10, 10, 10], kept: [2], within: 5
    ) { _ in 10 }
    let none = OverflowFit.fitting(
      widths: [10, 10, 10], kept: [], within: 5
    ) { _ in 10 }

    #expect(kept == OverflowFit(shown: [2], hidden: [0, 1]))
    #expect(none == OverflowFit(shown: [], hidden: [0, 1, 2]))
  }

  @Test
  func `More takes the last cells of a bar too narrow for it and the active item`() {
    let narrow = OverflowFit(shown: [2], hidden: [0, 1])
    let fitting = OverflowFit(shown: [0, 1], hidden: [2])

    #expect(
      narrow.columns(widths: [10, 10, 10], moreWidth: 10, within: 15) == [0..<5, 5..<15])
    #expect(
      narrow.columns(widths: [10, 10, 10], moreWidth: 10, within: 8) == [0..<0, 0..<10])
    #expect(
      fitting.columns(widths: [10, 10, 10], moreWidth: 10, within: 35)
        == [0..<10, 10..<20, 20..<30])
  }

  @Test
  func `fitting a long bar reads each width a few times at most`() {
    var reads = 0
    let widths = (0..<600).lazy.map { _ -> Int in
      reads += 1
      return 8
    }

    let fit = OverflowFit.fitting(
      widths: widths, kept: [599], within: 80
    ) { OverflowItem.width(count: $0, label: "More") }

    #expect(fit.shown == [0, 1, 2, 3, 4, 5, 6, 599])
    // A pass per shorter run of the bar would read them hundreds of thousands of times.
    #expect(reads <= 3 * widths.count)
  }

  // MARK: Menu

  @Test
  func `an open More takes a choice of a row or an item and refuses any other id`() {
    let menu = OwnedMenuModel(
      groups: [], selectable: ["a", "b", "c"], moreable: ["b", "c"], active: "a")
    let open = menu.applying(.more(open: true, rows: ["b", "c"]), to: OwnedMenuState())
      .state

    let gone = menu.applying(.select("gone"), to: open)
    let shown = menu.applying(.select("a"), to: open)

    #expect(!gone.isHandled)
    #expect(gone.state == open)
    #expect(shown.selected == "a")
    #expect(menu.openGroup(shown.state) == nil)
  }

  @Test
  func `an open More lists its items in their new order after the program reorders them`()
  {
    let menu = OwnedMenuModel(
      groups: [], selectable: ["a", "b", "c"], moreable: ["b", "c"], active: "a")
    let open = menu.applying(.more(open: true, rows: ["b", "c"]), to: OwnedMenuState())
      .state
    let reordered = OwnedMenuModel(
      groups: [], selectable: ["a", "c", "b"], moreable: ["c", "b"], active: "a")

    #expect(reordered.reconciled(open).more == ["c", "b"])
  }

  // MARK: Bar

  @Test
  func `a bar that does not fit ends in More with the count of the items it holds`()
    async throws
  {
    let strip = try await rows(1, of: { SectionsApp() }, columns: 40)
    let wide = try await rows(1, of: { SectionsApp() }, columns: 80)

    #expect(strip == ["▐◉ General▌ Environments ˅  More 3 ˅"])
    #expect(!wide[0].contains("More"))
  }

  @Test
  func `More opens a menu of the items it holds, in order, with their counts`()
    async throws
  {
    let shown = try await rows(
      6, of: { SectionsApp() }, columns: 40, keys: [listClick(column: 32, row: 0)])

    #expect(
      shown == [
        "▐◉ General▌ Environments ˅  More 3 ˄",
        "                         ╭─────────────╮",
        "                         │▌ Hooks      │",
        "                         │  Secrets  2 │",
        "                         │  Access     │",
        "                         ╰─────────────╯",
      ])
  }

  @Test
  func `More's labels line up beside an icon, an icon with no glyph and no icon`()
    async throws
  {
    // A file has a glyph in a Nerd Font alone, and none in Unicode.
    let shown = try await rows(
      6,
      of: {
        let app = SectionsApp()
        app.items = [
          TabBarItem("General", value: "general"),
          TabBarItem("Deploys", value: "deploys").icon(.rocket),
          TabBarItem("Files", value: "files").icon(.file),
          TabBarItem("Hooks", value: "hooks"),
        ]
        return app
      }, columns: 24, keys: [.key(Key(code: .character("0")))])

    #expect(
      shown == [
        "▐General▌ More 3 ˄",
        "         ╭────────────╮",
        "         │▌ ⇑ Deploys │",
        "         │    Files   │",
        "         │    Hooks   │",
        "         ╰────────────╯",
      ])
  }

  @Test
  func `an icon in More takes the accent on the current row`() async throws {
    let screen = try await listScreen(
      of: {
        let app = SectionsApp()
        app.items = [
          TabBarItem("General", value: "general"),
          TabBarItem("Deploys", value: "deploys").icon(.warning),
          TabBarItem("Files", value: "files").icon(.warning),
        ]
        return app
      }, columns: 18, rows: 6, keys: [.key(Key(code: .character("0")))])

    // The current row, then one in the icon's own role.
    #expect(styles(of: "⚠", in: screen) == ["fg=accent bg=selection.fill", "fg=warning"])
  }

  @Test
  func `the key legend says what 0 opens on a bar that folds tabs away`() {
    let graph = graph(for: SectionsApp(), columns: 40)

    let zero = graph.keyDeclarations().map(\.declaration).first {
      $0.key == KeyPattern(.character("0"))
    }
    #expect(zero?.label == "menu")
  }

  @Test
  func `choosing from More selects the item, closes the menu, and shows it in the strip`()
    throws
  {
    let app = SectionsApp()
    let graph = graph(for: app, columns: 40)

    Step.run(
      app, graph: graph, event: listClick(column: 32, row: 0), isolation: MainActor.shared
    )
    #expect(
      try held("nav", in: graph)["more"]
        == .list([.string("hooks"), .string("secrets"), .string("access")]))
    Step.run(
      app, graph: graph, event: listClick(column: 30, row: 4), isolation: MainActor.shared
    )

    #expect(app.selected == ["access"])
    #expect(try held("nav", in: graph).isEmpty)
  }

  @Test
  func `the active item past the run shows before More, which holds the rest in order`()
    async throws
  {
    let shown = try await rows(
      6, of: { SectionsApp(active: "access") }, columns: 40,
      keys: [listClick(column: 22, row: 0)])

    #expect(
      shown == [
        " ◉ General ▐Access▌ More 3 ˄",
        "                   ╭──────────────────╮",
        "                   │▌ Environments    │",
        "                   │  Hooks           │",
        "                   │  Secrets       2 │",
        "                   ╰──────────────────╯",
      ])
  }

  @Test
  func `More's menu answers ↓, Enter and Esc as a group's does`() throws {
    let app = SectionsApp()
    let graph = graph(for: app, columns: 40)

    Step.run(
      app, graph: graph, event: listClick(column: 32, row: 0), isolation: MainActor.shared
    )
    Step.run(app, graph: graph, event: listKey(.escape), isolation: MainActor.shared)
    #expect(try held("nav", in: graph).isEmpty)
    Step.run(
      app, graph: graph, event: listClick(column: 32, row: 0), isolation: MainActor.shared
    )
    Step.run(app, graph: graph, event: listKey(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.enter), isolation: MainActor.shared)

    #expect(app.selected == ["secrets"])
  }

  @Test
  func `a hidden group chosen from More becomes active and opens its own menu in place`()
    async throws
  {
    // With `Access` active, `Environments` is in `More`; its row selects the group, and
    // its digit, `2`, then opens the group's menu in the strip.
    let shown = try await rows(
      3, of: { SectionsApp(active: "access") }, columns: 40,
      keys: [
        listClick(column: 22, row: 0), listClick(column: 20, row: 2), listKey("2"),
      ])

    #expect(shown[0] == " ◉ General ▐Environments ˄▌ More 3 ˅")
    #expect(shown[2].contains("Production"))
  }

  @Test
  func `an open More keeps its items when the bar grows and refits once it closes`()
    throws
  {
    let app = SectionsApp()
    let graph = graph(for: app, columns: 40)
    Step.run(
      app, graph: graph, event: listClick(column: 32, row: 0), isolation: MainActor.shared
    )

    graph.resize(to: TerminalSize(columns: 80, rows: 8))
    graph.layoutIfNeeded()
    #expect(
      try held("nav", in: graph)["more"]
        == .list([.string("hooks"), .string("secrets"), .string("access")]))
    Step.run(app, graph: graph, event: listKey(.escape), isolation: MainActor.shared)

    #expect(try held("nav", in: graph).isEmpty)
    #expect(!drawn(graph, columns: 80).contains("More"))
  }

  @Test
  func `a bar too narrow for its active item and More cuts the item before More`()
    throws
  {
    let app = SectionsApp(active: "environments")
    let graph = graph(for: app, columns: 22)

    #expect(drawn(graph, columns: 22) == "▐Environme…▌ More 4 ˅ ")
    // The press lands on More's drawn cells, past where the whole item would end.
    run(listClick(column: 14, row: 0), on: app, in: graph)
    #expect(
      try held("nav", in: graph)["more"]
        == .list([
          .string("general"), .string("hooks"), .string("secrets"), .string("access"),
        ]))
  }

  @Test
  func `an open More stays within a bar narrowed under it`() async throws {
    let narrowed = try await checked(
      { SectionsApp() }, size: TerminalSize(columns: 40, rows: 8),
      events: [
        listClick(column: 32, row: 0), .resize(TerminalSize(columns: 26, rows: 8)),
      ])

    #expect(narrowed.violations.isEmpty, "\(narrowed.violations)")
    #expect(narrowed.rows[2].hasSuffix("│▌ Hooks      │"))
  }

  @Test
  func `an open More stays within the bar when the program changes the items under it`()
    throws
  {
    let app = SectionsApp()
    let graph = graph(for: app, columns: 40)
    run(listClick(column: 32, row: 0), on: app, in: graph)

    app.active = "hooks"
    graph.update()
    graph.layoutIfNeeded()
    let activated = screen(graph, columns: 40)
    app.items.append(TabBarItem("Billing", value: "billing"))
    graph.update()
    graph.layoutIfNeeded()
    let added = screen(graph, columns: 40)

    #expect(
      try held("nav", in: graph)["more"]
        == .list([.string("secrets"), .string("access")]))
    #expect(activated[1].hasSuffix("╮"))
    #expect(added[1].hasSuffix("╮"))
  }

  @Test
  func `0 opens and closes More, and is no key of a bar whose items fit`() throws {
    let app = SectionsApp()
    let bar = graph(for: app, columns: 40)

    run(listKey("0"), on: app, in: bar)
    #expect(
      try held("nav", in: bar)["more"]
        == .list([.string("hooks"), .string("secrets"), .string("access")]))
    run(listKey("0"), on: app, in: bar)
    #expect(try held("nav", in: bar).isEmpty)

    let wide = SectionsApp()
    let wideGraph = graph(for: wide, columns: 80)
    #expect(run(listKey("0"), on: wide, in: wideGraph) == .ignored)
  }

  @Test(arguments: [TabBarStyle.underlined, .filled], ["0", "2"] as [Character])
  func `an open menu of a bar narrowed to one column draws without colour`(
    variant: TabBarStyle, key: Character
  ) async throws {
    let narrowed = try await checked(
      { SectionsApp(style: variant) }, size: TerminalSize(columns: 40, rows: 8),
      events: [listKey(key), .resize(TerminalSize(columns: 1, rows: 8))])

    #expect(narrowed.rows.count == 8)
  }

  @Test
  func `an open menu narrower than its labels cuts them inside its ring`() async throws {
    let narrowed = try await checked(
      { SectionsApp() }, size: TerminalSize(columns: 40, rows: 8),
      events: [listKey("0"), .resize(TerminalSize(columns: 10, rows: 8))])

    #expect(
      narrowed.rows.prefix(6).map { String($0.suffix(10)) } == [
        "▐◉ Gener…▌", "╭────────╮", "│▌ Hooks │", "│  Secr… │", "│  Acce… │",
        "╰────────╯",
      ])
  }

  @Test
  func `in ASCII More's chevron is a v`() async throws {
    let strip = try await rows(
      1, of: { SectionsApp() }, columns: 40, profile: listProbeASCII)

    #expect(strip[0].hasSuffix("More 3 v"))
  }
}
