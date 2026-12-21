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
  NavItem("General", id: "general").icon(.eye),
  NavItem("Environments", id: "environments")
    .items([
      NavSubitem("Production", id: "production"),
      NavSubitem("Staging", id: "staging"),
    ]),
  NavItem("Hooks", id: "hooks"),
  NavItem("Secrets", id: "secrets").count(2),
  NavItem("Access", id: "access"),
]

/// A nav of the sections whose active item the app owns, and what the nav told it of.
@MainActor
private final class SectionsApp: @MainActor Application {
  var items = sections
  var active: String
  var selected: [String] = []
  var variant: NavVariant?

  var body: some View {
    let nav = Nav(items, active: active)
      .onSelect { [self] id in
        selected.append(id)
        active = id
      }
    return variant.map(nav.variant) ?? nav
  }

  init(active: String = "general", variant: NavVariant? = nil) {
    self.active = active
    self.variant = variant
  }

  func apply(_ event: InputEvent) {}
}

/// The tabs of a review: at 30 columns `Files` and `Commits 12` fit with `More 2`.
private let reviewTabs = [
  TabsItem("Files", id: "files"),
  TabsItem(
    Spans([TextSpan("Commits "), TextSpan("12", tokens: [.muted])]), id: "commits"),
  TabsItem("Checks", id: "checks"),
  TabsItem("Comments", id: "comments"),
]

/// An underline strip of the review's tabs whose active tab the app owns.
@MainActor
private final class ReviewApp: @MainActor Application {
  var selection: String
  var picked: [String] = []
  var variant = TabsVariant.underline

  var body: some View {
    Tabs(reviewTabs, selection: selection)
      .variant(variant)
      .onSelect { [self] id in
        picked.append(id)
        selection = id
      }
  }

  init(selection: String = "files", variant: TabsVariant = .underline) {
    self.selection = selection
    self.variant = variant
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

/// Every row `graph` draws, `columns` wide.
@MainActor
private func drawnRows(_ graph: ViewGraph, columns: Int) -> [String] {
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
struct `Strip More item` {
  // MARK: Fit

  @Test
  func `a strip whose items fit shows them all and no More`() {
    let fit = StripFit.fitting(
      widths: [7, 12, 8], kept: [0], within: 27
    ) { _ in 10 }

    #expect(fit == StripFit(shown: [0, 1, 2], hidden: []))
  }

  @Test
  func `the longest run from the start that fits with More shows, the active one in it`()
  {
    let fit = StripFit.fitting(
      widths: [10, 10, 10, 10], kept: [1], within: 35
    ) { _ in 10 }

    #expect(fit == StripFit(shown: [0, 1], hidden: [2, 3]))
  }

  @Test
  func `an active item past the run takes the run's last place and More keeps the order`()
  {
    let fit = StripFit.fitting(
      widths: [10, 10, 10, 10, 10], kept: [4], within: 35
    ) { _ in 10 }

    #expect(fit == StripFit(shown: [0, 4], hidden: [1, 2, 3]))
  }

  @Test
  func `More's width counts the items it holds`() {
    // Four items fit in 40 beside `More 1`, but the count of nine takes a cell more.
    let widths = [8, 8, 8, 8] + Array(repeating: 8, count: 9)
    let fit = StripFit.fitting(
      widths: widths, kept: [], within: 41, moreWidth: StripMore.width(count:))

    #expect(StripMore.width(count: 9) == 10)
    #expect(StripMore.width(count: 10) == 11)
    #expect(fit.shown == [0, 1, 2])
    #expect(fit.hidden.count == 10)
  }

  @Test
  func `a strip too narrow for the active item and More still shows both`() {
    let kept = StripFit.fitting(
      widths: [10, 10, 10], kept: [2], within: 5
    ) { _ in 10 }
    let none = StripFit.fitting(
      widths: [10, 10, 10], kept: [], within: 5
    ) { _ in 10 }

    #expect(kept == StripFit(shown: [2], hidden: [0, 1]))
    #expect(none == StripFit(shown: [], hidden: [0, 1, 2]))
  }

  @Test
  func `More takes the last cells of a strip too narrow for it and the active item`() {
    let narrow = StripFit(shown: [2], hidden: [0, 1])
    let fitting = StripFit(shown: [0, 1], hidden: [2])

    #expect(
      narrow.columns(widths: [10, 10, 10], moreWidth: 10, within: 15) == [0..<5, 5..<15])
    #expect(
      narrow.columns(widths: [10, 10, 10], moreWidth: 10, within: 8) == [0..<0, 0..<10])
    #expect(
      fitting.columns(widths: [10, 10, 10], moreWidth: 10, within: 35)
        == [0..<10, 10..<20, 20..<30])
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

  // MARK: Nav

  @Test
  func `a nav that does not fit ends in More with the count of the items it holds`()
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
  func `an open More keeps its items when the nav grows and refits once it closes`()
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
  func `a nav too narrow for its active item and More cuts the item before More`()
    throws
  {
    let app = SectionsApp(active: "environments")
    let graph = graph(for: app, columns: 22)

    #expect(drawn(graph, columns: 22) == "▐Environment More 4 ˅ ")
    // The press lands on More's drawn cells, past where the whole item would end.
    run(listClick(column: 14, row: 0), on: app, in: graph)
    #expect(
      try held("nav", in: graph)["more"]
        == .list([
          .string("general"), .string("hooks"), .string("secrets"), .string("access"),
        ]))
  }

