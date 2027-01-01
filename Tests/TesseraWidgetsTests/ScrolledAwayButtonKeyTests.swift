import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// How the button at the foot of the shelf's scroll view stands.
private enum ZapState {
  /// In a frame no row tall, which the content clips it to.
  case collapsed
  case disabled
  case enabled
  case hidden
  case inert
}

/// A scroll view two rows tall over three rows of text and a `Zap` button below them, so
/// the button is out of sight until the view is scrolled down, and, when `savesOnZ` is
/// set, a `Save` button in sight below the scroll view that declares Zap's key too.
@MainActor
private final class ShelfApp: @MainActor Application {
  var zaps = 0
  var saves = 0
  var offset = TerminalPosition(column: 0, row: 0)
  var zapState = ZapState.enabled
  var savesOnZ = false
  var zapShortcut = "z"
  /// Whether the button stands above the text rather than below it.
  var zapFirst = false
  /// The width of a frame the button stands at the trailing edge of, when set.
  var zapWidth: Int?
  var axes: Axis.Set = .vertical
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ScrollView(
        axes, offset: Binding(get: { self.offset }, set: { self.offset = $0 })
      ) {
        if axes == .vertical {
          VStack(alignment: .leading, spacing: 0) {
            if zapFirst {
              zap
            }
            TextRows("one")
            TextRows("two")
            TextRows("three")
            if !zapFirst {
              zap
            }
          }
        } else {
          HStack(spacing: 0) {
            TextRows("0123456789")
            zap
          }
        }
      }
      .frame(height: 2)
      if savesOnZ {
        Button("Save") { self.saves += 1 }.keyboardShortcut("z")
      }
    }
  }

  @ViewBuilder private var zap: some View {
    let button = Button("Zap") { self.zaps += 1 }.keyboardShortcut(zapShortcut)
    switch zapState {
    case .collapsed: button.frame(height: 0)
    case .enabled:
      if let zapWidth {
        button.frame(width: zapWidth, alignment: .trailing)
      } else {
        button
      }
    case .disabled: button.disabled()
    case .inert: button.inert()
    case .hidden: button.hidden()
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private let zapKey = InputEvent.key(Key(code: .character("z")))

@MainActor
private func makeGraph(for app: ShelfApp, columns: Int = 20) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: columns, rows: 3))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press(_ event: InputEvent, on app: ShelfApp, in graph: ViewGraph)
  -> EventDisposition
{
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

@MainActor
private func legend(of graph: ViewGraph) -> [String] {
  KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
}

@MainActor
private func zapIdentity(in graph: ViewGraph) throws -> NodeIdentity {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.label == "Zap" })
    .identity
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Keys of buttons scrolled out of sight` {
  @Test
  func `a button scrolled out of sight fires on its key once and is listed`() throws {
    let app = ShelfApp()
    let graph = makeGraph(for: app)

    let pressed = press(zapKey, on: app, in: graph)

    #expect(pressed == .handled)
    #expect(app.zaps == 1)
    #expect(app.applied.isEmpty)
    #expect(legend(of: graph) == ["zap", "scroll"])
    #expect(try !graph.focusOrder.contains(zapIdentity(in: graph)))
  }

  @Test
  func `a button scrolled out of sight is not pressed by a click`() {
    let app = ShelfApp()
    let graph = makeGraph(for: app)

    for row in 0..<2 {
      for column in 0..<20 {
        _ = press(
          .mouse(
            MouseEvent(
              kind: .press(.left), position: TerminalPosition(column: column, row: row))),
          on: app, in: graph)
      }
    }

    #expect(graph.focusedIdentity == nil)
    #expect(app.zaps == 0)
  }

  @Test
  func `a button scrolled out of sight to the side fires on its key once`() {
    let app = ShelfApp()
    app.axes = .horizontal
    let graph = makeGraph(for: app, columns: 8)

    let pressed = press(zapKey, on: app, in: graph)

    #expect(pressed == .handled)
    #expect(app.zaps == 1)
    #expect(legend(of: graph) == ["zap", "scroll"])
  }

  @Test
  func `a button a scroll view shows in part fires on its key once`() {
    let app = ShelfApp()
    app.axes = .horizontal
    app.offset = TerminalPosition(column: 6, row: 0)
    let graph = makeGraph(for: app, columns: 8)

    let pressed = press(zapKey, on: app, in: graph)

    #expect(pressed == .handled)
    #expect(app.zaps == 1)
  }

  @Test
  func
    `a button a scroll view shows in part is pressed by a click on its cells in sight`()
    throws
  {
    let app = ShelfApp()
    app.axes = .horizontal
    app.offset = TerminalPosition(column: 6, row: 0)
    let graph = makeGraph(for: app, columns: 8)
    let zap = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.label == "Zap" })
    try #require(zap.frame.origin.column + zap.frame.size.columns > 8)

    // The last cell in sight, beside the ones the view cuts off.
    let position = TerminalPosition(column: 7, row: 0)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = press(
        .mouse(MouseEvent(kind: kind, position: position)), on: app, in: graph)
    }

    #expect(app.zaps == 1)
  }

  @Test
  func `a button in sight that declares the same key wins over one scrolled away`() {
    let app = ShelfApp()
    app.savesOnZ = true
    let graph = makeGraph(for: app)

    let pressed = press(zapKey, on: app, in: graph)

    #expect(pressed == .handled)
    #expect(app.saves == 1)
    #expect(app.zaps == 0)
  }

  @Test
  func `a button under the column of the mark scrolled out of sight fires on its key`()
    throws
  {
    let app = ShelfApp()
    app.zapWidth = 20
    let graph = makeGraph(for: app)
    let zap = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.label == "Zap" })

    let pressed = press(zapKey, on: app, in: graph)

    #expect(zap.frame.origin.column + zap.frame.size.columns == 20)
    #expect(pressed == .handled)
    #expect(app.zaps == 1)
  }

  @Test(arguments: [("pagedown", KeyCode.pageDown), ("down", .down)])
  func `a button scrolled out of sight leaves the scroll view its keys until in sight`(
    shortcut: String, code: KeyCode
  ) {
    let app = ShelfApp()
    app.zapShortcut = shortcut
    let graph = makeGraph(for: app)
    let key = InputEvent.key(Key(code: code))

    let first = press(key, on: app, in: graph)
    let listed = legend(of: graph)
    let second = press(key, on: app, in: graph)
    let inSight = press(key, on: app, in: graph)

    #expect([first, second, inSight] == [.handled, .handled, .handled])
    #expect(listed == ["scroll"])
    #expect(app.offset == TerminalPosition(column: 0, row: 2))
    #expect(app.zaps == 1)
    #expect(app.applied.isEmpty)
  }

  @Test
  func `a button scrolled out of sight leaves Page Down to a scroll view at its end`() {
    let app = ShelfApp()
    app.zapShortcut = "pagedown"
    app.zapFirst = true
    app.offset = TerminalPosition(column: 0, row: 2)
    let graph = makeGraph(for: app)
    let pageDown = InputEvent.key(Key(code: .pageDown))

    let pressed = press(pageDown, on: app, in: graph)

    #expect(pressed == .ignored)
    #expect(app.zaps == 0)
    #expect(app.offset == TerminalPosition(column: 0, row: 2))
    #expect(app.applied == [pageDown])
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test(arguments: [ScrollIndicatorVisibility.automatic, .hidden])
  func `a button only under the column of the mark is silent while the mark is drawn`(
    visibility: ScrollIndicatorVisibility
  ) {
    let tally = Tally()
    let app = BareApp {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("one")
          TextRows("two")
          HStack(spacing: 0) {
            TextRows(String(repeating: "x", count: 19))
            tally.button("Zap", "z")
          }
          .frame(width: 40, alignment: .leading)
        }
      }
      .frame(height: 2)
      .scrollIndicators(visibility)
    }
    let graph = makeBareGraph(for: app)

    let pressed = press(character("z"), on: app, in: graph)

    #expect(pressed == (visibility == .hidden ? .handled : .ignored))
    #expect(tally.counts == (visibility == .hidden ? ["Zap": 1] : [:]))
  }

  @Test(arguments: [ZapState.collapsed, .disabled, .hidden, .inert])
  fileprivate func `a button scrolled out of sight that cannot be pressed stays silent`(
    state: ZapState
  ) {
    let app = ShelfApp()
    app.zapState = state
    let graph = makeGraph(for: app)

    let pressed = press(zapKey, on: app, in: graph)

    #expect(pressed == .ignored)
    #expect(app.zaps == 0)
    #expect(app.applied == [zapKey])
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test
  func `a button scrolled out of sight keeps the legend's keys handled`() async throws {
    var registry = ApplicationRegistry()
    registry.register("shelf", viewports: [.desktop]) { ShelfApp() }
    let seen = Violations()
    try await registry.withHeadlessHost(
      "shelf", at: .custom(TerminalSize(columns: 20, rows: 3))
    ) { host in
      seen.legend = host.projection.legend.map { "\($0.key) \($0.label)" }
      seen.texts = Checker.run(
        [.legendKeysHandled, .pressesHaveKeys], on: host.projection
      )
      .map(\.text)
    }

    #expect(seen.legend == ["z zap", "PageDown scroll"])
    #expect(seen.texts.isEmpty, "\(seen.texts)")
  }
}

