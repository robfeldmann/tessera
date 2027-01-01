import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Looks) @testable import TesseraWidgets

private let pages = [
  Text("Files").tag("files"),
  Text([TextSpan("Commits "), TextSpan("12", tokens: [.muted])]).tag("commits"),
  Text("Checks").tag("checks"),
]

/// The deploy dashboard's pages, 12, 9, 10 and 8 cells with their blanks: 39 in all.
private let dashboardPages = [
  Text("Deploys").tag("deploys").count(48),
  Text("Pods").tag("pods").count(12),
  Text("Activity").tag("activity"),
  Text("Config").tag("config"),
]

/// A bar no handler reads, and the keys that reach the program instead.
@MainActor
private final class UnreadBarApp: @MainActor Application {
  private(set) var applied: [InputEvent] = []

  var body: some View {
    TabBar(selection: "files") {
      for option in pages {
        option
      }
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// A bar of plain entries, the program holding the active one and every value a key or a
/// click picked.
@MainActor
private final class BarApp: @MainActor Application {
  var items: [Choice<String>]
  var selection: String?
  var picked: [String] = []
  let looks: KindLooks

  var body: some View {
    TabBar(selection: selection) {
      for option in items {
        option
      }
    }
    .onSelect {
      self.picked.append($0)
      self.selection = $0
    }
    .environment(\.kindLooks, looks)
  }

  init(
    _ items: [Choice<String>] = pages, selection: String? = "files",
    looks: KindLooks = KindLooks()
  ) {
    self.items = items
    self.selection = selection
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}
}

/// A bar of values that are not strings, so a label is what an entry is sent as.
@MainActor
private final class NumberedApp: @MainActor Application {
  var items = [
    Text("Logs").tag(1), Text("Logs").tag(2),
    Text("Files").tag(3),
  ]
  var selection: Int? = 1

  var body: some View {
    TabBar(selection: selection) {
      for option in items {
        option
      }
    }
    .onSelect { self.selection = $0 }
  }

  func apply(_ event: InputEvent) {}
}

private let next = listKey("]")
private let previous = listKey("[")

@MainActor
private func barNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "tabs" })
}

/// The active entry the bar states in the frame the graph emits.
@MainActor
private func framedActive(in graph: ViewGraph) throws -> String? {
  guard case .string(let id)? = try barNode(in: graph).viewDescription?.props["selection"]
  else {
    return nil
  }
  return id
}

@MainActor
private func makeGraph(for app: BarApp, columns: Int = 80, rows: Int = 8) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// The bar's first row, `columns` wide, without the blanks at its end.
@MainActor
private func bar(_ graph: ViewGraph, columns: Int) -> String {
  let row = drawnRows(graph, columns: columns)[0]
  return String(row.reversed().drop { $0 == " " }.reversed())
}

