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
  var active: String
  var selected: [String] = []

  var body: some View {
    Nav(sections, active: active)
      .onSelect { [self] id in
        selected.append(id)
        active = id
      }
  }

  init(active: String = "general") {
    self.active = active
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

  var body: some View {
    Tabs(reviewTabs, selection: selection)
      .variant(.underline)
      .onSelect { [self] id in
        picked.append(id)
        selection = id
      }
  }

  init(selection: String = "files") {
    self.selection = selection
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
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: 8))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return String(
    (0..<columns).map { column -> Character in
      if case .grapheme(let text)? = buffer.cell(row: 0, column: column)?.content {
        return text.first ?? " "
      }
      return " "
    })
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
  func `the program's tab keys reach a tab More holds`() throws {
    let app = ReviewApp(selection: "commits")
    let graph = graph(for: app, columns: 30)

    Step.run(app, graph: graph, event: listKey("]"), isolation: MainActor.shared)

    #expect(app.picked == ["checks"])
  }
}
