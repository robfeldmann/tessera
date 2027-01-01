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
  /// Whether the program takes the row the list sends as the selection.
  let follows: Bool

  var body: some View {
    VStack(spacing: .sm) {
      List(selection: selection) {
        Item("session-log").detail("logs/session.log").value("2.1k").icon(.file)
          .id("f1")
        Item("blog-feed").detail("origin/blog-feed").value("↑2").icon(.branch)
          .tone(.warning).id("f2")
        Item("catalog").detail("no remote").icon(.folder).disabled().id("f3")
        Item("release-log").detail("tags/v2.3.1").icon(.history).hint("cmd", "enter")
          .id("f4")
        Item("deploy-notes").detail("docs/deploy.md").icon(.file).id("f5")
      }
      .filter("log")
      .max(.lines(4))
      .onSelect { id in
        if self.follows {
          self.selection = id
        }
      }
      .onActivate { self.activated.append($0) }
      if showsEmpty {
        List {}
          .empty(TextSpan("No results for “zzz”", tokens: [.muted]))
      }
    }
  }

  init(selection: String? = "f2", showsEmpty: Bool = false, follows: Bool = true) {
    self.selection = selection
    self.showsEmpty = showsEmpty
    self.follows = follows
  }

  func apply(_ event: InputEvent) {}
}

/// The labels of the keys `list` declares once it has read its rows.
private func declaredLabels<Content: View>(of list: List<some Hashable, Content>)
  -> [String]
{
  var list = list
  list.reconcile(&list.viewState, isFocused: true)
  return list.keyBindings.map(\.label)
}

/// A list that no handler reads, and the keys that reach the program instead.
@MainActor
private final class UnreadListApp: @MainActor Application {
  private(set) var applied: [InputEvent] = []

