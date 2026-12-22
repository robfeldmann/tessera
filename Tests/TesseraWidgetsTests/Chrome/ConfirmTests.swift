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

  var wheelTurns = 0
  /// Whether an answer closes the confirm; when false it stays, so a second answer to one
  /// gesture would show.
  var closesOnAnswer = true

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SelectableRows(rows: ["alpha", "beta"], selection: selection) { [self] id in
        selection = id
      }
      WheelCounter { [self] in wheelTurns += 1 }
      if asks {
        Confirm("Roll back v2.14.0?", action: "Roll back")
          .destructive(isDestructive)
          .onConfirm { [self] in
            answers.append("confirm")
            asks = !closesOnAnswer
          }
          .onCancel { [self] in
            answers.append("cancel")
            asks = !closesOnAnswer
          }
      }
    }
    .keyBinding("q", label: "quit") { [self] in quits += 1 }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// A row that counts the wheel turned over it.
private struct WheelCounter: InteractiveKind {
  static var role: String { "wheel-counter" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    []
  }

  let turned: () -> Void

  var pointerEvents: PointerInterest {
    .wheel
  }

  var body: some View {
    TesseraCore.Text("wheel")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    if case .scroll = pointer.kind {
      return DescribedEvent(name: "turn")
    }
    return nil
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    turned()
    return .handled
  }
}

@MainActor
private func makeGraph(for app: AskingApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 60, rows: 7))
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

private func release(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

private func wheel(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: column, row: row))
  )
}

/// The middle cell of the confirm's button titled `title`.
@MainActor
private func button(_ title: String, in graph: ViewGraph) throws -> TerminalPosition {
  let node = try #require(
    graph.diagnostics.nodes.first {
      $0.viewDescription?.role == "button"
        && $0.viewDescription?.props["title"] == .string(title)
    })
  return TerminalPosition(
    column: node.frame.origin.column + node.frame.size.columns / 2,
    row: node.frame.origin.row)
}

/// The style of the cell at `column` on `row` of `picture`, as its style legend names it.
private func cellStyle(_ picture: DrawnPicture, row: Int, column: Int) throws -> String {
  let lines = picture.styles.split(separator: "\n", omittingEmptySubsequences: false)
  let grid = try #require(lines.firstIndex(of: "── style ──"))
  let legend = try #require(lines.firstIndex(of: "── legend ──"))
  let letter = try #require(Array(lines[grid + 1 + row]).dropFirst(column).first)
  let entry = try #require(lines[(legend + 1)...].first { $0.first == letter })
  return entry.dropFirst(3).trimmingCharacters(in: .whitespaces)
}

/// The value of the `name=` word of a cell's style, `nil` when it has none.
private func styleWord(_ name: String, in style: String) -> Substring? {
  style.split(separator: " ").first { $0.hasPrefix("\(name)=") }?
    .dropFirst(name.count + 1)
}

