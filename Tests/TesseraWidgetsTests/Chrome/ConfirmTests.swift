import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// An app with rows that take focus and a program key `q`, under a confirm while it asks.
private final class AskingApp: Application {
  var asks = true
  var isDestructive = false
  var answers: [String] = []
  var selection = "alpha"
  var quits = 0
  var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SelectableRows(rows: ["alpha", "beta"], selection: selection) { [self] id in
        selection = id
      }
      if asks {
        Confirm("Roll back v2.14.0?", action: "Roll back")
          .destructive(isDestructive)
          .onConfirm { [self] in
            answers.append("confirm")
            asks = false
          }
          .onCancel { [self] in
            answers.append("cancel")
            asks = false
          }
      }
    }
    .keyBinding("q", label: "quit") { [self] in quits += 1 }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func makeGraph(for app: AskingApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 60, rows: 6))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func send(_ events: InputEvent..., to app: AskingApp, graph: ViewGraph) {
  for event in events {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  }
}

private func press(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func type(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

private func click(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

/// The button the confirm highlights, as the projection reads it.
@MainActor
private func highlighted(in graph: ViewGraph) throws -> DescriptionValue? {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "confirm" })
    .viewState["highlighted"]
}

@MainActor
@Suite
struct `Confirm kind` {
  @Test
  func `the highlight starts on the confirming button for an ordinary ask`() throws {
    let graph = makeGraph(for: AskingApp())

    #expect(try highlighted(in: graph) == .string("confirm"))
  }

  @Test
  func `the highlight starts on Cancel for a destructive ask`() throws {
    let app = AskingApp()
    app.isDestructive = true
    let graph = makeGraph(for: app)

    #expect(try highlighted(in: graph) == .string("cancel"))
  }

  @Test
  func `Left and Right move the highlight to the button on that side`() throws {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(press(.right), to: app, graph: graph)
    let afterRight = try highlighted(in: graph)
    send(press(.right), press(.left), to: app, graph: graph)

    #expect(afterRight == .string("cancel"))
    #expect(try highlighted(in: graph) == .string("confirm"))
  }

  @Test
  func `Tab and Shift-Tab move the highlight to the other button`() throws {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(press(.tab), to: app, graph: graph)
    let afterTab = try highlighted(in: graph)
    send(press(.tab, .shift), to: app, graph: graph)

    #expect(afterTab == .string("cancel"))
    #expect(try highlighted(in: graph) == .string("confirm"))
    #expect(app.selection == "alpha")
  }

  @Test
  func `Enter presses the highlighted button`() {
    let confirming = AskingApp()
    let cancelling = AskingApp()
    let confirmingGraph = makeGraph(for: confirming)
    let cancellingGraph = makeGraph(for: cancelling)

    send(press(.enter), to: confirming, graph: confirmingGraph)
    send(press(.tab), press(.enter), to: cancelling, graph: cancellingGraph)

    #expect(confirming.answers == ["confirm"])
    #expect(cancelling.answers == ["cancel"])
  }

  @Test
  func `Enter on a destructive ask cancels until the highlight moves`() {
    let app = AskingApp()
    app.isDestructive = true
    let graph = makeGraph(for: app)

    send(press(.enter), to: app, graph: graph)

    #expect(app.answers == ["cancel"])
  }

  @Test
  func `the buttons' own keys answer wherever the highlight is`() {
    let confirming = AskingApp()
    confirming.isDestructive = true
    let cancelling = AskingApp()
    let confirmingGraph = makeGraph(for: confirming)
    let cancellingGraph = makeGraph(for: cancelling)

    send(type("y"), to: confirming, graph: confirmingGraph)
    send(press(.escape), to: cancelling, graph: cancellingGraph)

    #expect(confirming.answers == ["confirm"])
    #expect(cancelling.answers == ["cancel"])
  }

  @Test
  func `every other key is taken and nothing under the confirm moves`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(type("q"), press(.down), type("p"), press(.pageDown), to: app, graph: graph)

    #expect(app.quits == 0)
    #expect(app.selection == "alpha")
    #expect(app.applied.isEmpty)
    #expect(app.answers.isEmpty)
  }

  @Test
  func `the keys reach the page again once the confirm is answered`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(press(.escape), type("q"), press(.down), to: app, graph: graph)

    #expect(app.quits == 1)
    #expect(app.selection == "beta")
  }

  @Test
  func `a press outside the confirm cancels it and reaches nothing under it`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(click(column: 2, row: 1), to: app, graph: graph)

    #expect(app.answers == ["cancel"])
    #expect(app.selection == "alpha")
  }

  @Test
  func `a new question places the highlight again`() {
    let confirm = Confirm("Restart pod?", action: "Restart")
    var state = Confirm("Roll back?", action: "Roll back").destructive().makeViewState()

    confirm.reconcile(&state, isFocused: false)

    #expect(state.highlighted == .confirm)
  }

  @Test
  func `measures two rows, as wide as offered or as its parts when nothing is`() {
    let confirm = Confirm("Promote v2.14.0 to 50%?", action: "Promote")

    let ideal = measuredSize(confirm, ProposedSize(width: nil, height: nil))
    let offered = measuredSize(confirm, ProposedSize(width: 200, height: 2))

    #expect(ideal == TerminalSize(columns: 57, rows: 2))
    #expect(offered == TerminalSize(columns: 200, rows: 2))
  }

  @Test
  func `the whole row takes the tone's fill where the question no longer fits`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back").destructive(),
      columns: 40, rows: 2)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ────────────────────────────────────────
         ▐Roll back  y▌ ❯ Cancel  esc
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BCBDEEEEEEEEEEEEDBCBFFFFFFGGGGGBBBBBBBBB
      ── legend ──
      .  default
      A  fg=border
      B  fg=error bg=faint(error)
      C  fg=focus bg=faint(error) bold
      D  fg=faint(destructive) bg=faint(error)
      E  fg=destructive bg=faint(destructive)
      F  fg=primary bg=faint(error)
      G  fg=secondary bg=faint(error)

      """
    }
  }

  @Test
  func `the highlighted button has the cursor before it, with or without colour`()
    async throws
  {
    let ordinary = Confirm("Promote v2.14.0?", action: "Promote")
    let destructive = ordinary.destructive()

    let unicode = try await drawnPicture(
      ordinary, columns: 50, rows: 2, profile: .noColor)
    let ascii = try await drawnPicture(
      destructive, columns: 60, rows: 2, profile: .ascii)

    #expect(unicode.rows[1] == " ⚠ Promote v2.14.0?  ❯ ▐Promote  y▌   Cancel  esc")
    #expect(ascii.rows[1] == " [!] Promote v2.14.0?    [Promote  y] > Cancel  esc")
  }
}