  var body: some View {
    List(selection: "a") {
      Item("a").id("a")
      Item("b").id("b")
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// The page's `virtual` state: a log of eight steps drawn only in view, capped at half the
/// window, filtered by `fail`.
@MainActor
private final class LogApp: @MainActor Application {
  var selection: String?
  var activated: [String] = []
  var isInert = false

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
    .inert(isInert)
  }

  /// The program, with the list inert when `isInert` so that it never has focus.
  init(selection: String? = "l3", isInert: Bool = false) {
    self.selection = selection
    self.isInert = isInert
  }

  func apply(_ event: InputEvent) {}
}

/// Three rows, the middle one disabled, written out or given by a `ForEach`.
@MainActor
private final class RowsApp: @MainActor Application {
  var selection: String? = "a"
  let usesForEach: Bool

  var body: some View {
    List(selection: selection) {
      if usesForEach {
        ForEach(["a", "b", "c"], id: \.self) { id in
          Item("row \(id)").detail("detail \(id)").value(id).disabled(id == "b")
            .id(id)
        }
      } else {
        Item("row a").detail("detail a").value("a").id("a")
        Item("row b").detail("detail b").value("b").disabled().id("b")
        Item("row c").detail("detail c").value("c").id("c")
      }
    }
    .max(.lines(2))
    .onSelect { self.selection = $0 }
  }

  init(usesForEach: Bool) {
    self.usesForEach = usesForEach
  }

  func apply(_ event: InputEvent) {}
}

/// Six rows capped at three, `r1` selected, the program holding the selection and the
/// number of rows.
@MainActor
private final class WheelApp: @MainActor Application {
  var selection: String? = "r1"
  var count = 6

  var body: some View {
    List(selection: selection) {
      ForEach((1...count).map { "r\($0)" }, id: \.self) { id in
        Item("row \(id)").id(id)
      }
    }
    .max(.lines(3))
    .onSelect { self.selection = $0 }
  }

  func apply(_ event: InputEvent) {}
}

/// Six rows capped at three above two rows of text, in a scroll view with no binding.
@MainActor
private final class ScrolledListApp: @MainActor Application {
  var selection: String?

  var body: some View {
    ScrollView {
      VStack(spacing: .none) {
        List(selection: selection) {
          ForEach((1...6).map { "r\($0)" }, id: \.self) { id in
            Item("row \(id)").id(id)
          }
        }
        .max(.lines(3))
        .onSelect { self.selection = $0 }
        Text("end\nend")
      }
    }
  }

  init(selection: String? = "r1") {
    self.selection = selection
  }

  func apply(_ event: InputEvent) {}
}

/// Two lists of three rows, the program holding each one's selection.
@MainActor
private final class TwoListsApp: @MainActor Application {
  var first: String? = "a1"
  var second: String? = "b1"

  var body: some View {
    VStack(spacing: .none) {
      List(selection: first) {
        Item("row a1").id("a1")
        Item("row a2").id("a2")
        Item("row a3").id("a3")
      }
      .onSelect { self.first = $0 }
      List(selection: second) {
        Item("row b1").id("b1")
        Item("row b2").id("b2")
        Item("row b3").id("b3")
      }
      .onSelect { self.second = $0 }
    }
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

/// A list capped at three rows whose rows arrive after the program has chosen one.
@MainActor
private final class LateRowsApp: @MainActor Application {
  var selection: String? = "r9"
  var count = 0

  var body: some View {
    List(selection: selection) {
      ForEach((0..<count).map { "r\($0)" }, id: \.self) { id in
        Item("row \(id)").id(id)
      }
    }
    .max(.lines(3)).onSelect { self.selection = $0 }
  }

  func apply(_ event: InputEvent) {}
}

/// Ten rows named `r1` to `r10` under `extra` rows that arrive above them, capped at `lines`,
/// the program holding the selection.
@MainActor
private final class CappedApp: @MainActor Application {
  var selection: String?
  var lines: Int
  var extra = 0

  var body: some View {
    List(selection: selection) {
      ForEach(
        ((0..<extra).map { "x\($0)" }) + ((1...10).map { "r\($0)" }), id: \.self
      ) { id in
        Item("row \(id)").id(id)
      }
    }
    .max(.lines(lines))
    .onSelect { self.selection = $0 }
  }

  init(selection: String?, lines: Int) {
    self.selection = selection
    self.lines = lines
  }

  func apply(_ event: InputEvent) {}
}

/// Whether the list of `graph` last scrolled by the wheel, as the graph describes its state.
@MainActor
private func wheeled(in graph: ViewGraph) throws -> DescriptionValue? {
  try listNode(in: graph).viewState["wheeled"]
}

/// Three rows, the program holding the selection and the rows it activated.
@MainActor
private final class ThreeRowsApp: @MainActor Application {
  var selection: String? = "a"
  var activated: [String] = []

  var body: some View {
    List(selection: selection) {
      Item("row a").id("a")
      Item("row b").id("b")
      Item("row c").id("c")
    }
    .onSelect { self.selection = $0 }.onActivate { self.activated.append($0) }
  }

  func apply(_ event: InputEvent) {}
}

/// A list of rows capped at five, virtual or not.
@MainActor
private final class LongListApp: @MainActor Application {
  var selection: String? = "r0"
  var count: Int
  let isVirtual: Bool

  var body: some View {
    List(selection: selection) {
      ForEach((0..<count).map { "r\($0)" }, id: \.self) { id in
        Item("row \(id)").id(id)
      }
    }
    .max(.lines(5))
    .virtual(isVirtual)
    .onSelect { self.selection = $0 }
  }

  init(isVirtual: Bool, count: Int = 3_000) {
    self.isVirtual = isVirtual
    self.count = count
  }

  func apply(_ event: InputEvent) {}
}

/// How far the list is scrolled, as the graph describes the node's state.
@MainActor
private func scrolled(in graph: ViewGraph) throws -> DescriptionValue? {
  try listNode(in: graph).viewState["scroll"]
}

/// A turn of the wheel over the list's first rows.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 3, row: 1)))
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
      kind: "list", id: id, columns: columns
    ) { FilesApp(showsEmpty: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the default state in ASCII is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/list.md", "default-ascii-40")
    let screen = try await listScreen(
      of: { FilesApp(showsEmpty: true) }, columns: 40,
      rows: wireframe.rowCount, profile: listProbeASCII)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true
    ).map { "default-ascii-40: \($0)" }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `rows given by a ForEach draw as the written-out rows do`() async throws {
    let keys = [tab, down]
    let written = try await listScreen(
      of: { RowsApp(usesForEach: false) }, columns: 40, rows: 3, keys: keys)
    let generated = try await listScreen(
      of: { RowsApp(usesForEach: true) }, columns: 40, rows: 3, keys: keys)

    #expect(try generated.styledGridText() == written.styledGridText())
    #expect(try generated.styledGridText().contains("row c"))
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
    ) { LogApp(selection: "l7", isInert: true) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Colour degradation

  @Test
  func `without colour the focused fill is reverse video and the unfocused one is dim`()
    async throws
  {
    let focused = try await listScreen(
      of: { LogApp() }, columns: 30, rows: 8, profile: listNoColour, keys: [tab])
    let unfocused = try await listScreen(
      of: { LogApp(isInert: true) }, columns: 30, rows: 8, profile: listNoColour)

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
  func
    `k and j move the selection as the arrows do, and g and G go where Home and End do`()
  {
    let app = FilesApp(selection: "f4")
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    var trail: [String?] = []
    for character: Character in ["j", "k", "G", "g"] {
      Step.run(
        app, graph: graph, event: listKey(character), isolation: MainActor.shared)
      trail.append(app.selection)
    }

    #expect(trail == ["f5", "f4", "f5", "f1"])
  }

  @Test
  func `the legend lists the arrows of a list and not the letters that stand for them`() {
    let app = FilesApp(selection: "f4")
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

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
  func `with nothing selected focus selects the first enabled row and down the next`() {
    let app = FilesApp(selection: nil)
    let graph = makeGraph(for: app)

    #expect(app.selection == "f1")

    Step.run(app, graph: graph, event: down, isolation: MainActor.shared)

    #expect(app.selection == "f2")
  }

  @Test
  func `with nothing selected Enter does nothing`() {
    let app = FilesApp(selection: nil, follows: false)
    let graph = makeGraph(for: app)

    let enter = Step.run(
      app, graph: graph, event: listKey(.enter), isolation: MainActor.shared)

    #expect(enter == .ignored)
    #expect(app.activated.isEmpty)
    #expect(app.selection == nil)
  }

  @Test
  func `a focused list declares the keys its page lists, Enter only with a row selected`()
  {
    var list = List(selection: "a") {
      Item("a").id("a")
      Item("b").id("b")
    }
    .max(.lines(1))
    .onSelect { _ in }
    .onActivate { _ in }
    var empty = List(selection: nil as String?) { Item("a").id("a") }
      .onSelect { _ in }
      .onActivate { _ in }
    list.reconcile(&list.viewState, isFocused: true)
    empty.reconcile(&empty.viewState, isFocused: true)

    let labels = list.keyBindings.map(\.label)
    #expect(Set(labels) == ["move", "first", "last", "page", "open"])
    #expect(!empty.keyBindings.map(\.label).contains("open"))
    #expect(list.takesFocus)
  }

  @Test
  func `a list declares Enter only when the program reads an activation`() {
    let unread = List(selection: "a") { Item("a").id("a") }.onSelect { _ in }
    let read = unread.onActivate { _ in }

    #expect(!declaredLabels(of: unread).contains("open"))
    #expect(declaredLabels(of: unread).contains("move"))
    #expect(declaredLabels(of: read).contains("open"))
  }

  @Test
  func
    `a list declares the keys that move the selection only while the program reads it`()
  {
    let unread = List(selection: "a") {
      Item("a").id("a")
      Item("b").id("b")
    }
    .max(.lines(1))

    #expect(Set(declaredLabels(of: unread)) == ["scroll"])
    #expect(Set(declaredLabels(of: unread.onActivate { _ in })) == ["scroll", "open"])
    #expect(!declaredLabels(of: unread.onSelect { _ in }).contains("scroll"))
    #expect(declaredLabels(of: unread.onSelect { _ in }).contains("move"))
  }

  @Test
  func `Enter and the arrows on a list the program does not read go to the program`() {
    let app = UnreadListApp()
    let graph = makeGraph(for: app)

    let enter = Step.run(
      app, graph: graph, event: listKey(.enter), isolation: MainActor.shared)
    let arrow = Step.run(app, graph: graph, event: down, isolation: MainActor.shared)

    #expect(enter == .ignored)
    #expect(arrow == .ignored)
    #expect(app.applied == [listKey(.enter), down])
    #expect(graph.keyDeclarations().isEmpty)
  }

  @Test
  func `a list that fits its rows declares no page keys`() {
    var list = List(selection: "a") {
      Item("a").id("a")
      Item("b").id("b")
    }
    .onSelect { _ in }
    list.reconcile(&list.viewState, isFocused: true)

    #expect(!list.keyBindings.map(\.label).contains("page"))
    #expect(list.keyBindings.map(\.label).contains("move"))
  }

  @Test
  func `a list is offered the keys only while it has focus`() {
    let app = TwoListsApp()
    let graph = makeGraph(for: app)
    let j = listKey(.character("j"))

    // The first list has focus at launch: it takes `j` and the arrows, the second does not.
    Step.run(app, graph: graph, event: j, isolation: MainActor.shared)
    #expect(app.first == "a2")
    #expect(app.second == "b1")
    Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    #expect(app.first == "a3")
    #expect(app.second == "b1")

    // Focus on the second: the first leaves `j` and the arrows to the screen.
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: j, isolation: MainActor.shared)
    #expect(app.first == "a3")
    #expect(app.second == "b2")
    Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    #expect(app.first == "a3")
    #expect(app.second == "b3")
  }

  @Test
  func `a selection set before its row exists scrolls into view once the row appears`()
    throws
  {
    let app = LateRowsApp()
    let graph = makeGraph(for: app, rows: 3)
    #expect(try scrolled(in: graph) == .integer(0))

    app.count = 12
    graph.update()
    graph.layoutIfNeeded()

    #expect(try scrolled(in: graph) == .integer(7))
  }

  @Test
  func `two presses in quick succession on a row select it and then activate it`() {
    let app = ThreeRowsApp()
    let graph = makeGraph(for: app, rows: 3)
    let press = listClick(column: 3, row: 1)

    Step.run(
      app, graph: graph, event: press, time: .milliseconds(1_000),
      isolation: MainActor.shared)
    #expect(app.selection == "b")
    #expect(app.activated.isEmpty)

    Step.run(
      app, graph: graph, event: press, time: .milliseconds(1_100),
      isolation: MainActor.shared)
    #expect(app.selection == "b")
    #expect(app.activated == ["b"])

    Step.run(
      app, graph: graph, event: press, time: .milliseconds(9_000),
      isolation: MainActor.shared)
    #expect(app.activated == ["b"])
  }

  @Test
  func `a list whose selected row goes away shows the row it selects instead`()
    throws
  {
    let app = LongListApp(isVirtual: false, count: 40)
    let graph = makeGraph(for: app, rows: 5)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.end), isolation: MainActor.shared)
    #expect(app.selection == "r39")
    #expect(try scrolled(in: graph) == .integer(35))

    app.count = 10
    graph.update()
    graph.layoutIfNeeded()
    #expect(app.selection == "r9")
    #expect(try scrolled(in: graph) == .integer(5))

    app.count = 40
    graph.update()
    graph.layoutIfNeeded()
    #expect(try scrolled(in: graph) == .integer(5))
  }

  @Test
  func `the state shows the content, the viewport, and the row the selection is on`()
    throws
  {
    let app = LongListApp(isVirtual: false, count: 40)
    let graph = makeGraph(for: app, rows: 5)
    let fresh = try listNode(in: graph).viewState
    #expect(fresh["content"] == .integer(40))
    #expect(fresh["viewport"] == .integer(5))
    #expect(fresh["viewportLine"] == .integer(0))
    #expect(fresh["selectedRow"] == .integer(0))

    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.end), isolation: MainActor.shared)

    let end = try listNode(in: graph).viewState
    #expect(end["scroll"] == .integer(35))
    #expect(end["content"] == .integer(40))
    #expect(end["viewport"] == .integer(5))
    #expect(end["selectedRow"] == .integer(39))
  }

  @Test
  func `a list builds only the rows in view and follows the selection`() throws {
    let app = LongListApp(isVirtual: false)
    let graph = makeGraph(for: app, rows: 5)
    #expect(graph.diagnostics.nodes.count < 100)

    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey(.end), isolation: MainActor.shared)

    #expect(app.selection == "r2999")
    #expect(try scrolled(in: graph) == .integer(2_995))
    #expect(graph.diagnostics.nodes.count < 100)
    #expect(framedSelection(in: graph) == "r2999")
    #expect(graph.diagnostics.nodes.contains { $0.viewDescription?.label == "row r2999" })
    #expect(!graph.diagnostics.nodes.contains { $0.viewDescription?.label == "row r0" })
  }

