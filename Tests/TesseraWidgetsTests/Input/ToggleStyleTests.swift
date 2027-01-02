import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// Toggles whose states the program holds, in whatever views and style a test gives them.
@MainActor
private final class StyleApp: @MainActor Application {
  var isOn = false
  var style: any ToggleStyle = BuiltInToggleStyle.automatic
  /// What happened, in order: a write to the binding, or the action of `onChange`.
  var told: [String] = []
  /// The keys no view took.
  private(set) var applied: [InputEvent] = []
  private let root: @MainActor (StyleApp) -> AnyView

  var body: some View { root(self) }

  var binding: Binding<Bool> {
    Binding(
      get: { self.isOn },
      set: {
        self.told.append("wrote \($0)")
        self.isOn = $0
      })
  }

  init(_ root: @escaping @MainActor (StyleApp) -> some View) {
    self.root = { AnyView(root($0)) }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }

  func makeGraph() -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: 40, rows: 4))
    graph.layoutIfNeeded()
    return graph
  }

  @discardableResult
  func send(_ event: InputEvent, _ graph: ViewGraph) -> EventDisposition {
    Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
  }

  func click(column: Int, row: Int, _ graph: ViewGraph) {
    let position = TerminalPosition(column: column, row: row)
    send(mouse(.press(.left), at: position), graph)
    send(mouse(.release(.left), at: position), graph)
  }
}

/// A style of a program's own: a lamp before the label, and a mark after it that says the
/// toggle has the focus or cannot be used.
private struct LampToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 1) {
      TextRows(configuration.isMixed ? "(-)" : configuration.isOn ? "(*)" : "( )")
      TextRows(configuration.label ?? "")
      TextRows(configuration.isEnabled ? "" : "off limits")
      TextRows(configuration.isFocused ? "<" : "")
      if let hint = configuration.hint {
        TextRows(hint)
      }
    }
  }
}

/// A style that is one of the built-in looks and nothing else.
private struct WrappingToggleStyle: Equatable, ToggleStyle {
  let look: BuiltInToggleStyle

  func makeBody(configuration: Configuration) -> some View {
    look.makeBody(configuration: configuration)
  }
}

/// A style equal to any other of its kind, whatever its caption says.
private struct CaptionToggleStyle: Equatable, ToggleStyle {
  let caption: String

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }

  func makeBody(configuration: Configuration) -> some View {
    TextRows(caption)
  }
}

/// A style that is a toggle the style itself disables.
private struct LockedToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Toggle(configuration.label, isOn: configuration.isOn).disabled()
  }
}

/// A style that draws the time.
private struct ClockToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    TimelineView(.every(.milliseconds(100))) { TextRows("\($0.now)") }
  }
}

/// A style that is a toggle and nothing else.
private struct PlainToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Toggle(configuration.label, isOn: configuration.isOn).mixed(configuration.isMixed)
  }
}

/// A style that holds views which take input anywhere else.
private struct PanelToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Toggle(configuration.label, isOn: configuration.isOn)
      Button("Reset").keyboardShortcut("r")
      Input(text: "abc")
      ForEach(["one", "two"], id: \.self) { TextRows($0) }
    }
  }
}

/// A style that draws nothing.
private struct BlankToggleStyle: Equatable, ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    EmptyView()
  }
}

/// A style that cannot be compared.
private struct LooseToggleStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    LampToggleStyle().makeBody(configuration: configuration)
  }
}

/// A view that counts how often it is built, and is otherwise always the same.
private struct Probe: Equatable, View {
  final class Count {
    var builds = 0
  }

  let count: Count

  var body: some View {
    count.builds += 1
    return TextRows("probe")
  }

  static func == (_: Self, _: Self) -> Bool { true }
}

private let builtInStyles = [
  BuiltInToggleStyle.automatic, .checkbox, .compactSwitch, .segmented, .switch,
]
/// The built-in styles and one of a program's own.
private let everyStyle: [any ToggleStyle & Sendable] = builtInStyles + [LampToggleStyle()]
private let space = listKey(" ")

private func mouse(_ kind: MouseEventKind, at position: TerminalPosition) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: position))
}