@MainActor
private func send(_ event: InputEvent, to app: BarApp, in graph: ViewGraph) {
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

/// Each fence is named where it is read, which is how `tessera conform` finds it pinned.
private func narrowFence(_ id: String) throws -> Wireframe {
  switch id {
  case "narrow-34": try Wireframe.fence("docs/design/kinds/tab-bar.md", "narrow-34")
  case "narrow-16": try Wireframe.fence("docs/design/kinds/tab-bar.md", "narrow-16")
  case "narrow-13": try Wireframe.fence("docs/design/kinds/tab-bar.md", "narrow-13")
  case "narrow-8": try Wireframe.fence("docs/design/kinds/tab-bar.md", "narrow-8")
  default: try Wireframe.fence("docs/design/kinds/tab-bar.md", "narrow-step-3-34")
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A tab bar of plain entries` {
  // MARK: The page's wireframes

  @Test(arguments: [("default-80", 80), ("default-40", 40)])
  func `the default state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(kind: "tab-bar", id: id, columns: columns) {
      BarApp()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("default-step-1-80", 80), ("default-step-1-40", 40)])
  func `after the key that picks the next entry the underline is under it`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "tab-bar", id: id, columns: columns, keys: [next]
    ) { BarApp() }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the bar in ASCII is the page's wireframe`() async throws {
    let difference = try await listDifference(
      kind: "tab-bar", id: "default-ascii-40", columns: 40, profile: listProbeASCII
    ) { BarApp() }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: [
      ("narrow-34", "deploys"), ("narrow-step-3-34", "config"), ("narrow-16", "activity"),
      ("narrow-13", "activity"), ("narrow-8", "activity"),
    ])
  func `a bar too narrow for its entries is the page's wireframe`(
    id: String, selection: String
  ) async throws {
    let wireframe = try narrowFence(id)
    let screen = try await listScreen(
      of: { BarApp(dashboardPages, selection: selection) }, columns: wireframe.columns,
      rows: wireframe.rowCount, profile: listProbe, keys: [])
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true
    ).map { "\($0)" }
    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Colour degradation

  @Test
  func `without colour the active entry keeps its bold label and its heavy line`()
    async throws
  {
    let screen = try await listScreen(
      of: { BarApp() }, columns: 40, rows: 2, profile: listNoColour)
    let grid = try screen.styledGridText()
    #expect(grid.contains("───────────"))
    #expect(grid.contains("━━━━━━━"))
    #expect(grid.contains("bold"))
  }

  // MARK: Keys and described events end in equal models

  @Test
  func `the keys and the described events they send end in equal models`() throws {
    let byKey = BarApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = BarApp()
    let eventGraph = makeGraph(for: byEvent)
    let node = try barNode(in: eventGraph)

    var keyFrames: [String?] = []
    for event in [next, next, next, previous] {
      send(event, to: byKey, in: keyGraph)
      keyFrames.append(try framedActive(in: keyGraph))
    }
    var eventFrames: [String?] = []
    for id in ["commits", "checks", "files", "checks"] {
      try Step.deliver(
        DescribedEvent(name: "select", value: .string(id)), to: node.identity,
        graph: eventGraph, isolation: MainActor.shared)
      eventFrames.append(try framedActive(in: eventGraph))
    }

    #expect(byKey.selection == "checks")
    #expect(byKey.selection == byEvent.selection)
    #expect(byKey.picked == ["commits", "checks", "files", "checks"])
    #expect(byKey.picked == byEvent.picked)
    #expect(keyFrames == ["commits", "checks", "files", "checks"])
    #expect(keyFrames == eventFrames)
  }

  @Test
  func `a bar with no active entry picks the first on next and the last on previous`() {
    let bar = tabBarControl(pages, selection: nil, keys: .brackets)
    #expect(
      bar.declaredKeys.map(\.event) == [
        DescribedEvent(name: "select", value: .string("checks")),
        DescribedEvent(name: "select", value: .string("files")),
      ])
  }

  @Test
  func `a bar the program does not read declares no key and leaves them to the program`()
  {
    let app = UnreadBarApp()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 2))
    graph.layoutIfNeeded()

    let disposition = Step.run(
      app, graph: graph, event: next, isolation: MainActor.shared)

    #expect(graph.keyDeclarations().isEmpty)
    #expect(disposition == .ignored)
    #expect(app.applied == [next])
  }

  // MARK: Pointer

  @Test
  func `a click on an entry picks it, the active one included, and the hairline none`()
    throws
  {
    let app = BarApp()
    let graph = makeGraph(for: app)
    func click(column: Int, row: Int) -> EventDisposition {
      Step.run(
        app, graph: graph, event: listClick(column: column, row: row),
        isolation: MainActor.shared)
    }

    #expect(click(column: 10, row: 0) == .handled)
    #expect(click(column: 10, row: 1) == .ignored)
    #expect(click(column: 8, row: 0) == .handled)
    #expect(click(column: 40, row: 0) == .ignored)
    #expect(app.picked == ["commits", "commits"])
    #expect(try framedActive(in: graph) == "commits")
  }

  @Test
  func `a click on an entry sends what the key that picks it sends`() {
    let bar = tabBarControl(pages, selection: "files", keys: .brackets)
    let click = PointerEvent(
      kind: .press(.left), position: TerminalPosition(column: 10, row: 0),
      size: TerminalSize(columns: 80, rows: 2), charset: .unicode)
    #expect(bar.describedEvent(for: click) == bar.declaredKeys[1].event)
  }

  // MARK: The active entry's mark

  @Test
  func `the chip look is one row with the label solid behind it`() async throws {
    var looks = KindLooks()
    looks.tabBarMark = .solidChip
    let screen = try await listScreen(
      of: { BarApp(looks: looks) }, columns: 40, rows: 1)
    let grid = try screen.styledGridText()
    #expect(screen.textRows[0].hasPrefix(" Files  Commits 12  Checks"))
    #expect(grid.contains("bg=accent"))
    #expect(!screen.textRows.joined().contains("─"))
  }

  // MARK: Narrow bars

  /// Checks that a press on every cell picks the entry the bar's parts say is there, and
  /// that no part or drawing leaves the width.
  @Test(arguments: [TabBarStyle.underlined, .filled], [Charset.unicode, .ascii])
  func `at every width a press picks what is drawn under it`(
    style: TabBarStyle, charset: Charset
  ) {
    for active in [nil, "deploys", "activity", "config"] {
      let bar = tabBarControl(
        dashboardPages, selection: active, look: style.look, keys: .brackets)
      for columns in 1...45 {
        let size = TerminalSize(columns: columns, rows: 2)
        let parts = bar.describedParts(in: size, charset: charset)
        let covered = parts.flatMap { part in
          let start = part.rect.origin.column
          return (start..<start + part.rect.size.columns).map { ($0, part) }
        }
        #expect(covered.allSatisfy { $0.0 < columns })
        #expect(Set(covered.map(\.0)).count == covered.count)
        for (column, part) in covered {
          let press = PointerEvent(
            kind: .press(.left), position: TerminalPosition(column: column, row: 0),
            size: size, charset: charset)
          let event = bar.describedEvent(for: press)
          if let id = part.props["id"] {
            #expect(event == DescribedEvent(name: "select", value: id))
          } else {
            #expect(event?.name == "more")
          }
        }
        if let active, columns >= 24 {
          #expect(parts.contains { $0.props["id"] == .string(active) })
        }
      }
    }
  }

  @Test
  func `a bar never measures wider than its offer`() async throws {
    for style in [TabBarStyle.underlined, .filled] {
      for columns in [1, 3, 4, 5, 14, 34] {
        var registry = ApplicationRegistry()
        registry.register("bar", viewports: [.desktop]) {
          ListViewApp {
            TabBar(selection: "pods") {
              for option in dashboardPages {
                option
              }
            }.tabBarStyle(style)
          }
        }
        try await registry.withHeadlessHost(
          "bar", at: .custom(TerminalSize(columns: columns, rows: 2))
        ) { host in
          let found = Checker.run(
            [.frameInsideClip, .measuredWithinProposal], on: host.projection)
          #expect(found.isEmpty, "\(columns): \(found.map(\.text))")
        }
      }
    }
  }

  @Test
  func `the next key steps from the first entry to the last and round, and back`() {
    let app = BarApp(dashboardPages, selection: "deploys")
    let graph = makeGraph(for: app, columns: 20)
    var shown = [bar(graph, columns: 20)]

    for _ in 0..<4 {
      send(next, to: app, in: graph)
      shown.append(bar(graph, columns: 20))
    }
    send(previous, to: app, in: graph)

    #expect(app.picked == ["pods", "activity", "config", "deploys", "config"])
    #expect(
      shown == [
        " Deploys…  More 3 ˅", " Pods 12  More 3 ˅", " Activity  More 3 ˅",
        " Config  More 3 ˅", " Deploys…  More 3 ˅",
      ])
  }

  @Test
  func `a click on More and then on a row picks the entry it holds`() {
    let app = BarApp(dashboardPages, selection: "deploys")
    let graph = makeGraph(for: app, columns: 34)
    let row = bar(graph, columns: 34)
    let more = row.distance(
      from: row.startIndex, to: row.firstIndex(of: "M") ?? row.startIndex)

    send(listClick(column: more, row: 0), to: app, in: graph)
    #expect(drawnRows(graph, columns: 34).contains { $0.contains("Config") })
    send(listKey(.enter), to: app, in: graph)

    #expect(app.picked.count == 1)
    #expect(app.picked != ["deploys"])
    #expect(bar(graph, columns: 34).contains("More"))
  }

  @Test
  func `a resize fits the bar again and brings nothing back from the last width`() {
    let app = BarApp(dashboardPages, selection: "activity")
    let graph = makeGraph(for: app, columns: 40)
    let shown = [40, 34, 26, 34, 40].map { columns in
      graph.resize(to: TerminalSize(columns: columns, rows: 8))
      graph.layoutIfNeeded()
      return bar(graph, columns: columns)
    }

    #expect(shown[0] == " Deploys 48  Pods 12  Activity  Config")
    #expect(shown[3] == shown[1])
    #expect(shown[4] == shown[0])
    #expect(shown[1].contains("Activity") && shown[2].contains("Activity"))
  }
}