  @Test
  func `a virtual list and one that is not end in equal models over every input`() throws
  {
    let plain = LongListApp(isVirtual: false, count: 40)
    let plainGraph = makeGraph(for: plain, rows: 5)
    let virtual = LongListApp(isVirtual: true, count: 40)
    let virtualGraph = makeGraph(for: virtual, rows: 5)

    func same(_ step: String) throws {
      #expect(plain.selection == virtual.selection, "\(step)")
      #expect(
        try scrolled(in: plainGraph) == scrolled(in: virtualGraph), "\(step)")
      #expect(
        framedSelection(in: plainGraph) == framedSelection(in: virtualGraph), "\(step)")
      #expect(
        plainGraph.diagnostics.nodes.map { $0.viewDescription?.label }
          == virtualGraph.diagnostics.nodes.map { $0.viewDescription?.label }, "\(step)")
    }

    let steps: [(String, InputEvent?, Int?)] = [
      ("tab", tab, nil), ("down", down, nil), ("page down", listKey(.pageDown), nil),
      ("page down again", listKey(.pageDown), nil), ("end", listKey(.end), nil),
      ("page up", listKey(.pageUp), nil), ("home", listKey(.home), nil),
      ("wheel down", wheel(.down), nil), ("wheel down again", wheel(.down), nil),
      ("click", listClick(column: 3, row: 2), nil), ("grow", nil, 90),
      ("end after growing", listKey(.end), nil), ("shrink", nil, 12),
      ("page up after shrinking", listKey(.pageUp), nil), ("shrink more", nil, 3),
      ("down", down, nil), ("grow again", nil, 40), ("up", up, nil),
    ]
    for (step, event, count) in steps {
      for (app, graph) in [(plain, plainGraph), (virtual, virtualGraph)] {
        if let event {
          Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
        } else if let count {
          app.count = count
          graph.update()
          graph.layoutIfNeeded()
        }
      }
      try same(step)
    }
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
    #expect(try scrolled(in: keyGraph) == scrolled(in: eventGraph))
    #expect(try listNode(in: keyGraph).viewState == listNode(in: eventGraph).viewState)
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
    var list = List(selection: "f3") {
      Item("one").id("f1")
      Item("two").id("f2")
      Item("three").id("f3")
    }
    .max(.lines(2))
    .onSelect { _ in }
    .onActivate { _ in }
    list.reconcile(&list.viewState, isFocused: true)
    list.viewState.scroll = ListScroll(offset: 1)
    let size = TerminalSize(columns: 20, rows: 2)
    func press(_ column: Int, _ row: Int, count: Int) -> PointerEvent {
      PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column, row: row),
        size: size, clickCount: count, charset: .unicode)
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

  // MARK: The scroll the list keeps

  @Test
  func `the wheel scrolls three rows a notch, clamped, and leaves the selection`() throws
  {
    let app = WheelApp()
    let graph = makeGraph(for: app, rows: 4)
    var trail: [DescriptionValue?] = []
    for event in [wheel(.down), wheel(.down), wheel(.down), wheel(.up), wheel(.up)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      trail.append(try scrolled(in: graph))
    }

    #expect(trail == [.integer(3), .integer(3), .integer(3), .integer(0), .integer(0)])
    #expect(app.selection == "r1")
    #expect(framedSelection(in: graph) == "r1")
  }

  @Test
  func `a list ignores a turn of the wheel that moves no row`() throws {
    let app = WheelApp()
    let graph = makeGraph(for: app, rows: 4)

    let atTop = Step.run(
      app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    let atEnd = Step.run(
      app, graph: graph, event: wheel(.down), isolation: MainActor.shared)

    #expect(atTop == .ignored)
    #expect(atEnd == .ignored)
    #expect(try scrolled(in: graph) == .integer(3))
  }

  @Test
  func `a turn at the end of a list leaves what the wheel last did`() throws {
    let app = WheelApp()
    app.selection = "r2"
    let graph = makeGraph(for: app, rows: 4)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    // Four rows end three rows down at one, which shows `r2` the wheel scrolled away.
    app.count = 4
    graph.update()
    graph.layoutIfNeeded()

    let atEnd = Step.run(
      app, graph: graph, event: wheel(.down), isolation: MainActor.shared)

    #expect(atEnd == .ignored)
    #expect(try scrolled(in: graph) == .integer(1))
    #expect(try wheeled(in: graph) == .bool(true))
  }

  @Test
  func `a list at its last row passes a turn to the scroll view that holds it`() throws {
    let app = ScrolledListApp()
    let graph = makeGraph(for: app, rows: 4)
    func outer() -> DescriptionValue? {
      let node = graph.diagnostics.nodes.first {
        $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
      }
      return node?.viewState["scroll"]
    }

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    let outerAfterList = outer()
    let disposition = Step.run(
      app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(outerAfterList == .integer(0))
    #expect(disposition == .handled)
    #expect(try scrolled(in: graph) == .integer(3))
    #expect(outer() == .integer(1))
  }

  @Test
  func `a list's arrows move its row inside a scroll view and pass on at its ends`()
    throws
  {
    let app = ScrolledListApp(selection: "r5")
    let graph = makeGraph(for: app, rows: 4)
    func outer() -> DescriptionValue? {
      let node = graph.diagnostics.nodes.first {
        $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
      }
      return node?.viewState["scroll"]
    }
    func press(_ event: InputEvent) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
    press(tab)

    press(down)
    let atLastRow = (app.selection, outer())
    press(down)
    let pastLastRow = (app.selection, outer())
    let legendAtEnd = KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
    press(up)
    let backUp = (app.selection, outer())
    for _ in 0..<4 { press(up) }
    let atFirstRow = (app.selection, outer())
    press(up)
    let pastFirstRow = (app.selection, outer())

    #expect(atLastRow.0 == "r6" && atLastRow.1 == .integer(0))
    #expect(pastLastRow.0 == "r6" && pastLastRow.1 == .integer(1))
    #expect(legendAtEnd.contains("move"))
    #expect(backUp.0 == "r5" && backUp.1 == .integer(1))
    // The list's top line sits under the page's first row: choosing `r1` brings it back.
    #expect(atFirstRow.0 == "r1" && atFirstRow.1 == .integer(0))
    #expect(pastFirstRow.0 == "r1" && pastFirstRow.1 == .integer(0))
  }

  @Test
  func `a key at the last row brings back a selection the wheel scrolled away`() throws {
    let app = ScrolledListApp(selection: "r6")
    let graph = makeGraph(for: app, rows: 4)
    func outer() -> DescriptionValue? {
      let node = graph.diagnostics.nodes.first {
        $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
      }
      return node?.viewState["scroll"]
    }
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    let hidden = try (scrolled(in: graph), wheeled(in: graph))

    let first = Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    graph.layoutIfNeeded()
    let shown = try (scrolled(in: graph), wheeled(in: graph), outer())
    let second = Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(hidden.0 == .integer(0) && hidden.1 == .bool(true))
    #expect(first == .handled)
    #expect(shown.0 == .integer(3) && shown.1 == .bool(false) && shown.2 == .integer(0))
    #expect(second == .handled)
    #expect(try scrolled(in: graph) == .integer(3))
    #expect(outer() == .integer(1))
    #expect(app.selection == "r6")
  }

  @Test
  func `the wheel and the described scroll it sends end in equal models`() throws {
    let byWheel = WheelApp()
    let wheelGraph = makeGraph(for: byWheel, rows: 4)
    let byEvent = WheelApp()
    let eventGraph = makeGraph(for: byEvent, rows: 4)
    let list = try listNode(in: eventGraph)

    Step.run(byWheel, graph: wheelGraph, event: wheel(.down), isolation: MainActor.shared)
    try Step.deliver(
      DescribedEvent(name: "scroll", value: .integer(3)), to: list.identity,
      graph: eventGraph, isolation: MainActor.shared)

    #expect(try listNode(in: wheelGraph).viewState == listNode(in: eventGraph).viewState)
    #expect(byWheel.selection == byEvent.selection)
    #expect(try scrolled(in: wheelGraph) == .integer(3))
  }

  @Test
  func `a click on a scrolled list selects the row under the pointer`() throws {
    let app = WheelApp()
    let graph = makeGraph(for: app, rows: 4)

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    Step.run(
      app, graph: graph, event: listClick(column: 3, row: 1), isolation: MainActor.shared)

    #expect(app.selection == "r5")
    #expect(try scrolled(in: graph) == .integer(3))
  }

  @Test
  func `only a selection the program moves scrolls the list, not a plain update`()
    throws
  {
    let app = WheelApp()
    let graph = makeGraph(for: app, rows: 4)

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: listKey("x"), isolation: MainActor.shared)
    let afterUnrelated = try scrolled(in: graph)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    for _ in 0..<5 {
      Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    }

    #expect(afterUnrelated == .integer(3))
    #expect(app.selection == "r6")
    #expect(try scrolled(in: graph) == .integer(3))
    Step.run(app, graph: graph, event: listKey(.home), isolation: MainActor.shared)
    #expect(app.selection == "r1")
    #expect(try scrolled(in: graph) == .integer(0))
  }

  @Test
  func `rows that shrink under the scroll leave it on the last rows`() throws {
    let app = WheelApp()
    let graph = makeGraph(for: app, rows: 4)

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    app.count = 4
    Step.run(app, graph: graph, event: listKey("x"), isolation: MainActor.shared)

    #expect(try scrolled(in: graph) == .integer(1))
  }

  @Test
  func
    `a list whose cap shrinks scrolls the selection into view unless the wheel moved it`()
    throws
  {
    let app = CappedApp(selection: "r4", lines: 5)
    let graph = makeGraph(for: app, rows: 8)
    #expect(try scrolled(in: graph) == .integer(0))

    app.lines = 3
    graph.update()
    graph.layoutIfNeeded()
    #expect(try scrolled(in: graph) == .integer(1))

    let wheeledApp = CappedApp(selection: "r1", lines: 5)
    let wheeledGraph = makeGraph(for: wheeledApp, rows: 8)
    Step.run(
      wheeledApp, graph: wheeledGraph, event: wheel(.down), isolation: MainActor.shared)
    #expect(try wheeled(in: wheeledGraph) == .bool(true))
    wheeledApp.lines = 3
    wheeledGraph.update()
    wheeledGraph.layoutIfNeeded()

    #expect(try scrolled(in: wheeledGraph) == .integer(3))
    #expect(wheeledApp.selection == "r1")
  }

  @Test
  func
    `rows that arrive above the selection scroll it into view unless the wheel moved it`()
    throws
  {
    let app = CappedApp(selection: "r8", lines: 3)
    let graph = makeGraph(for: app, rows: 8)
    #expect(try scrolled(in: graph) == .integer(5))

    app.extra = 3
    graph.update()
    graph.layoutIfNeeded()
    #expect(try scrolled(in: graph) == .integer(8))

    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    app.extra = 6
    graph.update()
    graph.layoutIfNeeded()
    #expect(try scrolled(in: graph) == .integer(5))
    #expect(try wheeled(in: graph) == .bool(true))
  }

  @Test
  func `a turn of the wheel that leaves the selection in view or a key clears wheeled`()
    throws
  {
    let app = CappedApp(selection: "r5", lines: 3)
    let graph = makeGraph(for: app, rows: 8)
    #expect(try scrolled(in: graph) == .integer(2))
    #expect(try wheeled(in: graph) == .bool(false))

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    #expect(try wheeled(in: graph) == .bool(true))
    Step.run(app, graph: graph, event: wheel(.up), isolation: MainActor.shared)
    #expect(try scrolled(in: graph) == .integer(2))
    #expect(try wheeled(in: graph) == .bool(false))

    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    Step.run(app, graph: graph, event: down, isolation: MainActor.shared)
    #expect(app.selection == "r6")
    #expect(try wheeled(in: graph) == .bool(false))
  }

  @Test
  func `a list that fits its rows ignores the wheel`() {
    let list = List(selection: "a") {
      Item("one").id("a")
      Item("two").id("b")
    }
    .max(.lines(3))
    let size = TerminalSize(columns: 20, rows: 2)
    let turn = PointerEvent(
      kind: .scroll(.down), position: TerminalPosition(column: 3, row: 0), size: size,
      charset: .unicode)

    #expect(list.describedEvent(for: turn) == nil)
  }

  // MARK: Rows the program passes

  @Test
  func `a selection that is among no row draws no bar and is never written back`()
    async throws
  {
    let app = FilesApp(selection: "nope", follows: false)
    let screen = try await listScreen(
      of: { app }, columns: 40, rows: 4, keys: [tab])

    #expect(!screen.textRows.joined().contains("▌"))
    #expect(app.selection == "nope")
  }

  // MARK: Which press activates a row

  @Test
  func `under firstPress a press on a row not chosen reports select then activate`() {
    let app = ActivationApp(activation: .firstPress)
    let graph = makeGraph(for: app, rows: 3)

    let pressed = app.tap(column: 3, row: 1, in: graph)

    #expect(pressed == ["select b"])
    #expect(app.log == ["select b", "activate b"])
  }

  @Test
  func `under firstPress a press on the chosen row reports only activate`() {
    let app = ActivationApp(activation: .firstPress)
    let graph = makeGraph(for: app, rows: 3)

    _ = app.tap(column: 3, row: 0, in: graph)

    #expect(app.log == ["activate a"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `a described activate for a row not chosen selects it then activates it`(
    activation: RowActivation
  ) throws {
    let app = ActivationApp(activation: activation)
    let graph = makeGraph(for: app, rows: 3)

    _ = try Step.deliver(
      DescribedEvent(name: "activate", value: .string("c")),
      to: listNode(in: graph).identity, graph: graph, isolation: MainActor.shared)

    #expect(app.log == ["select c", "activate c"])
  }

  @Test
  func `a described select never activates under firstPress`() throws {
    let app = ActivationApp(activation: .firstPress)
    let graph = makeGraph(for: app, rows: 3)

    _ = try Step.deliver(
      DescribedEvent(name: "select", value: .string("b")),
      to: listNode(in: graph).identity, graph: graph, isolation: MainActor.shared)

    #expect(app.log == ["select b"])
  }

  @Test
  func
    `the activation value is read at each press, so changing it between frames needs no reset`()
  {
    let app = ActivationApp(activation: .secondPress)
    let graph = makeGraph(for: app, rows: 3)

    _ = app.tap(column: 3, row: 1, in: graph)
    app.activation = .firstPress
    graph.update()
    _ = app.tap(column: 3, row: 2, in: graph)
    app.activation = .secondPress
    graph.update()
    _ = app.tap(column: 3, row: 0, in: graph)

    #expect(app.log == ["select b", "select c", "activate c", "select a"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `a triple press on a row activates it once`(activation: RowActivation) {
    let app = ActivationApp(activation: activation)
    let graph = makeGraph(for: app, rows: 3)

    for _ in 0..<3 {
      _ = app.tap(column: 3, row: 1, in: graph, time: .zero)
    }

    #expect(app.log == ["select b", "activate b"])
  }

  @Test
  func `under firstPress a release on another row activates nothing`() {
    let app = ActivationApp(activation: .firstPress)
    let graph = makeGraph(for: app, rows: 3)

    app.press(column: 3, row: 1, in: graph)
    app.release(column: 3, row: 2, in: graph)

    #expect(app.log == ["select b"])
  }

  @Test
  func
    `under firstPress a release after the wheel brought another row under it activates nothing`()
  {
    let app = ActivationApp(activation: .firstPress)
    app.ids = (0..<10).map { "r\($0)" }
    app.selection = "r0"
    app.lines = 3
    let graph = makeGraph(for: app, rows: 3)

    app.press(column: 3, row: 1, in: graph)
    Step.run(app, graph: graph, event: wheel(.down), isolation: MainActor.shared)
    app.release(column: 3, row: 1, in: graph)

    #expect(app.log == ["select r1"])
  }

  @Test
  func
    `under firstPress a release after the press's onSelect added a row above activates nothing`()
  {
    let app = ActivationApp(activation: .firstPress)
    app.insertsOnSelect = true
    let graph = makeGraph(for: app, rows: 4)

    app.press(column: 3, row: 1, in: graph)
    app.release(column: 3, row: 1, in: graph)

    #expect(app.log == ["select b"])
  }

  @Test
  func `under firstPress a release after a resize moved the list activates nothing`() {
    let app = ActivationApp(activation: .firstPress)
    app.header = "one two three four"
    let graph = makeGraph(for: app, columns: 20, rows: 5)

    // The header takes row 0 at 20 columns, and rows 0 and 1 at 10, so `b` moves from
    // row 2 to row 3.
    app.press(column: 3, row: 2, in: graph)
    graph.resize(to: TerminalSize(columns: 10, rows: 5))
    app.release(column: 3, row: 2, in: graph)

    #expect(app.log == ["select b"])
  }

  @Test
  func `the press alone decides whether its release activates`() {
    let app = ActivationApp(activation: .firstPress)
    let graph = makeGraph(for: app, rows: 3)

    app.press(column: 3, row: 1, in: graph)
    app.activation = .secondPress
    graph.update()
    app.release(column: 3, row: 1, in: graph)
    app.press(column: 3, row: 2, in: graph)
    app.activation = .firstPress
    graph.update()
    app.release(column: 3, row: 2, in: graph)

    #expect(app.log == ["select b", "activate b", "select c"])
  }

  @Test
  func
    `under firstPress a double press on a row that shows a card over it opens it once`()
  {
    let app = ActivationApp(activation: .firstPress)
    app.opensCard = true
    let graph = makeGraph(for: app, rows: 3)

    // The card's button covers row `a`.
    _ = app.tap(column: 1, row: 0, in: graph, time: .zero)
    _ = app.tap(column: 1, row: 0, in: graph, time: .zero)

    #expect(app.log == ["activate a"])
  }

  @Test
  func `rowActivates set on an ancestor reaches a list nested inside a card`() {
    let app = ActivationApp(activation: .firstPress, inCard: true)
    let graph = makeGraph(for: app, rows: 5)

    // The card's head takes row 0 and its ring column 0, so `b` sits on row 2.
    _ = app.tap(column: 4, row: 2, in: graph)

    #expect(app.log == ["select b", "activate b"])
  }
}

