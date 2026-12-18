import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let underlineItems = [
  TabsItem("Files", id: "files"),
  TabsItem(
    Spans([TextSpan("Commits "), TextSpan("12", tokens: [.muted])]), id: "commits"),
  TabsItem("Checks", id: "checks"),
]

private let segmentItems = [
  TabsItem("All", id: "all"), TabsItem("Failed", id: "failed"),
  TabsItem("Running", id: "running"),
]

/// An underline strip no handler reads, and the keys that reach the program instead.
@MainActor
private final class UnreadTabsApp: @MainActor Application {
  private(set) var applied: [InputEvent] = []

  var body: some View {
    Tabs(underlineItems, selection: "files").variant(.underline)
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// The page's strips: an underlined strip and the segmented filter under it, the program
/// holding the active tab and every id a key or a click picked.
@MainActor
private final class TabsApp: @MainActor Application {
  var selection: String?
  var picked: [String] = []
  let showsUnderline: Bool
  let showsSegments: Bool
  let looks: KindLooks

  var body: some View {
    Col(spacing: .sm) {
      if showsUnderline {
        Tabs(underlineItems, selection: selection)
          .variant(.underline)
          .onSelect {
            self.picked.append($0)
            self.selection = $0
          }
      }
      if showsSegments {
        Tabs(segmentItems, selection: "failed")
          .variant(.segmented)
      }
    }
    .environment(\.kindLooks, looks)
  }

  init(
    selection: String? = "files", showsUnderline: Bool = true,
    showsSegments: Bool = false, looks: KindLooks = KindLooks()
  ) {
    self.selection = selection
    self.showsUnderline = showsUnderline
    self.showsSegments = showsSegments
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}
}

private let next = listKey("]")
private let previous = listKey("[")

@MainActor
private func tabsNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "tabs" })
}

/// The active tab the first strip states in the frame the graph emitted.
@MainActor
private func framedActive(in graph: ViewGraph) throws -> String? {
  guard
    case .string(let id)? = try tabsNode(in: graph).viewDescription?.props["selection"]
  else {
    return nil
  }
  return id
}

