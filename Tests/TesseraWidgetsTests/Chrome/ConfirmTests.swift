import InlineSnapshotTesting
import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private struct Branch: Identifiable {
  var id: String
}

@Observable @MainActor private final class Asked: @unchecked Sendable {
  var branch: Branch? = Branch(id: "main")
  var deleted: [String] = []
}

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
        Confirm(
          "Roll back v2.14.0?", action: "Roll back",
          role: isDestructive ? .destructive : nil
        ) { [self] in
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
    TextRows("wheel")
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
    let confirm = Confirm("Restart pod?", action: "Restart") {}
    var state = Confirm("Roll back?", action: "Roll back", role: .destructive) {}
      .makeViewState()

    confirm.reconcile(&state, isFocused: false)

    #expect(state.highlighted == .confirm)
  }

  @Test
  func `the question takes a row above the buttons where it does not fit beside them`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back", role: .destructive) {},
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
  func `a question wider than the row wraps above the buttons`() async throws {
    let picture = try await drawnPicture(
      Confirm(
        "Promote v2.14.0 to 50% of production traffic in eu-west-1?", action: "Promote"
      ) {},
      columns: 40, rows: 3)

    #expect(picture.rows[0] == " ⚠ Promote v2.14.0 to 50% of production")
    #expect(picture.rows[1].contains("traffic in eu-west-1?"))
    #expect(picture.rows[2].contains("Promote  y"))
  }

  @Test
  func `a question that fits beside the buttons keeps the rule above its one row`()
    async throws
  {
    let picture = try await drawnPicture(
      Confirm("Roll back v2.14.0?", action: "Roll back", role: .destructive) {},
      columns: 60, rows: 2)

    #expect(picture.rows[0] == String(repeating: "─", count: 60))
    #expect(picture.rows[1].hasPrefix(" ⚠ Roll back v2.14.0?"))
  }

  @Test(arguments: [40, 80])
  func `a confirm holds one Cancel button whatever its width`(columns: Int) throws {
    let graph = ViewGraph(
      root: { Confirm("Roll back v2.14.0?", action: "Roll back", role: .destructive) {} },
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
      Confirm("Roll back v2.14.0?", action: "Roll back", role: .destructive) {},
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
    let ordinary = Confirm("Promote v2.14.0?", action: "Promote") {}
    let destructive = Confirm("Promote v2.14.0?", action: "Promote", role: .destructive) {
    }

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
      Confirm("Undo the release?", action: "Roll back", role: .destructive) {},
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
      Confirm(
        "Undo the release?", action: "Roll back", role: destructive ? .destructive : nil
      ) {},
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
    #expect(Confirm.refuses([key]))
  }

  @Test(arguments: ["y", "r", "f5"])
  func `a key the confirm can read and does not keep is accepted`(key: String) {
    #expect(!Confirm.refuses([key]))
  }

  @Test
  func `a refused key traps before the confirm draws`() async {
    await #expect(processExitsWith: .failure) {
      _ = Confirm("Roll back?", action: "Roll back") {}.keyboardShortcut("esc")
    }
    await #expect(processExitsWith: .failure) {
      _ = Confirm("Roll back?", action: "Roll back") {}.keyboardShortcut("shift-tab")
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

/// What a page with a confirm over two nested overlays holds, and what was answered.
@MainActor
private final class Nest {
  var asks = false
  var outer = true
  var inner = true
  var question = "Delete it?"
  var answers: [String] = []

  var overlaid: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Written before the overlays: where it is written places nothing.
      Confirm("Delete it?", isPresented: binding, action: "Delete") { [self] in
        answers.append("delete")
      }
      .onCancel { [self] in answers.append("cancel") }
      Overlay(
        "Outer", isPresented: Binding(get: { self.outer }, set: { self.outer = $0 })
      ) {
        Overlay(
          "Inner", isPresented: Binding(get: { self.inner }, set: { self.inner = $0 })
        ) {
          SelectableRows(rows: ["alpha", "beta"], selection: "beta") { [self] id in
            answers.append(id)
          }
        }
        .modal()
      }
      .modal()
    }
  }

  var bare: some View {
    Confirm(question, isPresented: binding, action: "Delete") { [self] in
      answers.append("delete")
    }
    .onCancel { [self] in answers.append("cancel") }
  }

  var unbound: some View {
    Confirm(question, action: "Delete") { [self] in answers.append("delete") }
  }

  private var binding: Binding<Bool> {
    Binding(get: { self.asks }, set: { self.asks = $0 })
  }
}

