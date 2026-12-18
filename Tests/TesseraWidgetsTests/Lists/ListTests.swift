import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The page's `default` state: five files filtered by `log`, capped at four rows, and under
/// them, when `showsEmpty`, a list with no rows that says why. The program owns the
/// selection and the list of activations.
@MainActor
private final class FilesApp: @MainActor Application {
  var selection: String?
  var activated: [String] = []
  let showsEmpty: Bool
  let fileIcon: IconName?

  var body: some View {
    Col(spacing: .sm) {
      List(selection: selection) {
        Item("session-log").detail("logs/session.log").value("2.1k").icon(fileIcon)
          .id("f1")
        Item("fix-login").detail("origin/fix-login").value("↑2").icon(.branch)
          .tone(.warning).id("f2")
        Item("catalog").detail("no remote").icon(.folder).disabled().id("f3")
        Item("release-log").detail("tags/v2.3.1").icon(.history).hint("cmd", "enter")
          .id("f4")
        Item("deploy-notes").detail("docs/deploy.md").icon(.file).id("f5")
      }
      .filter("log")
      .max(.lines(4))
      .onSelect { self.selection = $0 }
      .onActivate { self.activated.append($0) }
      if showsEmpty {
        List {}
          .empty(TextSpan("No results for “zzz”", tokens: [.muted]))
      }
    }
  }

  init(selection: String? = "f2", showsEmpty: Bool = false, fileIcon: IconName? = .file) {
    self.selection = selection
    self.showsEmpty = showsEmpty
    self.fileIcon = fileIcon
  }

  func apply(_ event: InputEvent) {}
}

/// The page's `virtual` state: a log of eight steps drawn only in view, capped at half the
/// window, filtered by `fail`.
@MainActor
private final class LogApp: @MainActor Application {
  var selection: String?
  var activated: [String] = []

  var body: some View {
    List(selection: selection) {
      Item("step 1 · checkout").id("l1")
      Item("step 2 · install").id("l2")
      Item("step 3 · tests failed").id("l3")
      Item("step 4 · retry tests").id("l4")
      Item("step 5 · lint").id("l5")
      Item("step 6 · package").id("l6")
      Item("step 7 · upload").id("l7")
      Item("step 8 · notify").id("l8")
    }
    .virtual()
    .max(.fraction(0.5))
    .filter("fail")
    .onSelect { self.selection = $0 }
    .onActivate { self.activated.append($0) }
  }

  init(selection: String? = "l3") {
    self.selection = selection
  }

  func apply(_ event: InputEvent) {}
}

private let tab = listKey(.tab)
private let down = listKey(.down)
private let up = listKey(.up)

/// The selection the app's list states in the frame the graph emitted.
@MainActor
private func framedSelection(in graph: ViewGraph) -> String? {
  guard
    let list = graph.diagnostics.nodes.first(where: { $0.viewDescription?.role == "list" }
    ),
    case .string(let id)? = list.viewDescription?.props["selection"]
  else {
    return nil
  }
  return id
}

@MainActor
private func listNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "list" })
}

