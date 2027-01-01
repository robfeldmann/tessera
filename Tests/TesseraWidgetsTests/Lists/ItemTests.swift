import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The item page's `tones` state: a row in each tone and a row of styled spans, then three
/// items outside a list.
@MainActor
@ViewBuilder
private func tonesState() -> some View {
  VStack(spacing: .sm) {
    List {
      ForEach(
        [
          Tone.neutral, .accent, .info, .success, .warning, .error, .pending, .muted,
          .user,
        ],
        id: \.self
      ) { tone in
        Item("\(tone)").tone(tone)
      }
      Item(Spans([TextSpan("deploy "), TextSpan("staging", tokens: [.strong])]))
        .detail(TextSpan("3 hosts", tokens: [.muted]))
        .value(TextSpan("↓5", tokens: [.warning]))
    }
    Item("Deploy").detail("production").icon(.run).hint("cmd", "enter").tone(.accent)
    Item("Stop").icon(.trash).hint("cmd", ".").disabled()
    Item("Roll back").value("v2.2.0").hint("cmd", "shift", "r")
  }
}

/// A row that records what a click on it reports.
private final class ClickApp: Application {
  var selected = 0

  var body: some View {
    VStack(spacing: .none) {
      Item("Deploy").onSelect { self.selected += 1 }
      Item("Stop").disabled().onSelect { self.selected += 10 }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A list of two rows that each carry an action of their own, the program holding the
/// list's selection.
private final class ListedClickApp: Application {
  var selection: String? = "a"
  var itemClicks = 0

  var body: some View {
    List(selection: selection) {
      Item("row a").onSelect { self.itemClicks += 1 }.id("a")
      Item("row b").onSelect { self.itemClicks += 1 }.id("b")
    }
    .onSelect { self.selection = $0 }
  }

  func apply(_ event: InputEvent) {}
}

/// The pointer input each item of `root` asks for, in document order.
@MainActor
private func itemInterests<Root: View>(
  @ViewBuilder _ root: @escaping () -> Root
) -> [PointerInterest] {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: 4))
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes
    .filter { $0.viewDescription?.role == "item" }
    .map(\.pointerInterest)
}

@MainActor
@Suite
struct `Item kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("tones-80", 80), ("tones-40", 40)])
  func `the tones state is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "item", id: id, columns: columns
    ) { tonesState() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the tones state in ASCII is the page's wireframe`() async throws {
    let difference = try await listDifference(
      kind: "item", id: "tones-ascii-40", columns: 40, profile: listProbeASCII
    ) { tonesState() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: An icon the terminal has no sign for

  @Test
  func `a label keeps its place and its own style when its icon has no sign`()
    async throws
  {
    let screen = try await screen(
      of: {
        VStack(spacing: .none) {
          Item("label").icon(.moon).tone(.muted)
          Item("label").icon(.sun)
          Item("label").tone(.muted)
        }
      }, columns: 12, rows: 3, profile: listProbeASCII)
    let grid = try screen.styledGridText()
    #expect(
      grid.contains(
        """
        ── chars ──
            label
          * label
          label
        ── style ──

        ..A
        ..BBBBB
        ── legend ──
        .  default
        A  fg=accent
        B  fg=secondary
        """), "\(grid)")
  }

  // MARK: Colour degradation

  @Test
  func `without colour a disabled row is dim and an accent row is bold`() async throws {
    let accent = try await screen(
      of: { Item("Deploy").tone(.accent) }, columns: 12, rows: 1, profile: listNoColour)
    let disabled = try await screen(
      of: { Item("Stop").disabled() }, columns: 12, rows: 1, profile: listNoColour)

    #expect(try accent.styledGridText().contains("bold"))
    #expect(try disabled.styledGridText().contains("dim"))
  }

  // MARK: Pointer

  @Test
  func
    `a click on an item outside a list reports the selection and a disabled one is inert`()
  {
    let app = ClickApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()

    let enabled = Step.run(
      app, graph: graph, event: listClick(column: 3, row: 0), isolation: MainActor.shared)
    let disabled = Step.run(
      app, graph: graph, event: listClick(column: 3, row: 1), isolation: MainActor.shared)

    #expect(enabled == .handled)
    #expect(disabled == .ignored)
    #expect(app.selected == 1)
  }

  @Test
  func `a double press on an item whose select shows a card over it selects once`() {
    let app = ClickApp()
    let probe = PressProbe()
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          app.body
          probe.view(from: 0, when: app.selected > 0)
        }
      }, size: TerminalSize(columns: 80, rows: 2))
    graph.layoutIfNeeded()

    doublePress(app, in: graph, column: 3, row: 0)

    #expect(app.selected == 1)
    #expect(probe.heard == 0)
  }

  @Test
  func `a click on an item in a list selects it through the list and not the item`() {
    let app = ListedClickApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()

    let click = Step.run(
      app, graph: graph, event: listClick(column: 3, row: 1), isolation: MainActor.shared)

    #expect(click == .handled)
    #expect(app.selection == "b")
    #expect(app.itemClicks == 0)
  }

  @Test
  func `a described select on an item outside a list reports the selection`() throws {
    let app = ClickApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()
    let items = graph.diagnostics.nodes.filter { $0.viewDescription?.role == "item" }
    let deploy = try #require(items.first)

    try Step.deliver(
      DescribedEvent(name: "select"), to: deploy.identity, graph: graph,
      isolation: MainActor.shared)

    #expect(app.selected == 1)
    #expect(items.count == 2)
  }

  @Test
  func `an item inside a list under an id asks for hover and leaves the presses to it`() {
    let app = ListedClickApp()

    #expect(itemInterests { app.body } == [.hover, .hover])
  }

  @Test
  func `an item asks for no pointer input where a press on it does nothing`() {
    #expect(itemInterests { Item("Roll back") } == [[]])
    #expect(itemInterests { Item("Stop").disabled().onSelect {} } == [[]])
    #expect(itemInterests { List { Item("Stop").disabled() } } == [[]])
    #expect(itemInterests { List { Item("Deploy") }.rowHover(false) } == [[]])
  }

  @Test
  func `a list whose rows draw no hover asks for no movements`() {
    let graph = ViewGraph(
      root: {
        List {
          Text("Services")
          Item("catalog").disabled()
          Text("2 more are hidden")
        }
      }, size: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()

    #expect(graph.pointerTracking == .buttons)
  }

  @Test
  func `an item takes no focus and declares no keys`() {
    let item = Item("Deploy").onSelect {}

    #expect(!item.takesFocus)
    #expect(item.keyBindings.isEmpty)
  }
}