@MainActor
@Suite
struct `The keys of a tab bar` {
  private enum Page: String { case files, log }

  /// Places with no text of their own.
  private enum Place: CaseIterable { case deploys, pods, hooks, secrets, last }

  /// Entries one of which has the value of the first row of its menu.
  private static let places: [Choice<Place>] = [
    Text("Deploys").tag(.deploys).count(48),
    Text("Pods").tag(.pods),
    Text("Settings").tag(.hooks).menu {
      Text("Hooks").tag(.hooks)
      Text("Secrets").tag(.secrets)
    },
    Text("Last").tag(.last),
  ]

  /// The keys `keys` gives a bar of the pages in `style`, and the words the legend has.
  private func declared(_ keys: TabBarKeys, style: TabBarStyle) -> [String] {
    let graph = ViewGraph(
      root: {
        TabBar(selection: "files") {
          for option in pages {
            option
          }
        }.keys(keys).onSelect { _ in }
          .tabBarStyle(style)
      }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()
    return graph.keyDeclarations().map { "\($0.declaration.key)" }
  }

  @Test
  func `the style never changes the keys`() {
    let counts = [TabBarKeys.brackets, .digits, .none].map { keys in
      let sets = [TabBarStyle.automatic, .underlined, .filled].map {
        declared(keys, style: $0)
      }
      #expect(Set(sets).count == 1)
      return sets[0].count
    }
    #expect(counts == [2, 3, 0])
  }

  @Test
  func `the brackets step through the rows of a group's menu as entries of their own`() {
    let items = [
      Text("Home").tag("home"),
      Text("Docs").tag("docs").menu {
        Text("Guide").tag("guide")
        Text("API").tag("api")
      },
      Text("Logs").tag("logs"),
    ]
    func next(from id: String) -> DescriptionValue? {
      tabBarControl(items, selection: id, keys: .brackets).declaredKeys[1].event.value
    }

    #expect(
      ["home", "guide", "api", "logs"].map(next)
        == ["guide", "api", "logs", "home"].map(DescriptionValue.string))
  }