/// Three rows under a `rowActivates(on:)`, in a card when `inCard`, with one log of what
/// the list reported in order.
@MainActor
private final class ActivationApp: @MainActor Application {
  var selection: String? = "a"
  var activation: RowActivation
  var log: [String] = []
  let inCard: Bool

  /// The rows' ids, top to bottom.
  var ids = ["a", "b", "c"]
  /// The most rows the list shows at once.
  var lines = 10
  /// Whether choosing a row puts a new row at the top.
  var insertsOnSelect = false
  /// Text drawn above the list.
  var header: String?
  /// Whether activating a row shows a card over the list's first row: a button that logs
  /// its click.
  var opensCard = false
  /// Whether the card shows.
  var showsCard = false

  var body: some View {
    VStack {
      if let header {
        Text(header)
      }
      ZStack(alignment: .topLeading) {
        if inCard {
          Card("Checks") { list }
        } else {
          list
        }
        if showsCard {
          Button("card") { self.log.append("card") }
        }
      }
    }
    .rowActivates(on: activation)
  }

  private var list: some View {
    List(selection: selection) {
      ForEach(ids, id: \.self) { id in
        Item("row \(id)").id(id)
      }
    }
    .max(.lines(lines))
    .onSelect { id in
      self.log.append("select \(id)")
      self.selection = id
      if self.insertsOnSelect {
        self.ids.insert("new", at: 0)
      }
    }
    .onActivate { id in
      self.log.append("activate \(id)")
      if self.opensCard {
        self.showsCard = true
      }
    }
  }