@MainActor
private final class Violations {
  var legend: [String] = []
  var texts: [String] = []
}

/// The presses of the buttons and picks of the kinds a page holds, each counted by name.
@MainActor
private final class Tally {
  private(set) var counts: [String: Int] = [:]

  func count(_ name: String) {
    counts[name, default: 0] += 1
  }

  /// A button titled `title` that `key` presses, counted under `title`.
  func button(_ title: String, _ key: String) -> some View {
    Button(title) { self.count(title) }.keyboardShortcut(key)
  }
}

/// A scroll view two rows tall over three rows of text and `content` below them, so the
/// content is out of sight until the view is scrolled down.
@MainActor
private final class PageApp<Content: View>: @MainActor Application {
  private(set) var applied: [InputEvent] = []
  private let content: () -> Content

  var body: some View {
    ScrollView(.vertical) {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("one")
        TextRows("two")
        TextRows("three")
        content()
      }
    }
    .frame(height: 2)
  }

  init(@ViewBuilder content: @escaping () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func makePageGraph<Content: View>(for app: PageApp<Content>) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 30, rows: 3))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press<Content: View>(
  _ key: Key, on app: PageApp<Content>, in graph: ViewGraph
) -> EventDisposition {
  Step.run(app, graph: graph, event: .key(key), isolation: MainActor.shared)
}