  @Test
  func `the brackets go all the way round past a menu whose first row is its entry`() {
    var place = Place.deploys
    let graph = ViewGraph(
      root: {
        TabBar(selection: Binding(get: { place }, set: { place = $0 })) {
          for option in Self.places {
            option
          }
        }
      }, size: TerminalSize(columns: 60, rows: 8))
    func steps(_ key: InputEvent) -> [Place] {
      Place.allCases.map { _ in
        graph.update()
        graph.layoutIfNeeded()
        _ = graph.dispatch(key)
        return place
      }
    }

    #expect(steps(next) == [.pods, .hooks, .secrets, .last, .deploys])
    #expect(steps(previous) == [.last, .secrets, .hooks, .pods, .deploys])
  }

  @Test
  func `a value an entry shares with a row of its menu is the row's`() {
    let graph = ViewGraph(
      root: {
        TabBar(selection: Place.secrets) {
          Text("Settings").tag(Place.secrets).menu {
            Text("Hooks").tag(.hooks)
            Text("Secrets").tag(.secrets)
          }
        }.open(.secrets).onSelect { _ in }
      }, size: TerminalSize(columns: 60, rows: 8))
    graph.layoutIfNeeded()
    let bar = graph.diagnostics.nodes.first { $0.viewDescription?.role == "nav" }

    #expect(bar?.viewDescription?.props["active"] == .string("Secrets"))
    #expect(bar?.viewDescription?.props["open"] == .string("Settings"))
    #expect(bar?.viewState["cursor"] == .string("Secrets"))
    #expect(drawnRows(graph, columns: 60).contains { $0.contains("▌ Secrets") })
  }