@MainActor
@Suite
struct `Confirm presentation` {
  /// The ways a confirm ends, each with what it answers.
  private enum Ending: CaseIterable {
    case key, escape, enter, moveAndEnter, pressConfirm, pressCancel, pressOutside

    var answer: String {
      switch self {
      case .key, .moveAndEnter, .pressConfirm: "delete"
      case .escape, .enter, .pressCancel, .pressOutside: "cancel"
      }
    }

    @MainActor func take(on screen: StyledScreen) throws {
      switch self {
      case .key: screen.press(.character("y"))
      case .escape: screen.press(.escape)
      case .enter:
        screen.press(.right)
        screen.press(.enter)
      case .moveAndEnter: screen.press(.enter)
      case .pressConfirm: try screen.click("▐Delete")
      case .pressCancel: try screen.click("Cancel")
      case .pressOutside:
        for kind in [MouseEventKind.press(.left), .release(.left)] {
          screen.graph.layoutIfNeeded()
          _ = screen.graph.dispatch(
            .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: 0, row: 0))))
        }
      }
    }
  }

  @Test
  func `a confirm over nested overlays takes the keys and gives them back`() {
    let nest = Nest()
    let screen = StyledScreen(columns: 60, rows: 16) { nest.overlaid }
    screen.press(.tab)
    screen.graph.update()
    let focused = screen.graph.focusedIdentity
    nest.asks = true
    #expect(screen.text.contains("Delete it?"))
    #expect(screen.graph.focusedIdentity != focused)

    screen.press(.enter)
    #expect(nest.answers == ["delete"])
    #expect(!screen.text.contains("Delete it?"))
    #expect(focused != nil && screen.graph.focusedIdentity == focused)

    screen.press(.up)
    screen.press(.enter)
    #expect(nest.answers == ["delete", "alpha"])
    #expect(nest.inner)
  }

  @Test(arguments: Ending.allCases)
  private func `every ending sets the binding back and answers once`(ending: Ending)
    throws
  {
    let nest = Nest()
    nest.asks = true
    let screen = StyledScreen(columns: 60, rows: 8) { nest.bare }
    #expect(screen.text.contains("Delete it?"))

    try ending.take(on: screen)

    #expect(!nest.asks)
    #expect(nest.answers == [ending.answer])
    #expect(!screen.text.contains("Delete it?"))
  }

  @Test
  func `a confirm with no binding stays closed until it asks something else`() {
    let nest = Nest()
    let screen = StyledScreen(columns: 60, rows: 8) { nest.unbound }

    screen.press(.character("y"))
    #expect(!screen.text.contains("Delete it?"))
    screen.press(.character("y"))
    #expect(nest.answers == ["delete"])

    nest.question = "Delete the rest?"
    #expect(screen.text.contains("Delete the rest?"))
    nest.question = "Delete it?"
    #expect(screen.text.contains("Delete it?"))
  }

  @Test
  func `a narrow window wraps the question and cuts neither button`() throws {
    let nest = Nest()
    nest.asks = true
    nest.question = "Delete the branch and all it holds?"
    let screen = StyledScreen(columns: 20, rows: 10) { nest.bare }

    let text = screen.text
    for word in ["Delete", "the", "branch", "and", "all", "it", "holds?", "Cancel  esc"] {
      #expect(text.contains(word), "\(text)")
    }
    #expect(text.contains("▐Delete  y▌"), "\(text)")
    #expect(!text.contains("…"), "\(text)")
  }

  @Test
  func `a confirm that is asking follows the window's size`() {
    let nest = Nest()
    nest.asks = true
    let screen = StyledScreen(columns: 60, rows: 8) { nest.bare }
    screen.press(.right)
    let wide = screen.text

    screen.graph.resize(to: TerminalSize(columns: 20, rows: 8))
    screen.graph.update()
    let narrow = drawnText(of: screen.graph, columns: 20, rows: 8)
    #expect(narrow.contains("▐Delete  y▌"), "\(narrow)")
    #expect(narrow.contains("Cancel  esc"), "\(narrow)")
    screen.graph.resize(to: TerminalSize(columns: 60, rows: 8))

    #expect(screen.text == wide)
    screen.press(.enter)
    #expect(nest.answers == ["cancel"])
  }

  @Test(
    arguments: [(20, 6), (20, 3), (10, 4)],
    ["Delete", "Delete every branch of the repository", "削除する すべてのブランチ"])
  func `a window short of rows cuts the question and keeps both buttons`(
    size: (columns: Int, rows: Int), action: String
  ) {
    let screen = StyledScreen(columns: size.columns, rows: size.rows) {
      Confirm(
        "Delete the branch and all it holds? 枝とそのすべてを削除しますか?",
        action: action, role: .destructive
      ) {}
    }

    let text = screen.text

    #expect(text.contains("Cancel"), "\(text)")
    // The first letter of the confirming label: a wide one leaves no room for the second.
    #expect(text.contains(action.prefix(1)), "\(text)")
    #expect(text.contains("…"), "\(text)")
  }

  @Test(arguments: [(20, 3), (12, 6)])
  func `nothing of the confirming button is drawn or clicked beside Cancel`(
    size: (columns: Int, rows: Int)
  ) throws {
    var answers: [String] = []
    func screen() -> StyledScreen {
      StyledScreen(columns: size.columns, rows: size.rows) {
        Confirm(
          "Sure?", action: "Delete everything for good now", role: .destructive
        ) { answers.append("confirm") }
        .onCancel { answers.append("cancel") }
      }
    }
    let first = screen()
    first.graph.layoutIfNeeded()
    let cancel = try #require(
      first.graph.diagnostics.nodes.first {
        $0.viewDescription?.role == "button"
          && $0.viewDescription?.props["title"] == .string("Cancel")
      }
    ).frame
    let row = cancel.origin.row
    let columns = cancel.origin.column..<cancel.origin.column + cancel.size.columns
    let line = first.text.split(separator: "\n", omittingEmptySubsequences: false)[row]
    for (column, cell) in line.enumerated() where !columns.contains(column) {
      #expect(cell == " " || cell == "❯", "column \(column) of \(first.text)")
    }

    for column in 0..<size.columns where !columns.contains(column) {
      let screen = screen()
      screen.graph.layoutIfNeeded()
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        _ = screen.graph.dispatch(
          .mouse(
            MouseEvent(
              kind: kind, position: TerminalPosition(column: column, row: row))))
      }
    }

    #expect(!answers.contains("confirm"), "\(first.text)")
  }

  @Test
  func `a new item asked in the same words places the highlight again`() {
    let asked = Asked()
    let branch = Binding<Branch?> {
      asked.branch
    } set: {
      asked.branch = $0
    }
    let screen = StyledScreen(columns: 60, rows: 6) {
      Confirm("Delete it?", item: branch, action: "Delete", role: .destructive) {
        asked.deleted.append($0.id)
      }
    }
    screen.press(.left)

    asked.branch = Branch(id: "topic")
    screen.graph.update()
    screen.press(.enter)

    #expect(asked.deleted.isEmpty)
    #expect(asked.branch == nil)
  }

  @Test(arguments: [KeyCode.character("y"), .escape], [false, true])
  func `an item's confirm hands the item over and empties the binding`(
    code: KeyCode, isFixed: Bool
  ) {
    let asked = Asked()
    let branch = Binding<Branch?> {
      asked.branch
    } set: {
      asked.branch = $0
    }
    let screen = StyledScreen(columns: 40, rows: 6) {
      if isFixed {
        Confirm("Delete main?", item: branch, action: "Delete") {
          asked.deleted.append($0.id)
        }
      } else {
        Confirm(item: branch, action: "Delete") {
          "Delete \($0.id)?"
        } perform: {
          asked.deleted.append($0.id)
        }
      }
    }
    #expect(screen.text.contains("Delete main?"))

    screen.press(code)

    #expect(asked.deleted == (code == .escape ? [] : ["main"]))
    #expect(asked.branch == nil)
    #expect(!screen.text.contains("Delete main?"))
  }

  @Test
  func `a confirm with neither a question nor an action is not presented`() {
    let screen = StyledScreen(columns: 30, rows: 4) { Confirm("", action: "") {} }
    screen.graph.layoutIfNeeded()

    let taken = screen.graph.dispatch(.key(Key(code: .escape)))

    let isBlank = screen.text.allSatisfy(\.isWhitespace)
    #expect(isBlank)
    #expect(taken == .ignored)
  }
}