@MainActor
private func rows(
  _ count: Int, columns: Int = 24, _ root: @escaping @MainActor () -> some View
) async throws -> [String] {
  try await listScreen(of: { ListViewApp(root) }, columns: columns, rows: count).textRows
}

@Suite
@MainActor
struct `Toggle styles` {
  // MARK: Which style draws

  @Test
  func `a style reaches every toggle under it, and the nearest one wins`() async throws {
    let drawn = try await rows(3) {
      VStack {
        Toggle("Wrap text", isOn: true)
        VStack { Toggle("Clock", isOn: true) }
        Toggle("Sync", isOn: true).toggleStyle(.switch)
      }
      .toggleStyle(.compactSwitch)
    }

    #expect(drawn == ["▐✓▌ Wrap text", "▐✓▌ Clock", "Sync                 ▐✓▌"])
  }

  @Test
  func
    `a style set around fields wins over the word, and a nearer automatic brings it back`()
    async throws
  {
    let drawn = try await rows(3, columns: 40) {
      VStack(spacing: .none) {
        Field("Sync") { Toggle(isOn: true) }.fieldStyle(.row)
        Field("Keep") { Toggle(isOn: true).toggleStyle(.automatic) }.fieldStyle(.row)
      }
      .toggleStyle(.switch)
    }

    // A hairline parts the two fields.
    #expect(drawn.first == "Sync" + String(repeating: " ", count: 33) + "▐✓▌")
    #expect(drawn.last == "Keep" + String(repeating: " ", count: 32) + "true")
  }

  @Test
  func `a change of style keeps the focus`() {
    let app = StyleApp { app in
      VStack {
        Toggle("Wrap text", isOn: false)
        Toggle("Clock", isOn: app.binding)
      }
      .environment(\.toggleStyle, app.style)
    }
    let graph = app.makeGraph()
    // From the first toggle, which has it at the start, to the second.
    app.send(listKey(.tab), graph)
    let focused = graph.focusedIdentity

    app.style = BuiltInToggleStyle.segmented
    app.send(listKey("x"), graph)
    graph.layoutIfNeeded()

    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    app.send(listKey(.right), graph)
    #expect(app.told == ["wrote true"])
  }

  @Test(arguments: everyStyle, everyStyle)
  func `a change of style keeps a press under way and its focus`(
    from: any ToggleStyle & Sendable, to: any ToggleStyle & Sendable
  ) {
    let app = StyleApp { app in
      VStack(spacing: .none) {
        Toggle("Wrap text", isOn: false)
        Toggle("Clock", isOn: app.binding)
      }
      .environment(\.toggleStyle, app.style)
    }
    app.style = from
    let graph = app.makeGraph()
    // A cell of `Clock` in every style.
    let position = TerminalPosition(column: 4, row: 1)

    app.send(mouse(.press(.left), at: position), graph)
    let focused = graph.focusedIdentity
    app.style = to
    // A key no toggle takes, for a frame in the new style.
    app.send(listKey("x"), graph)
    app.send(mouse(.release(.left), at: position), graph)

    #expect(app.told == ["wrote true"])
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
  }

  // MARK: What a host is sent

  @Test(arguments: [
    (BuiltInToggleStyle.automatic, DescriptionValue?.none),
    (.switch, nil),
    (.checkbox, .name("compact")),
    (.compactSwitch, .name("compact")),
    (.segmented, .name("segment")),
  ])
  func `every style describes a switch, and only its variant differs`(
    style: BuiltInToggleStyle, variant: DescriptionValue?
  ) throws {
    let node = try describedRoot(Toggle("Theme", isOn: true).toggleStyle(style))
    let description = try #require(node.viewDescription)

    #expect(description.role == "switch")
    #expect(description.props["variant"] == variant)
    #expect(description.props["label"] == .string("Theme"))
  }

  // MARK: A program's own style