  @Test
  func `an open More stays within a nav narrowed under it`() async throws {
    let narrowed = try await checked(
      { SectionsApp() }, size: TerminalSize(columns: 40, rows: 8),
      events: [
        listClick(column: 32, row: 0), .resize(TerminalSize(columns: 26, rows: 8)),
      ])

    #expect(narrowed.violations.isEmpty, "\(narrowed.violations)")
    #expect(narrowed.rows[2].hasSuffix("│▌ Hooks      │"))
  }

  @Test
  func `an open More stays within the nav when the program changes the items under it`()
    throws
  {
    let app = SectionsApp()
    let graph = graph(for: app, columns: 40)
    run(listClick(column: 32, row: 0), on: app, in: graph)

    app.active = "hooks"
    graph.update()
    graph.layoutIfNeeded()
    let activated = screen(graph, columns: 40)
    app.items.append(NavItem("Billing", id: "billing"))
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
  func `0 opens and closes More, and is no key of a nav whose items fit`() throws {
    let app = SectionsApp()
    let nav = graph(for: app, columns: 40)

    run(listKey("0"), on: app, in: nav)
    #expect(
      try held("nav", in: nav)["more"]
        == .list([.string("hooks"), .string("secrets"), .string("access")]))
    run(listKey("0"), on: app, in: nav)
    #expect(try held("nav", in: nav).isEmpty)

    let wide = SectionsApp()
    let wideGraph = graph(for: wide, columns: 80)
    #expect(run(listKey("0"), on: wide, in: wideGraph) == .ignored)
  }

  @Test(arguments: [NavVariant.links, .pills], ["0", "2"] as [Character])
  func `an open menu of a nav narrowed to one column draws without colour`(
    variant: NavVariant, key: Character
  ) async throws {
    let narrowed = try await checked(
      { SectionsApp(variant: variant) }, size: TerminalSize(columns: 40, rows: 8),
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
        " More 3 ˄", "╭────────╮", "│▌ Hooks │", "│  Secr… │", "│  Acce… │",
        "╰────────╯",
      ])
  }

  @Test
  func `in ASCII More's chevron is a v`() async throws {
    let strip = try await rows(
      1, of: { SectionsApp() }, columns: 40, profile: listProbeASCII)

    #expect(strip[0].hasSuffix("More 3 v"))
  }

  // MARK: Tabs

  @Test
  func `tabs that do not fit end in More, which opens a menu of the rest`()
    async throws
  {
    let closed = try await rows(2, of: { ReviewApp() }, columns: 30)
    let open = try await rows(
      6, of: { ReviewApp() }, columns: 30, keys: [listClick(column: 22, row: 0)])

    #expect(closed == [" Files  Commits 12  More 2 ˅", "━━━━━━━───────────────────────"])
    #expect(
      open == [
        " Files  Commits 12  More 2 ˄",
        "━━━━━━━───────────────────────",
        "                 ╭───────────╮",
        "                 │▌ Checks   │",
        "                 │  Comments │",
        "                 ╰───────────╯",
      ])
  }

  @Test
  func `a tab chosen from More is picked, and the menu closes`() throws {
    let app = ReviewApp()
    let graph = graph(for: app, columns: 30)

    Step.run(
      app, graph: graph, event: listClick(column: 22, row: 0), isolation: MainActor.shared
    )
    #expect(
      try held("tabs", in: graph)["more"]
        == .list([.string("checks"), .string("comments")]))
    Step.run(app, graph: graph, event: listKey(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.enter), isolation: MainActor.shared)

    #expect(app.picked == ["comments"])
    #expect(try held("tabs", in: graph).isEmpty)
  }

  @Test
  func `tabs too narrow for the active tab and More cut the tab before More`() throws {
    let app = ReviewApp(selection: "comments")
    let graph = graph(for: app, columns: 14)

    #expect(screen(graph, columns: 14).prefix(2) == [" Com More 3 ˅", "━━━━──────────"])
  }

  @Test
  func `an open More stays within tabs narrowed under it`() async throws {
    let narrowed = try await checked(
      { ReviewApp() }, size: TerminalSize(columns: 30, rows: 8),
      events: [
        listClick(column: 22, row: 0), .resize(TerminalSize(columns: 14, rows: 8)),
      ])

    #expect(narrowed.violations.isEmpty, "\(narrowed.violations)")
    #expect(narrowed.rows[3].hasSuffix("│▌ Checks   │"))
  }

  @Test
  func `an open More of tabs narrowed to one column draws without colour`()
    async throws
  {
    let narrowed = try await checked(
      { ReviewApp() }, size: TerminalSize(columns: 30, rows: 8),
      events: [
        listClick(column: 22, row: 0), .resize(TerminalSize(columns: 1, rows: 8)),
      ])

    #expect(narrowed.rows.count == 8)
  }

  @Test
  func `a segment cut to one cell keeps its leading cap`() throws {
    let app = ReviewApp(selection: "comments", variant: .segmented)
    let graph = graph(for: app, columns: 11)

    #expect(drawn(graph, columns: 11) == "▐ More 3 ˅ ")
  }

  @Test
  func `the program's tab keys reach a tab More holds`() throws {
    let app = ReviewApp(selection: "commits")
    let graph = graph(for: app, columns: 30)

    Step.run(app, graph: graph, event: listKey("]"), isolation: MainActor.shared)

    #expect(app.picked == ["checks"])
  }
}