/// The column of the first cell of `text` on `row` of `picture`.
private func column(of text: String, row: Int, in picture: DrawnPicture) throws -> Int {
  let cells = Array(picture.rows[row])
  let wanted = Array(text)
  return try #require(
    cells.indices.first { Array(cells.dropFirst($0).prefix(wanted.count)) == wanted })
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

  @Test(arguments: [30, 60])
  func `a press above the buttons presses neither where buttons take adjacent rows`(
    columns: Int
  ) throws {
    let app = AskingApp()
    let graph = ViewGraph(
      root: { app.body.buttonPressArea(.adjacentRows) },
      size: TerminalSize(columns: columns, rows: 7))
    graph.layoutIfNeeded()
    let row = try button("Roll back", in: graph).row

    // The row above holds the question at 30 columns and the rule at 60.
    for column in 0..<columns {
      send(click(column: column, row: row - 1), to: app, graph: graph)
      send(release(column: column, row: row - 1), to: app, graph: graph)
    }

    #expect(app.answers.isEmpty)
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
  func `the question takes a row above the buttons where it does not fit beside them`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back").destructive(),
      columns: 40, rows: 2)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       ⚠ Roll back v2.14.0?
         ▐Roll back  y▌ ❯ Cancel  esc
      ── style ──
      AAABBBBBBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAAA
      ACADEEEEEEEEEFFFDACABBBBBBGGGGGAAAAAAAAA
      ── legend ──
      .  default
      A  fg=error bg=faint(error)
      B  fg=primary bg=faint(error)
      C  fg=focus bg=faint(error) bold
      D  fg=destructive bg=faint(error)
      E  fg=contrast bg=destructive bold
      F  fg=contrast bg=destructive
      G  fg=secondary bg=faint(error)

      """
    }
  }

  @Test
  func `a question wider than the row is cut on its own row with an ellipsis`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm(
        "Promote v2.14.0 to 50% of production traffic in eu-west-1?", action: "Promote"),
      columns: 40, rows: 2)

    #expect(picture.rows[0] == " ⚠ Promote v2.14.0 to 50% of…")
    #expect(picture.rows[1].contains("Promote  y"))
  }

  @Test
  func `a question that fits beside the buttons keeps the rule above its one row`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back").destructive(),
      columns: 60, rows: 2)

    #expect(picture.rows[0] == String(repeating: "─", count: 60))
    #expect(picture.rows[1].hasPrefix(" ⚠ Roll back v2.14.0?"))
  }

  @Test(arguments: [false, true])
  func `the confirm takes two rows at a narrow width as at a wide one`(
    destructive: Bool
  ) {
    let confirm = Confirm("Promote v2.14.0 to 50% of production?", action: "Promote")
      .destructive(destructive)

    let heights = [20, 40, 62, 120].map {
      measuredSize(confirm, ProposedSize(width: $0, height: nil)).rows
    }

    #expect(heights == [2, 2, 2, 2])
  }

  @Test(arguments: [40, 80])
  func `a confirm holds one Cancel button whatever its width`(columns: Int) throws {
    let graph = ViewGraph(
      root: { Confirm("Roll back v2.14.0?", action: "Roll back").destructive() },
      size: TerminalSize(columns: columns, rows: 2))
    graph.layoutIfNeeded()

    let cancels = graph.diagnostics.nodes.filter {
      $0.viewDescription?.role == "button"
        && $0.viewDescription?.props["title"] == .string("Cancel")
    }

    #expect(cancels.count == 1)
  }

  @Test
  func
    `a destructive ask keeps the highlight on Cancel where the question has its own row`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back").destructive(),
      columns: 40, rows: 2, profile: .noColor)
    let cancel = try column(of: "Cancel", row: 1, in: picture)
    let row = Array(picture.rows[1])

    #expect(picture.rows[0] == " ⚠ Roll back v2.14.0?")
    #expect(row[cancel - 2] == "❯")
    #expect(!picture.rows[1].contains("❯ [Roll back"))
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

    #expect(unicode.rows[1] == " ⚠ Promote v2.14.0?  ❯ [Promote  y]   Cancel  esc")
    #expect(ascii.rows[1] == " [!] Promote v2.14.0?    [Promote  y] > Cancel  esc")
  }

  @Test
  func `a destructive ask's button is a solid chip that stands apart from the row`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Undo the release?", action: "Roll back").destructive(),
      columns: 60, rows: 2, profile: .dark)
    let label = try column(of: "Roll back", row: 1, in: picture)

    let row = try cellStyle(picture, row: 1, column: 0)
    let cap = try cellStyle(picture, row: 1, column: label - 1)
    let title = try cellStyle(picture, row: 1, column: label)

    let rowFill = try #require(styleWord("bg", in: row))
    #expect(styleWord("bg", in: title) != rowFill)
    #expect(styleWord("fg", in: cap) != rowFill)
    #expect(styleWord("fg", in: cap) == styleWord("bg", in: title))
  }

  @Test(arguments: [false, true])
  func `with no colour the confirming button is unreversed on the reversed row`(
    destructive: Bool
  ) async throws {
    let picture = try await drawnPicture(
      Confirm("Undo the release?", action: "Roll back").destructive(destructive),
      columns: 60, rows: 2, profile: .noColor)
    let label = try column(of: "Roll back", row: 1, in: picture)

    let row = try cellStyle(picture, row: 1, column: 0)
    let title = try cellStyle(picture, row: 1, column: label)

    #expect(row.contains("reverse"))
    #expect(!title.contains("reverse"))
    #expect(title.contains("bold"))
    #expect(Array(picture.rows[1])[label - 1] == "[")
  }

  @Test(arguments: ["esc", "enter", "tab", "left", "right", "shift-tab", "shift+tab", ""])
  func `a key the confirm keeps for itself or cannot read is refused`(key: String) {
    #expect(Confirm.refuses(key))
  }

  @Test(arguments: ["y", "r", "f5"])
  func `a key the confirm can read and does not keep is accepted`(key: String) {
    #expect(!Confirm.refuses(key))
  }

  @Test
  func `a refused key traps before the confirm draws`() async {
    await #expect(processExitsWith: .failure) {
      _ = Confirm("Roll back?", action: "Roll back").keyboardShortcut("esc")
    }
    await #expect(processExitsWith: .failure) {
      _ = Confirm("Roll back?", action: "Roll back").keyboardShortcut("shift-tab")
    }
  }

  @Test
  func `a click on each button answers once with a press and a release`() throws {
    let confirming = AskingApp()
    let cancelling = AskingApp()
    confirming.closesOnAnswer = false
    cancelling.closesOnAnswer = false
    let confirmingGraph = makeGraph(for: confirming)
    let cancellingGraph = makeGraph(for: cancelling)
    let action = try button("Roll back", in: confirmingGraph)
    let cancel = try button("Cancel", in: cancellingGraph)

    send(
      click(column: action.column, row: action.row),
      release(column: action.column, row: action.row),
      to: confirming, graph: confirmingGraph)
    send(
      click(column: cancel.column, row: cancel.row),
      release(column: cancel.column, row: cancel.row),
      to: cancelling, graph: cancellingGraph)

    #expect(confirming.answers == ["confirm"])
    #expect(cancelling.answers == ["cancel"])
  }

  @Test
  func `a press on a button let go on the other or off the confirm answers nothing`()
    throws
  {
    let app = AskingApp()
    let graph = makeGraph(for: app)
    let action = try button("Roll back", in: graph)
    let cancel = try button("Cancel", in: graph)

    send(click(column: action.column, row: action.row), to: app, graph: graph)
    #expect(app.answers.isEmpty)
    send(release(column: cancel.column, row: cancel.row), to: app, graph: graph)
    send(
      click(column: cancel.column, row: cancel.row),
      release(column: action.column, row: action.row), to: app, graph: graph)
    send(
      click(column: action.column, row: action.row), release(column: 2, row: 1), to: app,
      graph: graph)

    #expect(app.answers.isEmpty)
    #expect(app.asks)
  }

  @Test
  func `a press and a release outside the confirm cancel it once`() {
    let app = AskingApp()
    app.closesOnAnswer = false
    let graph = makeGraph(for: app)

    send(click(column: 2, row: 1), release(column: 2, row: 1), to: app, graph: graph)

    #expect(app.answers == ["cancel"])
  }

  @Test
  func `the wheel is taken and moves nothing under the confirm`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(wheel(column: 1, row: 2), to: app, graph: graph)

    #expect(app.wheelTurns == 0)
    #expect(app.answers.isEmpty)
  }

  @Test
  func `the wheel over the confirm's own row is taken and applies nothing`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(wheel(column: 2, row: 4), to: app, graph: graph)

    #expect(app.applied.isEmpty)
    #expect(app.wheelTurns == 0)
    #expect(app.answers.isEmpty)
  }

  @Test
  func `the wheel reaches the page again once the confirm is answered`() {
    let app = AskingApp()
    let graph = makeGraph(for: app)

    send(press(.escape), wheel(column: 1, row: 2), to: app, graph: graph)

    #expect(app.wheelTurns == 1)
  }
}
