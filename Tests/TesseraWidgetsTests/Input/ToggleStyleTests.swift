import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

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
      TesseraCore.Text(configuration.isMixed ? "(-)" : configuration.isOn ? "(*)" : "( )")
      TesseraCore.Text(configuration.label ?? "")
      TesseraCore.Text(configuration.isEnabled ? "" : "off limits")
      TesseraCore.Text(configuration.isFocused ? "<" : "")
    }
  }
}

private let builtInStyles = [
  BuiltInToggleStyle.automatic, .checkbox, .compactSwitch, .segmented, .switch,
]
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
      Col {
        Toggle("Wrap text", isOn: true)
        Col { Toggle("Clock", isOn: true) }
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
      Col(spacing: .none) {
        Field("Sync", variant: .row) { Toggle(isOn: true) }
        Field("Keep", variant: .row) { Toggle(isOn: true).toggleStyle(.automatic) }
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
      Col {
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

  @Test(arguments: builtInStyles + [nil], builtInStyles + [nil])
  func `a change of style keeps a press under way and its focus`(
    from: BuiltInToggleStyle?, to: BuiltInToggleStyle?
  ) {
    // `nil` stands for a style of the program's own.
    func style(_ builtIn: BuiltInToggleStyle?) -> any ToggleStyle {
      builtIn ?? LampToggleStyle()
    }
    let app = StyleApp { app in
      Col(spacing: .none) {
        Toggle("Wrap text", isOn: false)
        Toggle("Clock", isOn: app.binding)
      }
      .environment(\.toggleStyle, app.style)
    }
    app.style = style(from)
    let graph = app.makeGraph()
    // A cell of `Clock` in every style.
    let position = TerminalPosition(column: 4, row: 1)

    app.send(mouse(.press(.left), at: position), graph)
    let focused = graph.focusedIdentity
    app.style = style(to)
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
    let drawn = try await rows(4) {
      Col {
        Toggle("Lamp", isOn: true)
        Toggle("Bell", isOn: false).disabled()
        Toggle("Horn", isOn: true).mixed()
      }
      .toggleStyle(LampToggleStyle())
    }

    // The first toggle of a screen has the focus.
    #expect(drawn == ["(*) Lamp  <", "( ) Bell off limits", "(-) Horn", ""])
  }

  @Test
  func `an own style leaves the keys, the clicks and the description to the toggle`()
    throws
  {
    let app = StyleApp { app in
      Toggle("Lamp", isOn: app.binding).toggleStyle(LampToggleStyle())
    }
    let graph = app.makeGraph()

    app.send(space, graph)
    app.click(column: 0, row: 0, graph)
    app.click(column: 5, row: 0, graph)
    app.send(listKey(.left), graph)

    #expect(app.told == ["wrote true", "wrote false", "wrote true"])
    #expect(app.applied == [listKey(.left)])
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "switch" })
    #expect(node.viewDescription?.props["variant"] == nil)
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

  @Test(arguments: builtInStyles)
  func `a constant binding takes no focus, key or click`(style: BuiltInToggleStyle) {
    let app = StyleApp { app in
      Toggle("Wrap text", isOn: .constant(true))
        .onChange { app.told.append("told \($0)") }
        .toggleStyle(style)
    }
    let graph = app.makeGraph()

    app.send(listKey(.tab), graph)
    app.send(space, graph)
    app.click(column: 1, row: 0, graph)

    #expect(graph.focusedIdentity == nil)
    #expect(app.applied.contains(space))
    #expect(app.told.isEmpty)
  }

  // MARK: A field's label

  @Test
  func `a press on a field's label passes a constant toggle by for no other control`() {
    let app = StyleApp { app in
      Col(spacing: .none) {
        Toggle("Quiet hours", isOn: false)
        Field("Sync") {
          Toggle(isOn: .constant(true))
          Input("abc").onChange { app.told.append("typed \($0)") }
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

  @Test(arguments: builtInStyles)
  func `a press on a field's label flips a toggle with no label of its own`(
    style: BuiltInToggleStyle
  ) {
    let app = StyleApp { app in
      Field("Sync") { Toggle(isOn: app.binding) }.toggleStyle(style)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)

    #expect(app.told == ["wrote true"])
  }

  @Test(arguments: builtInStyles)
  func `a press on the name of a group only focuses its first toggle`(
    style: BuiltInToggleStyle
  ) {
    let app = StyleApp { app in
      Col(spacing: .none) {
        Toggle("Quiet hours", isOn: false)
        Field("Tell me about") { Toggle("Failures", isOn: app.binding) }
      }
      .toggleStyle(style)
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