/// An app whose body is `content` alone.
@MainActor
private final class BareApp<Content: View>: @MainActor Application {
  private(set) var applied: [InputEvent] = []
  private let content: () -> Content

  var body: some View {
    content()
  }

  init(@ViewBuilder content: @escaping () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func makeBareGraph<Content: View>(for app: BareApp<Content>) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 3))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press<Content: View>(
  _ key: Key, on app: BareApp<Content>, in graph: ViewGraph
) -> EventDisposition {
  Step.run(app, graph: graph, event: .key(key), isolation: MainActor.shared)
}

private func character(_ text: Character) -> Key {
  Key(code: .character(text))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Keys of what holds buttons scrolled out of sight` {
  @Test
  func `a button group scrolled out of sight fires each key once and lists each once`() {
    let tally = Tally()
    let app = PageApp {
      Buttons {
        tally.button("Apply", "a")
        tally.button("Back", "b")
      }
    }
    let graph = makePageGraph(for: app)

    let applied = press(character("a"), on: app, in: graph)
    let backed = press(character("b"), on: app, in: graph)

    #expect(applied == .handled)
    #expect(backed == .handled)
    #expect(tally.counts == ["Apply": 1, "Back": 1])
    #expect(legend(of: graph) == ["apply", "back", "scroll"])
  }

  @Test
  func `a card scrolled out of sight keeps its head and body buttons' keys`() {
    let tally = Tally()
    let app = PageApp {
      Card("Deploy") {
        tally.button("Ship", "s")
      } end: {
        tally.button("Log", "l")
      }
    }
    let graph = makePageGraph(for: app)

    let shipped = press(character("s"), on: app, in: graph)
    let logged = press(character("l"), on: app, in: graph)

    #expect(shipped == .handled)
    #expect(logged == .handled)
    #expect(tally.counts == ["Ship": 1, "Log": 1])
    #expect(legend(of: graph).sorted() == ["log", "scroll", "ship"])
  }

  @Test
  func `a button in a folded card scrolled out of sight stays silent`() {
    let tally = Tally()
    let app = PageApp {
      Card("Deploy") {
        TextRows("ready")
        tally.button("Ship", "s")
      }
      .collapsible()
      .collapsed()
      .preview(.lines(1))
    }
    let graph = makePageGraph(for: app)

    let pressed = press(character("s"), on: app, in: graph)

    #expect(pressed == .ignored)
    #expect(tally.counts.isEmpty)
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test
  func `a button a box clips away and that is scrolled out of sight stays silent`() {
    let tally = Tally()
    let app = PageApp {
      Box(title: "Log") {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("ready")
          tally.button("Ship", "s")
        }
      }
      .frame(height: 3)
    }
    let graph = makePageGraph(for: app)

    let pressed = press(character("s"), on: app, in: graph)

    #expect(pressed == .ignored)
    #expect(tally.counts.isEmpty)
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test
  func `a button in a nested scroll view scrolled out of sight fires on its key once`() {
    let tally = Tally()
    let app = PageApp {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("ready")
          tally.button("Ship", "s")
        }
      }
      .frame(height: 1)
    }
    let graph = makePageGraph(for: app)

    let pressed = press(character("s"), on: app, in: graph)

    #expect(pressed == .handled)
    #expect(tally.counts == ["Ship": 1])
    #expect(legend(of: graph) == ["ship", "scroll"])
  }

  @Test(arguments: ["pagedown", "right"])
  func `a button leaves its key to whichever scroll view that holds it declares it`(
    shortcut: String
  ) {
    let tally = Tally()
    let app = BareApp {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(.horizontal) {
            HStack(spacing: 0) {
              TextRows(String(repeating: "x", count: 30))
              tally.button("Ship", shortcut)
            }
          }
          .frame(height: 1)
          TextRows("one")
          TextRows("two")
        }
      }
      .frame(height: 2)
    }
    let graph = makeBareGraph(for: app)
    let key = Key(code: shortcut == "right" ? .right : .pageDown)

    let pressed = press(key, on: app, in: graph)

    #expect(pressed == .handled)
    #expect(tally.counts.isEmpty)
    #expect(app.applied.isEmpty)
  }

  @Test
  func `a confirm written in what is scrolled out of sight still takes its keys`() {
    let tally = Tally()
    let app = PageApp {
      Confirm("Delete it?", action: "Delete") { tally.count("confirm") }
        .keyboardShortcut("y")
        .onCancel { tally.count("cancel") }
    }
    let graph = makePageGraph(for: app)
    let answer = press(character("y"), on: app, in: graph)

    #expect(answer == .handled)
    #expect(tally.counts == ["confirm": 1])
  }

  @Test
  func `a menu bar and tab bars scrolled out of sight take none of their keys`() {
    let tally = Tally()
    let app = PageApp {
      MenuBar([MenuBarMenu("File", id: "file", items: [MenuItem(act: "quit")])])
        .onAction { tally.count($0) }
      TabBar(selection: "home") {
        Text("Home").tag("home")
        Text("Logs").tag("logs")
      }
      .keys(.digits)
      .onSelect { tally.count($0) }
      TabBar(selection: "one") {
        Text("One").tag("one")
        Text("Two").tag("two")
      }
      .onSelect { tally.count($0) }
    }
    let graph = makePageGraph(for: app)
    let keys = [Key(code: .function(10)), character("2"), character("]")]

    let answers = keys.map { press($0, on: app, in: graph) }

    #expect(answers == [.ignored, .ignored, .ignored])
    #expect(tally.counts.isEmpty)
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test func `a status strip scrolled out of sight answers for its buttons`() {
    let tally = Tally()
    let app = PageApp {
      Status {
        tally.button("Sync", "s")
      }
    }
    let graph = makePageGraph(for: app)

    let answer = press(character("s"), on: app, in: graph)

    #expect(answer == .ignored)
    #expect(tally.counts.isEmpty)
    #expect(legend(of: graph) == ["scroll"])
  }

  @Test(arguments: [PaddedItems.bordered, .column])
  fileprivate func
    `buttons placed alone and then as a list keep keys as the content moves`(
      form: PaddedItems
    )
  {
    let tally = Tally()
    let items = Items()
    let app = PageApp {
      ForEach(0..<items.extraRows, id: \.self) { row in
        TextRows("above \(row)")
      }
      switch form {
      case .bordered:
        ForEach(items.keys, id: \.self) { key in
          tally.button(key.uppercased(), key)
        }
        .padding(1)
        .border()
      case .column:
        VStack {
          ForEach(items.keys, id: \.self) { key in
            tally.button(key.uppercased(), key)
          }
          .padding(1)
        }
      }
    }
    let graph = makePageGraph(for: app)
    items.keys = ["a", "b"]
    graph.update()
    graph.layoutIfNeeded()
    items.extraRows = 4
    graph.update()

    let answers = ["a", "b"].map { press(character(Character($0)), on: app, in: graph) }

    #expect(answers == [.handled, .handled])
    #expect(tally.counts == ["A": 1, "B": 1])
    #expect(legend(of: graph).sorted() == ["a", "b", "scroll"])
  }
}