@MainActor
private func makeGraph<App: Application>(
  for app: App, columns: Int = 80, rows: Int = 6
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `List kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("default-80", 80), ("default-40", 40)])
  func `the default state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(
      kind: "list", id: id, columns: columns, keys: [tab]
    ) { FilesApp(showsEmpty: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // The ASCII wireframe draws `session-log` with no icon, while the icon catalog gives
  // `file` the ASCII form `[F]`; the wireframe is matched with that row's icon left out and
  // the catalog's form is held by the next test.
  @Test
  func `the default state in ASCII is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/list.md", "default-ascii-40")
    let screen = try await listScreen(
      of: { FilesApp(showsEmpty: true, fileIcon: nil) }, columns: 40,
      rows: wireframe.rowCount, profile: listProbeASCII, keys: [tab])
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("default-step-1-80", 80), ("default-step-1-40", 40)])
  func `after the keys that move to deploy-notes the list scrolls to show it`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "list", id: id, columns: columns, keys: [tab, down, down]
    ) { FilesApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("virtual-80", 80), ("virtual-40", 40)])
  func `the virtual state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(
      kind: "list", id: id, columns: columns, keys: [tab]
    ) { LogApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("virtual-step-1-80", 80), ("virtual-step-1-40", 40)])
  func `after four moves down the virtual list selects step 7 and nothing scrolls`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "list", id: id, columns: columns, keys: [tab, down, down, down, down]
    ) { LogApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [
    ("virtual-step-1-unfocused-80", 80), ("virtual-step-1-unfocused-40", 40),
  ])
  func `a list that does not have focus keeps its selection in the quiet roles`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "list", id: id, columns: columns
    ) { LogApp(selection: "l7") }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `in ASCII a file row takes the cells of the file icon's ASCII form`() async throws
  {
    let screen = try await listScreen(
      of: { FilesApp() }, columns: 40, rows: 4, profile: listProbeASCII, keys: [tab])

    #expect(screen.textRows[0].hasPrefix("  [F] session-log"))
  }

  // MARK: Colour degradation

  @Test
  func `without colour the focused fill is reverse video and the unfocused one is dim`()
    async throws
  {
    let focused = try await listScreen(
      of: { LogApp() }, columns: 30, rows: 8, profile: listNoColour, keys: [tab])
    let unfocused = try await listScreen(
      of: { LogApp() }, columns: 30, rows: 8, profile: listNoColour)

    let focusedStyle = try focused.styledGridText()
    let unfocusedStyle = try unfocused.styledGridText()
    #expect(focusedStyle.contains("reverse"))
    #expect(!unfocusedStyle.contains("reverse"))
    #expect(unfocusedStyle.contains("dim"))
  }

  // MARK: Keys

  @Test
  func `a key moves the selection over disabled rows and stops at the ends`() {
    let app = FilesApp(selection: "f2")
    let graph = makeGraph(for: app)
    var trail: [String?] = []
    for event in [tab, down, down, down, up, up, up, up] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      trail.append(app.selection)
    }

    #expect(trail == ["f2", "f4", "f5", "f5", "f4", "f2", "f1", "f1"])
  }

  @Test
  func `Home and End select the first and the last enabled row`() {
    let app = FilesApp(selection: "f4")
    let graph = makeGraph(for: app)

    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.end), isolation: MainActor.shared)
    let last = app.selection
    Step.run(app, graph: graph, event: listKey(.home), isolation: MainActor.shared)

    #expect(last == "f5")
    #expect(app.selection == "f1")
  }

  @Test
  func `with nothing selected down selects the first enabled row and Enter does nothing`()
  {
    let app = FilesApp(selection: nil)
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    let enter = Step.run(
      app, graph: graph, event: listKey(.enter), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: down, isolation: MainActor.shared)

    #expect(enter == .ignored)
    #expect(app.activated.isEmpty)
    #expect(app.selection == "f1")
  }

  @Test
  func `a list declares the keys its page lists, Enter only with a row selected`() {
    let list = List(selection: "a") { Item("a").id("a") }
    let empty = List(selection: nil) { Item("a").id("a") }

    let labels = list.keys.map(\.label)
    #expect(Set(labels) == ["move", "first", "last", "page", "open"])
    #expect(!empty.keys.map(\.label).contains("open"))
    #expect(list.takesFocus)
  }

  // MARK: Keys and described events end in equal models

  @Test
  func `the keys and the described events they send end in equal models`() throws {
    let byKey = FilesApp(selection: "f2")
    let keyGraph = makeGraph(for: byKey)
    let byEvent = FilesApp(selection: "f2")
    let eventGraph = makeGraph(for: byEvent)
    let list = try listNode(in: eventGraph)

    var keyFrames: [String?] = []
    for event in [tab, down, down, listKey(.enter)] {
      Step.run(byKey, graph: keyGraph, event: event, isolation: MainActor.shared)
      keyFrames.append(framedSelection(in: keyGraph))
    }
    var eventFrames: [String?] = []
    for event in [
      DescribedEvent(name: "select", value: .string("f4")),
      DescribedEvent(name: "select", value: .string("f5")),
      DescribedEvent(name: "activate", value: .string("f5")),
    ] {
      try Step.deliver(
        event, to: list.identity, graph: eventGraph, isolation: MainActor.shared)
      eventFrames.append(framedSelection(in: eventGraph))
    }

    #expect(byKey.selection == "f5")
    #expect(byKey.selection == byEvent.selection)
    #expect(byKey.activated == ["f5"])
    #expect(byKey.activated == byEvent.activated)
    #expect(keyFrames == [nil, "f4", "f5", "f5"].map { $0 ?? "f2" })
    #expect(Array(keyFrames.dropFirst()) == eventFrames)
  }

  @Test
  func `after each key the app's selection is the one the emitted frame states`() {
    let app = LogApp(selection: "l3")
    let graph = makeGraph(for: app, rows: 8)

    for event in [tab, down, down, up, listKey("j"), listKey("k"), listKey(.end)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      #expect(framedSelection(in: graph) == app.selection)
    }
    #expect(app.selection == "l8")
  }

  // MARK: Pointer

  @Test
  func `a click on a row selects it and a click on a disabled row is inert`() {
    let byClick = FilesApp(selection: "f2")
    let clickGraph = makeGraph(for: byClick)
    let byKey = FilesApp(selection: "f2")
    let keyGraph = makeGraph(for: byKey)

    let clicked = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 6, row: 3),
      isolation: MainActor.shared)
    let disabled = Step.run(
      byClick, graph: clickGraph, event: listClick(column: 6, row: 2),
      isolation: MainActor.shared)
    for event in [tab, down] {
      Step.run(byKey, graph: keyGraph, event: event, isolation: MainActor.shared)
    }

    #expect(clicked == .handled)
    #expect(disabled == .ignored)
    #expect(byClick.selection == "f4")
    #expect(byClick.selection == byKey.selection)
    #expect(clickGraph.focusedIdentity == keyGraph.focusedIdentity)
    #expect(framedSelection(in: clickGraph) == "f4")
  }

  @Test
  func
    `a double click describes select then activate for the row and the indicator none`()
  {
    let list = List(selection: "f3") {
      Item("one").id("f1")
      Item("two").id("f2")
      Item("three").id("f3")
    }
    .max(.lines(2))
    let size = TerminalSize(columns: 20, rows: 2)
    func press(_ column: Int, _ row: Int, count: Int) -> PointerEvent {
      PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column, row: row),
        size: size, clickCount: count)
    }

    #expect(
      list.describedEvent(for: press(3, 1, count: 1))
        == DescribedEvent(name: "select", value: .string("f3")))
    #expect(
      list.describedEvent(for: press(3, 1, count: 2))
        == DescribedEvent(name: "activate", value: .string("f3")))
    #expect(list.describedEvent(for: press(19, 1, count: 1)) == nil)
    #expect(list.describedEvent(for: press(3, 5, count: 1)) == nil)
  }

  // MARK: Rows the program passes

  @Test
  func `a selection that is among no row draws no bar and is never written back`()
    async throws
  {
    let app = FilesApp(selection: "nope")
    let screen = try await listScreen(
      of: { app }, columns: 40, rows: 4, keys: [tab])

    #expect(!screen.textRows.joined().contains("▌"))
    #expect(app.selection == "nope")
  }
}