  init(activation: RowActivation, inCard: Bool = false) {
    self.activation = activation
    self.inCard = inCard
  }

  func apply(_ event: InputEvent) {}

  /// A press at a cell and its release at `time`, apart from any earlier press when it is
  /// `nil`; what the program heard by the press alone.
  func tap(column: Int, row: Int, in graph: ViewGraph, time: Duration? = nil) -> [String]
  {
    let start = log.count
    Step.run(
      self, graph: graph, event: listClick(column: column, row: row), time: time,
      isolation: MainActor.shared)
    let pressed = Array(log[start...])
    Step.run(
      self, graph: graph,
      event: .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: column, row: row))),
      time: time, isolation: MainActor.shared)
    return pressed
  }

  /// A press of the left button at a cell.
  func press(column: Int, row: Int, in graph: ViewGraph) {
    Step.run(
      self, graph: graph, event: listClick(column: column, row: row),
      isolation: MainActor.shared)
  }

  /// A release of the left button at a cell.
  func release(column: Int, row: Int, in graph: ViewGraph) {
    Step.run(
      self, graph: graph,
      event: .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: column, row: row))),
      isolation: MainActor.shared)
  }
}

@MainActor
@Test(arguments: ["\n", "\r\n", "\u{2028}", "\u{2029}"])
func `a row of a list draws a line end as a blank`(end: String) {
  let drawn = drawnText(
    List(selection: "gull") { Item("Gull\(end)Quay").id("gull") },
    columns: 20, rows: 3)

  #expect(drawn.contains("Gull Quay"))
}