/// How the items of ``Items`` are padded: inside one bordered ring, or in a column.
private enum PaddedItems {
  case bordered
  case column
}

/// The keys of the buttons a page holds and the rows of text above them, which a test
/// changes between updates.
@MainActor
private final class Items {
  var keys = ["a"]
  var extraRows = 0
}

/// A button under two rows of text, in a scroll view, and the presses it heard.
@MainActor
private final class PressedBelow: @MainActor Application {
  var heard = 0

  var body: some View {
    ScrollView {
      Text("A\nB")
      Button("Go") { self.heard += 1 }
      Text("C\nD")
    }
    .scrollIndicators(.hidden)
  }

  func apply(_ event: InputEvent) {}

  /// A press and its release on the cell at `row`.
  func click(row: Int, in graph: ViewGraph) {
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      let position = TerminalPosition(column: 2, row: row)
      Step.run(
        self, graph: graph, event: .mouse(MouseEvent(kind: kind, position: position)),
        isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
  }
}

@Test
@MainActor
func `a press lands on a scroll view's second view where it is drawn`() throws {
  let app = PressedBelow()
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: 10, rows: 4))
  graph.layoutIfNeeded()

  app.click(row: 2, in: graph)
  let atRest = app.heard
  _ = graph.dispatch(
    .mouse(
      MouseEvent(
        kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0))))
  graph.layoutIfNeeded()
  app.click(row: 2, in: graph)
  let onWhatMovedThere = app.heard
  app.click(row: 1, in: graph)

  #expect(atRest == 1)
  #expect(onWhatMovedThere == 1)
  #expect(app.heard == 2)
}