  @Test
  func `an own style draws from the state it is given`() async throws {
    let drawn = try await rows(4, columns: 40) {
      VStack {
        Toggle("Lamp", isOn: true).hint("Lit at night")
        Toggle("Bell", isOn: false).hint("Rings").disabled(reason: "No power")
        Toggle("Horn", isOn: true).mixed()
      }
      .toggleStyle(LampToggleStyle())
    }

    // The first toggle of a screen has the focus.
    #expect(
      drawn == [
        "(*) Lamp  < Lit at night", "( ) Bell off limits  No power", "(-) Horn", "",
      ])
  }

  @Test
  func `own style keeps the focus and takes space`() {
    let app = StyleApp { app in
      Toggle("Lamp", isOn: app.binding).toggleStyle(LampToggleStyle())
    }
    let graph = app.makeGraph()
    let focused = graph.focusedIdentity

    app.send(space, graph)
    app.send(listKey(.enter), graph)
    app.send(listKey(.left), graph)

    #expect(app.told == ["wrote true", "wrote false"])
    #expect(app.applied == [listKey(.left)])
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
  }

  @Test
  func `press anywhere on an own style asks for the other value`() {
    let app = StyleApp { app in
      Toggle("Lamp", isOn: app.binding).toggleStyle(LampToggleStyle())
    }
    let graph = app.makeGraph()

    // `(*) Lamp  <`: the lamp, the blank beside it, the label, and the mark at the end.
    for column in [0, 3, 5, 10] {
      app.told = []
      app.click(column: column, row: 0, graph)
      #expect(app.told.count == 1, "column \(column)")
    }
    app.told = []
    app.click(column: 11, row: 0, graph)
    #expect(app.told.isEmpty)
  }

  @Test
  func `a mixed own style asks for on, and a disabled one for nothing`() {
    let app = StyleApp { app in
      VStack(spacing: .none) {
        Toggle("Lamp", isOn: true).mixed().onChange { app.told.append("told \($0)") }
        Toggle("Bell", isOn: app.binding).disabled()
      }
      .toggleStyle(LampToggleStyle())
    }
    let graph = app.makeGraph()

    app.send(space, graph)
    app.click(column: 0, row: 0, graph)
    app.click(column: 0, row: 1, graph)

    #expect(app.told == ["told true", "told true"])
  }

  @Test(
    arguments: [BuiltInToggleStyle.automatic, LampToggleStyle()]
      as [any ToggleStyle & Sendable])
  func `a toggle among the rows of a list works in every style`(
    style: any ToggleStyle & Sendable
  ) {
    let app = StyleApp { app in
      List(selection: "One") {
        Item("One").id("One")
        Toggle("Lamp", isOn: app.binding)
      }
      .onActivate { _ in }
      .environment(\.toggleStyle, style)
    }
    let graph = app.makeGraph()
    let list = graph.focusedIdentity

    app.click(column: 5, row: 1, graph)
    app.send(space, graph)

    #expect(app.told == ["wrote true", "wrote false"])
    #expect(graph.focusedIdentity != list)
  }

  @Test
  func `toggle inside an own style draws the automatic look`() async throws {
    func screen(_ style: some ToggleStyle) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            VStack(spacing: .none) {
              // The first toggle of a screen has the focus.
              Toggle("Lamp", isOn: true)
              Toggle("Bell", isOn: true).disabled()
              Toggle("Horn", isOn: true).mixed()
              Toggle("Gong", isOn: false)
            }
            .toggleStyle(style)
          }
        }, columns: 24, rows: 4)
    }

    let own = try await screen(PlainToggleStyle())
    let automatic = try await screen(.automatic)

    #expect(own.textRows.first == "Lamp                 ▐✓▌")
    #expect(own == automatic)
  }

  @Test(arguments: builtInStyles)
  func `an own style that draws a built-in look draws all of it`(
    look: BuiltInToggleStyle
  ) async throws {
    func screen(_ style: some ToggleStyle) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            VStack(spacing: .none) {
              Toggle("Theme", isOn: false).labels(off: "Light", on: "Dark")
              Toggle("Sync", isOn: true).disabled(reason: "No network")
              Toggle("Horn", isOn: true).mixed().hint("Two of three")
            }
            .toggleStyle(style)
          }
        }, columns: 24, rows: 6)
    }

    let own = try await screen(WrappingToggleStyle(look: look))
    let builtIn = try await screen(look)

    #expect(own == builtIn)
    #expect(own.textRows[0].contains("Light") == (look == .segmented))
  }

  @Test
  func `a toggle an own style disables shows no focus`() async throws {
    func screen(_ toggle: some View) async throws -> ScreenGrid {
      try await listScreen(of: { ListViewApp { toggle } }, columns: 24, rows: 1)
    }

    let own = try await screen(
      Toggle("Lamp", isOn: true).toggleStyle(LockedToggleStyle()))
    let disabled = try await screen(Toggle("Lamp", isOn: true).disabled())

    #expect(own == disabled)
  }

  @Test
  func `what an own style draws ticks on a terminal and not on a described surface`() {
    let app = StyleApp { _ in Toggle("Lamp", isOn: true).toggleStyle(ClockToggleStyle()) }
    let graph = app.makeGraph()
    #expect(graph.nextTick == .milliseconds(100))

    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()

    #expect(graph.nextTick == nil)
  }

  @Test
  func `views in an own style leave every key and click to the toggle`() async throws {
    let app = StyleApp { app in
      Toggle("Lamp", isOn: app.binding).toggleStyle(PanelToggleStyle())
    }
    let graph = app.makeGraph()
    let focused = graph.focusedIdentity

    for row in 0..<4 {
      app.told = []
      app.click(column: 1, row: row, graph)
      #expect(app.told.count == 1, "row \(row)")
      #expect(graph.focusedIdentity == focused, "row \(row)")
    }
    app.told = []
    app.send(listKey(.tab), graph)
    #expect(graph.focusedIdentity == focused)
    app.send(listKey("r"), graph)
    app.send(listKey("x"), graph)
    #expect(app.applied.suffix(2) == [listKey("r"), listKey("x")])
    app.send(space, graph)
    #expect(app.told.count == 1)

    let drawn = try await rows(5) {
      Toggle("Lamp", isOn: false).toggleStyle(PanelToggleStyle())
    }
    #expect(drawn.suffix(2) == ["one", "two"])
  }

  @Test
  func `a host is sent an own style's toggle as a plain switch, and nothing it draws`()
    throws
  {
    let node = try describedRoot(
      Toggle("Lamp", isOn: true).toggleStyle(PanelToggleStyle()))

    #expect(node.viewDescription?.role == "switch")
    #expect(
      node.viewDescription?.props == ["isOn": .bool(true), "label": .string("Lamp")])
    #expect(node.children.isEmpty)
    #expect(node.slots.isEmpty)
  }

  @Test
  func `a toggle whose style draws nothing leaves the focus to the next view`() {
    let app = StyleApp { app in
      VStack(spacing: .none) {
        Toggle("Lamp", isOn: true).onChange { _ in app.told.append("lamp") }
          .toggleStyle(BlankToggleStyle())
        Toggle("Bell", isOn: app.binding)
      }
    }
    let graph = app.makeGraph()

    app.send(space, graph)
    app.click(column: 0, row: 0, graph)

    #expect(app.told == ["wrote true", "wrote false"])
  }

  @Test
  func `equal style set again leaves the views below it alone`() {
    func builds(_ style: some ToggleStyle) -> Int {
      let count = Probe.Count()
      let app = StyleApp { _ in Probe(count: count).toggleStyle(style) }
      let graph = app.makeGraph()
      count.builds = 0
      app.send(listKey("x"), graph)
      graph.layoutIfNeeded()
      return count.builds
    }

    #expect(builds(LampToggleStyle()) == 0)
    #expect(builds(LooseToggleStyle()) == 1)
  }

  @Test
  func `a drawing differs when any value it draws does`() {
    func leaf(
      label: String? = "Lamp", isOn: Bool = false, isMixed: Bool = false,
      isFocused: Bool = false, isEnabled: Bool = true, off: String = "Off",
      hint: String? = nil
    ) -> ToggleLeaf {
      ToggleLeaf(
        look: .segmented,
        configuration: ToggleStyleConfiguration(
          label: label, isOn: isOn, isMixed: isMixed, isFocused: isFocused,
          isEnabled: isEnabled, sideWords: ToggleLabels(off: off, on: "On"),
          note: ControlNote(hint: hint, disabled: nil)))
    }

    let drawn = leaf()
    #expect(leaf() == drawn)
    for changed in [
      leaf(label: nil), leaf(isOn: true), leaf(isMixed: true), leaf(isFocused: true),
      leaf(isEnabled: false), leaf(off: "No"), leaf(hint: "Lit at night"),
    ] {
      #expect(drawn != changed)
    }
  }

  // MARK: The value

  @Test(arguments: [space, listKey(.enter)])
  func `a change writes the binding, then does the action`(key: InputEvent) {
    let app = StyleApp { app in
      Toggle("Wrap text", isOn: app.binding).onChange {
        app.told.append("told \($0), holds \(app.isOn)")
      }
    }
    let graph = app.makeGraph()

    app.send(key, graph)

    #expect(app.told == ["wrote true", "told true, holds true"])
  }

  @Test(arguments: everyStyle)
  func `a constant binding takes no focus, key or click`(
    style: any ToggleStyle & Sendable
  ) {
    let app = StyleApp { app in
      Toggle("Wrap text", isOn: .constant(true))
        .onChange { app.told.append("told \($0)") }
        .environment(\.toggleStyle, style)
    }
    let graph = app.makeGraph()

    app.send(listKey(.tab), graph)
    app.send(space, graph)
    app.click(column: 1, row: 0, graph)

    #expect(graph.focusedIdentity == nil)
    #expect(app.applied.contains(space))
    #expect(app.told.isEmpty)
  }

  @Test
  func `a style draws what it holds now, though it says it equals the one before`() {
    var count = 0
    let graph = ViewGraph(
      root: {
        Toggle("Sync", isOn: true)
          .toggleStyle(CaptionToggleStyle(caption: "count \(count)"))
      },
      size: TerminalSize(columns: 12, rows: 1))
    graph.layoutIfNeeded()
    #expect(drawnText(of: graph, columns: 12, rows: 1) == "count 0")

    count = 1
    graph.update()
    graph.layoutIfNeeded()

    #expect(drawnText(of: graph, columns: 12, rows: 1) == "count 1")
  }

  // MARK: A field's label

  @Test
  func `a press on a field's label passes a constant toggle by for no other control`() {
    let app = StyleApp { app in
      VStack(spacing: .none) {
        Toggle("Quiet hours", isOn: false)
        Field("Sync") {
          Toggle(isOn: .constant(true))
          Input(text: "abc").onChange { app.told.append("typed \($0)") }
        }
      }
    }
    let graph = app.makeGraph()
    let before = graph.focusedIdentity

    app.click(column: 0, row: 1, graph)
    app.send(listKey("x"), graph)

    #expect(before != nil)
    #expect(graph.focusedIdentity == before)
    #expect(app.told.isEmpty)
    // The press, the release and the key all go on to the program.
    #expect(app.applied.count == 3)
  }

  @Test(arguments: everyStyle)
  func `a press on a field's label flips a toggle with no label of its own`(
    style: any ToggleStyle & Sendable
  ) {
    let app = StyleApp { app in
      Field("Sync") { Toggle(isOn: app.binding) }.environment(\.toggleStyle, style)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)

    #expect(app.told == ["wrote true"])
  }

  @Test(arguments: everyStyle)
  func `a press on the name of a group only focuses its first toggle`(
    style: any ToggleStyle & Sendable
  ) {
    let app = StyleApp { app in
      VStack(spacing: .none) {
        Toggle("Quiet hours", isOn: false)
        Field("Tell me about") { Toggle("Failures", isOn: app.binding) }
      }
      .environment(\.toggleStyle, style)
    }
    let graph = app.makeGraph()
    let before = graph.focusedIdentity

    app.click(column: 0, row: 1, graph)
    #expect(app.told.isEmpty)
    #expect(graph.focusedIdentity != before)
    // The press moved the focus, and its release goes on to the program. With the focus
    // there already, both do.
    #expect(app.applied.count == 1)
    app.click(column: 0, row: 1, graph)
    #expect(app.applied.count == 3)

    app.send(space, graph)
    #expect(app.told == ["wrote true"])
  }
}