@MainActor
private func makeGraph(for app: TabsApp, columns: Int = 80, rows: Int = 4) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Tabs kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("default-80", 80), ("default-40", 40)])
  func `the default state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(
      kind: "tabs", id: id, columns: columns
    ) { TabsApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("default-step-1-80", 80), ("default-step-1-40", 40)])
  func `after the key that picks the next tab the underline is under it`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "tabs", id: id, columns: columns, keys: [next]
    ) { TabsApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("segmented-80", 80), ("segmented-40", 40)])
  func `the segmented state is the page's wireframe`(id: String, columns: Int)
    async throws
  {
    let difference = try await listDifference(
      kind: "tabs", id: id, columns: columns
    ) { TabsApp(showsUnderline: false, showsSegments: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "tabs", id: id, columns: columns
    ) { TabsApp(showsSegments: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the strips in ASCII are the page's wireframe`() async throws {
    let difference = try await listDifference(
      kind: "tabs", id: "ascii-40", columns: 40, profile: listProbeASCII
    ) { TabsApp(showsSegments: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Colour degradation

  @Test
  func `without colour the active tab keeps its bold label and its heavy line`()
    async throws
  {
    let screen = try await listScreen(
      of: { TabsApp() }, columns: 40, rows: 2, profile: listNoColour)
    let grid = try screen.styledGridText()

    #expect(grid.contains("━━━━━━━────"))
    #expect(grid.contains("bold"))
  }

  @Test
  func `without colour the selected segment is reversed and bold between its caps`()
    async throws
  {
    let screen = try await listScreen(
      of: { TabsApp(showsUnderline: false, showsSegments: true) }, columns: 40, rows: 1,
      profile: listNoColour)
    let grid = try screen.styledGridText()

    #expect(grid.contains("▐Failed▌"))
    #expect(grid.contains("reverse"))
  }

  // MARK: Narrow strips

  @Test
  func `a narrow strip drops tabs from the end and never the active one`() {
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: 0, within: 19) == [0, 1])
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: 0, within: 18) == [0])
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: 2, within: 15) == [0, 2])
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: 2, within: 3) == [2])
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: nil, within: 20) == [0, 1])
    #expect(TabsStrip.kept(widths: [7, 12, 8], active: 1, within: 99) == [0, 1, 2])
  }

  @Test
  func `a strip too narrow for its tabs draws the tabs that stay whole`() async throws {
    let screen = try await listScreen(
      of: { TabsApp(selection: "checks") }, columns: 20, rows: 2)
    let rows = screen.textRows

    #expect(rows[0].hasPrefix(" Files  Checks"))
    #expect(!rows[0].contains("Commits"))
    #expect(rows[1].hasPrefix("───────━━━━━━━━"))
  }

  // MARK: Keys and described events end in equal models

  @Test
  func `the keys and the described events they send end in equal models`() throws {
    let byKey = TabsApp(selection: "files")
    let keyGraph = makeGraph(for: byKey)
    let byEvent = TabsApp(selection: "files")
    let eventGraph = makeGraph(for: byEvent)
    let tabs = try tabsNode(in: eventGraph)

    var keyFrames: [String?] = []
    for event in [next, next, next, previous] {
      Step.run(byKey, graph: keyGraph, event: event, isolation: MainActor.shared)
      keyFrames.append(try framedActive(in: keyGraph))
    }
    var eventFrames: [String?] = []
    for id in ["commits", "checks", "files", "checks"] {
      try Step.deliver(
        DescribedEvent(name: "select", value: .string(id)), to: tabs.identity,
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
  func `a strip with no active tab picks the first on next and the last on previous`() {
    let strip = Tabs(underlineItems, selection: nil).onSelect { _ in }

    #expect(
      strip.keyBindings.map(\.event) == [
        DescribedEvent(name: "select", value: .string("checks")),
        DescribedEvent(name: "select", value: .string("files")),
      ])
  }

  @Test
  func `an underline strip declares its keys and a segmented strip declares none`() {
    let underline = Tabs(underlineItems, selection: "files").onSelect { _ in }
    #expect(underline.keyBindings.count == 2)
    #expect(underline.variant(.underline).keyBindings.count == 2)
    #expect(
      Tabs(segmentItems, selection: "all").variant(.segmented).onSelect { _ in }
        .keyBindings.isEmpty)
    #expect(!underline.takesFocus)
  }

  @Test
  func
    `a strip the program does not read declares no key and leaves them to the program`()
  {
    let app = UnreadTabsApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 2))
    graph.layoutIfNeeded()

    let disposition = Step.run(
      app, graph: graph, event: next, isolation: MainActor.shared)

    #expect(Tabs(underlineItems, selection: "files").keyBindings.isEmpty)
    #expect(graph.keyDeclarations().isEmpty)
    #expect(disposition == .ignored)
    #expect(app.applied == [next])
  }

  @Test
  func `a segmented strip leaves the keys to the program`() {
    let app = TabsApp(showsUnderline: false, showsSegments: true)
    let graph = makeGraph(for: app, rows: 1)

    let disposition = Step.run(
      app, graph: graph, event: next, isolation: MainActor.shared)

    #expect(disposition == .ignored)
    #expect(app.picked.isEmpty)
  }

  // MARK: Pointer

  @Test
  func `a click on a tab picks it, the active one included, and the hairline picks none`()
    throws
  {
    let byClick = TabsApp(selection: "files")
    let clickGraph = makeGraph(for: byClick)

    let commits = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 10, row: 0),
      isolation: MainActor.shared)
    let hairline = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 10, row: 1),
      isolation: MainActor.shared)
    let active = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 8, row: 0),
      isolation: MainActor.shared)
    let beyond = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 40, row: 0),
      isolation: MainActor.shared)

    #expect(commits == .handled)
    #expect(hairline == .ignored)
    #expect(active == .handled)
    #expect(beyond == .ignored)
    #expect(byClick.picked == ["commits", "commits"])
    #expect(try framedActive(in: clickGraph) == "commits")
  }

  @Test
  func `a click on a tab sends what the key that picks it sends`() {
    let strip = Tabs(underlineItems, selection: "files").onSelect { _ in }
    let size = TerminalSize(columns: 80, rows: 2)
    let click = PointerEvent(
      kind: .press(.left), position: TerminalPosition(column: 10, row: 0), size: size,
      charset: .unicode)

    #expect(strip.describedEvent(for: click) == strip.keyBindings[1].event)
  }

  // MARK: The active tab mark

  @Test
  func `the chip look is one row with the label solid behind it`() async throws {
    var looks = KindLooks()
    looks.tabsMark = .solidChip
    let screen = try await listScreen(
      of: { TabsApp(looks: looks) }, columns: 40, rows: 1)
    let grid = try screen.styledGridText()

    #expect(screen.textRows[0].hasPrefix(" Files  Commits 12  Checks"))
    #expect(grid.contains("bg=accent"))
    #expect(!grid.contains("━"))
  }
}