  @Test
  func `the nearest of two bars to the focus takes a key both want, else the first`() {
    var chosen: [String] = []
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          TabBar(selection: "files") {
            for option in pages {
              option
            }
          }.onSelect {
            chosen.append("first \($0)")
          }
          TabBar(selection: "files") {
            for option in pages {
              option
            }
          }.onSelect {
            chosen.append("second \($0)")
          }
        }
      }, size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(next)

    #expect(chosen == ["first commits"])
  }

  @Test
  func `a binding is written with the value its entry has`() {
    var page = Page.files
    let graph = ViewGraph(
      root: {
        TabBar(selection: Binding(get: { page }, set: { page = $0 })) {
          Text("Files").tag(.files)
          Text("Log").tag(.log)
        }
      }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()
    _ = graph.dispatch(next)

    #expect(page == .log)
  }

  @Test
  func `a constant binding shows a bar that takes no key and no pointer`() {
    let graph = ViewGraph(
      root: {
        TabBar(selection: .constant("files")) {
          for option in pages {
            option
          }
        }.onSelect { _ in }
      }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()

    #expect(graph.keyDeclarations().isEmpty)
    #expect(graph.pointerInterest.isEmpty)
  }
}

@MainActor
@Suite
struct `What a host is sent for a tab bar` {
  /// The element of a bar of `items`: its role, read from the frame.
  private func role(
    _ items: [Choice<String>], style: TabBarStyle = .automatic
  ) -> [String] {
    let graph = ViewGraph(
      root: {
        TabBar(selection: "files") {
          for option in items {
            option
          }
        }.tabBarStyle(style)
      },
      size: TerminalSize(columns: 80, rows: 8))
    graph.layoutIfNeeded()
    return graph.diagnostics.nodes.compactMap(\.viewDescription?.role)
      .filter { ["nav", "tabs"].contains($0) }
  }

  @Test
  func `plain and counted entries are tabs`() {
    #expect(role(pages) == ["tabs"])
    #expect(role(pages, style: .underlined) == ["tabs"])
  }

  @Test
  func `an icon, a menu or the filled style makes it navigation`() {
    let icon = [Text("Files").tag("files").icon(.folder)]
    let menu = [
      Text("Files").tag("files").menu {
        Text("Log").tag("log")
      }
    ]
    #expect(role(icon) == ["nav"])
    #expect(role(menu, style: .underlined) == ["nav"])
    #expect(role(pages, style: .filled) == ["nav"])
  }

  @Test
  func `entries with one label are told apart by their values, and keep their names`()
    throws
  {
    let app = NumberedApp()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 80, rows: 4))
    graph.layoutIfNeeded()
    func send() {
      Step.run(app, graph: graph, event: next, isolation: MainActor.shared)
    }
    func active() throws -> String? {
      guard
        case .string(let id)? = try barNode(in: graph).viewDescription?.props["selection"]
      else { return nil }
      return id
    }

    send()
    #expect(app.selection == 2)
    #expect(try active() == "Logs 2")

    // The entry keeps the text it was sent as when the one before it leaves.
    app.items.removeFirst()
    graph.update()
    graph.layoutIfNeeded()
    #expect(try active() == "Logs 2")

    send()
    #expect(app.selection == 3)
  }
}
