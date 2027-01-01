import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

// MARK: - The page's states

/// The page's `default` state: every variant, the compact size, a pressed, a busy and a
/// disabled button.
@MainActor
@ViewBuilder
private func defaultState() -> some View {
  VStack(spacing: .md) {
    HStack(spacing: .sm) {
      Button("Deploy", role: .primary).keyboardShortcut("cmd", "enter")
      Button("Refresh", icon: .repeat).keyboardShortcut("r")
      Button("Follow").pressed().buttonStyle(.plain)
      Button("Delete", role: .destructive).help("Delete this deploy")
      Button("Cancel").disabled()
    }
    HStack(spacing: .sm) {
      Button("Approve").controlSize(.sm)
      Button("Retry", icon: .repeat).controlSize(.sm)
      Button("Saving").controlSize(.sm).busy()
      Button("Publish").controlSize(.sm).disabled(reason: "Log in to publish")
      Button(icon: .more).controlSize(.sm).help("Other choices")
      Button("Filter").controlSize(.sm).pressed().tone(.accent).buttonStyle(.plain)
    }
    HStack(spacing: .sm) {
      Button("Deploying", icon: .rocket, role: .primary).busy()
      Button("Rerun", icon: .repeat)
    }
  }
}

/// The page's `busy` states: a compact primary `Save`, working, and finished.
@MainActor
@ViewBuilder
private func busyState(step: Int) -> some View {
  switch step {
  case 0:
    Button("Save", role: .primary).controlSize(.sm)
  case 1:
    Button("Save", role: .primary).controlSize(.sm).busy()
  default:
    Button("Save", role: .primary).controlSize(.sm).disabled(reason: "Already saved")
  }
}

/// The keys of the screen the page's `keys` state draws: three buttons over a legend.
@MainActor
private func keysState() -> some View {
  keysScreen {
    VStack(spacing: .none) {
      TextRows("Deploy vale-api 1.4.2 to production?")
      TextRows("")
      HStack(spacing: .sm) {
        Button("Deploy", role: .primary).keyboardShortcut("cmd", "enter")
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Logs")
      }
      TextRows("")
      KeyLegend()
    }
  }
}

/// A view that declares the keys of the rest of the keys state's screen.
private struct ScreenKeys<Content: View>: InteractiveKind {
  static var role: String { "screenKeys" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let content: Content

  var keyBindings: [KeyDeclaration] {
    func declare(_ code: KeyCode, _ label: String, _ priority: KeyLegendPriority)
      -> KeyDeclaration
    {
      KeyDeclaration(
        KeyPattern(code), label: label, event: DescribedEvent(name: label),
        priority: priority)
    }
    return [
      declare(.up, "move", .high), declare(.down, "move", .high),
      declare(.tab, "next pane", 700), declare(.character("q"), "quit", 600),
    ]
  }

  var body: some View {
    content
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private func keysScreen<Content: View>(@ViewBuilder _ content: () -> Content) -> some View
{
  ScreenKeys(content: content())
}

// MARK: - The kind

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button kind` {
  @Test(arguments: [80, 40])
  func `the default state is the page's wireframe`(columns: Int) async throws {
    try await expectWireframe("default-\(columns)", columns: columns) { defaultState() }
  }

  @Test(arguments: [("busy", 0), ("busy-step-1", 1), ("busy-step-2", 2)], [80, 40])
  func `the busy states are the page's wireframes`(
    state: (String, Int), columns: Int
  ) async throws {
    try await expectWireframe("\(state.0)-\(columns)", columns: columns) {
      busyState(step: state.1)
    }
  }

  @Test
  func `the keys state at 80 columns leaves the keys the buttons show out of the legend`()
    async throws
  {
    let wireframe = try Wireframe.fence("docs/design/kinds/button.md", "keys-80")
    try await expectKeys(wireframe, columns: 80)
  }

  @Test
  func `the keys state at 40 columns leaves the keys the buttons show out of the legend`()
    async throws
  {
    let wireframe = try Wireframe.fence("docs/design/kinds/button.md", "keys-40")
    try await expectKeys(wireframe, columns: 40)
  }

  @Test
  func `the ASCII default state at 40 columns is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/button.md", "default-ascii-40")
    let screen = try await screen(
      of: { defaultState() }, columns: 40, rows: wireframe.rowCount, profile: ascii)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the anatomy is a default button with an icon and a key`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/button.md", "anatomy")
    let screen = try await screen(
      of: { Button("Refresh", icon: .repeat).keyboardShortcut("r") },
      columns: 14, rows: 1, profile: probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }
}

@MainActor
private func expectKeys(_ wireframe: Wireframe, columns: Int) async throws {
  let screen = try await screen(
    of: { keysState() }, columns: columns, rows: wireframe.rowCount, profile: probe)
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(difference == nil, "keys-\(columns): \(difference.map { "\($0)" } ?? "")")
}

@MainActor
private func expectWireframe<Content: View>(
  _ id: String, columns: Int,
  @ViewBuilder _ content: @escaping @MainActor @Sendable () -> Content
) async throws {
  let wireframe = try Wireframe.fence("docs/design/kinds/button.md", id)
  let screen = try await screen(
    of: content, columns: columns, rows: wireframe.rowCount, profile: probe)
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(difference == nil, "\(id): \(difference.map { "\($0)" } ?? "")")
}

// MARK: - Interaction

/// An app with three buttons, one to a row: `Deploy` on Cmd-Enter, `Refresh` on `r` and
/// `Logs` with no key.
private final class ButtonApp: Application {
  var deploys = 0
  var refreshes = 0
  var logs = 0
  var isRefreshDisabled = false
  var isRefreshBusy = false
  var isRefreshInert = false
  private(set) var applied: [InputEvent] = []

  var counts: [Int] { [deploys, refreshes, logs] }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button("Deploy", role: .primary) { self.deploys += 1 }
        .keyboardShortcut("cmd", "enter")
      Button("Refresh", icon: .repeat) { self.refreshes += 1 }.keyboardShortcut("r")
        .disabled(isRefreshDisabled).busy(isRefreshBusy).inert(isRefreshInert)
      Button("Logs") { self.logs += 1 }
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private let refreshKey = InputEvent.key(Key(code: .character("r")))
private let deployKey = InputEvent.key(Key(code: .enter, modifiers: .super))

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// A press of `button` at a cell and its release there.
private func click(column: Int, row: Int, _ button: MouseButton = .left) -> [InputEvent] {
  [
    mouse(.press(button), column: column, row: row),
    mouse(.release(button), column: column, row: row),
  ]
}

@MainActor
private func makeGraph(for app: ButtonApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 3))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func node(_ label: String, in graph: ViewGraph) throws -> NodeIdentity {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.label == label })
    .identity
}

@MainActor
private func run(_ events: [InputEvent], on app: ButtonApp, in graph: ViewGraph)
  -> [EventDisposition]
{
  events.map { Step.run(app, graph: graph, event: $0, isolation: MainActor.shared) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button interaction` {
  @Test
  func `a button's key and the click it declares end in equal models`() throws {
    let byKey = ButtonApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = ButtonApp()
    let eventGraph = makeGraph(for: byEvent)

    let dispositions = run([deployKey, refreshKey, refreshKey], on: byKey, in: keyGraph)
    for label in ["Deploy", "Refresh", "Refresh"] {
      try Step.deliver(
        DescribedEvent(name: "click"), to: node(label, in: eventGraph), graph: eventGraph,
        isolation: MainActor.shared)
    }

    #expect(dispositions == [.handled, .handled, .handled])
    #expect(byKey.counts == [1, 2, 0])
    #expect(byKey.counts == byEvent.counts)
    #expect(byKey.applied.isEmpty)
  }

  @Test
  func `a click on a button and its key end in equal models without moving focus`() {
    let byKey = ButtonApp()
    let keyGraph = makeGraph(for: byKey)
    let byClick = ButtonApp()
    let clickGraph = makeGraph(for: byClick)

    let keyed = run([deployKey, refreshKey, refreshKey], on: byKey, in: keyGraph)
    let clicked = run(
      click(column: 3, row: 0) + click(column: 1, row: 1) + click(column: 12, row: 1),
      on: byClick, in: clickGraph)

    #expect(keyed == [.handled, .handled, .handled])
    #expect(clicked == Array(repeating: .handled, count: 6))
    #expect(byClick.counts == [1, 2, 0])
    #expect(byKey.counts == byClick.counts)
    #expect(clickGraph.focusedIdentity == nil)
    #expect(keyGraph.focusedIdentity == nil)
    #expect(byClick.applied.isEmpty)
  }

  @Test
  func `a button with no key is reached by the pointer alone`() {
    let app = ButtonApp()
    let graph = makeGraph(for: app)

    let clicked = run(click(column: 2, row: 2), on: app, in: graph)
    let declared = graph.keyDeclarations().map(\.declaration.label)

    #expect(clicked == [.handled, .handled])
    #expect(app.counts == [0, 0, 1])
    #expect(declared == ["deploy", "refresh"])
  }

  @Test
  func `a button takes no focus and Tab reaches the app`() {
    let app = ButtonApp()
    let graph = makeGraph(for: app)
    let tab = InputEvent.key(Key(code: .tab))

    let disposition = run([tab], on: app, in: graph)

    #expect(graph.focusOrder.isEmpty)
    #expect(disposition == [.ignored])
    #expect(app.applied == [tab])
  }

  @Test
  func `a disabled button declares no key, takes no click, and its key reaches the app`()
  {
    let app = ButtonApp()
    app.isRefreshDisabled = true
    let graph = makeGraph(for: app)

    let sent = run([refreshKey] + click(column: 1, row: 1), on: app, in: graph)
    let declared = graph.keyDeclarations().map(\.declaration.label)

    #expect(sent == [.ignored, .ignored, .ignored])
    #expect(app.refreshes == 0)
    #expect(app.applied == [refreshKey] + click(column: 1, row: 1))
    #expect(declared == ["deploy"])
  }

  @Test
  func `an inert button declares no key, takes no click, and its key reaches the app`() {
    let app = ButtonApp()
    app.isRefreshInert = true
    let graph = makeGraph(for: app)

    let sent = run([refreshKey] + click(column: 1, row: 1), on: app, in: graph)
    let declared = graph.keyDeclarations().map(\.declaration.label)

    #expect(sent == [.ignored, .ignored, .ignored])
    #expect(app.refreshes == 0)
    #expect(app.applied == [refreshKey] + click(column: 1, row: 1))
    #expect(declared == ["deploy"])
  }

  @Test
  func `a busy button consumes its key and its click and sends nothing`() {
    let app = ButtonApp()
    app.isRefreshBusy = true
    let graph = makeGraph(for: app)

    let sent = run([refreshKey] + click(column: 1, row: 1), on: app, in: graph)

    #expect(sent == [.handled, .handled, .ignored])
    #expect(app.counts == [0, 0, 0])
    #expect(app.applied == [mouse(.release(.left), column: 1, row: 1)])
  }

  @Test
  func `a secondary click sends nothing`() {
    let app = ButtonApp()
    let graph = makeGraph(for: app)

    let sent = run(click(column: 2, row: 0, .right), on: app, in: graph)

    #expect(sent == [.ignored, .ignored])
    #expect(app.counts == [0, 0, 0])
  }

  @Test
  func `a key shown on a button is drawn, and one the spinner replaces is not`() {
    let app = ButtonApp()
    let graph = makeGraph(for: app)
    let shown = graph.keyDeclarations().map(\.declaration.isDrawn)

    let busy = Button("Save") {}.keyboardShortcut("s").busy()
    let busyWithIcon = Button("Save", icon: .save) {}.keyboardShortcut("s").busy()

    #expect(shown == [true, true])
    #expect(busy.keyBindings.map(\.isDrawn) == [false])
    #expect(busyWithIcon.keyBindings.map(\.isDrawn) == [true])
  }

  @Test
  func `an icon button is labelled in the legend by its tooltip`() {
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          Button(icon: .more) {}.keyboardShortcut("m").help("Other choices")
          Button("Save", icon: .save) {}.keyboardShortcut("s").help("Save the file")
          Button(icon: .more) {}.keyboardShortcut("x")
        }
      }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()

    #expect(
      graph.keyDeclarations().map(\.declaration.label) == [
        "other choices", "save", "press",
      ]
    )
  }

  @Test
  func `a drawn capital is Shift and the letter, and only that chord presses`() {
    final class Counter { var presses = 0 }
    let counter = Counter()
    let graph = ViewGraph(
      root: { Button("Redo") { counter.presses += 1 }.keyboardShortcut("R") },
      size: TerminalSize(columns: 40, rows: 1))
    graph.layoutIfNeeded()
    let app = ButtonApp()

    let plain = run([InputEvent.key(Key(code: .character("r")))], on: app, in: graph)
    let shifted = run(
      [InputEvent.key(Key(code: .character("R"), modifiers: .shift))], on: app, in: graph)

    #expect(plain == [.ignored])
    #expect(shifted == [.handled])
    #expect(counter.presses == 1)
  }

  @Test
  func `the byte a terminal sends for Ctrl and a letter presses its button`() {
    final class Counter { var presses = 0 }
    let counter = Counter()
    let graph = ViewGraph(
      root: {
        Button("Save") { counter.presses += 1 }.keyboardShortcut("ctrl", "s")
      }, size: TerminalSize(columns: 40, rows: 1))
    graph.layoutIfNeeded()
    var parser = InputParser()

    #expect(run(parser.feed(0x13), on: ButtonApp(), in: graph) == [.handled])
    #expect(counter.presses == 1)
  }

  @Test
  func `a letter without a capital of one character keeps its chord`() {
    for letter in ["ß", "ﬁ", "ŉ"] {
      #expect(
        KeyPattern(chord: ["shift", letter])
          == KeyPattern(.character(Character(letter)), modifiers: .shift))
    }
  }

  @Test
  func `a chord of key ids is the key pattern it names`() {
    #expect(KeyPattern(chord: ["cmd", "enter"]) == KeyPattern(.enter, modifiers: .super))
    #expect(KeyPattern(chord: ["r"]) == KeyPattern(.character("r")))
    #expect(KeyPattern(chord: ["R"]) == KeyPattern(.character("R")))
    #expect(KeyPattern(chord: ["shift", "r"]) == KeyPattern(.character("R")))
    #expect(KeyPattern(chord: ["shift", "R"]) == KeyPattern(.character("R")))
    #expect(
      KeyPattern(chord: ["ctrl", "shift", "tab"])
        == KeyPattern(.tab, modifiers: [.control, .shift]))
    #expect(KeyPattern(chord: ["f5"]) == KeyPattern(.function(5)))
    #expect(KeyPattern(chord: ["esc"]) == KeyPattern(.escape))
    #expect(KeyPattern(chord: ["hyper", "r"]) == nil)
    #expect(KeyPattern(chord: ["bogus"]) == nil)
    #expect(KeyPattern(chord: []) == nil)
  }
}

// MARK: - Routing beside other views

/// A kind that takes focus and declares the Down key, as a list does.
private struct Listing: InteractiveKind {
  static var role: String { "listing" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  var takesFocus: Bool { true }

  var keyBindings: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.down), label: "move", event: DescribedEvent(name: "move"))
    ]
  }

  var body: some View {
    TextRows("list")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A kind that takes no focus and, while open, captures every key and declares `x`.
private struct Modal: InteractiveKind {
  static var role: String { "modal" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  var capturesKeys: Bool { true }

  var keyBindings: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("x")), label: "close", event: DescribedEvent(name: "close"))
    ]
  }

  var body: some View {
    TextRows("open")
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private final class BesideApp: Application {
  var refreshes = 0
  var applied: [InputEvent] = []

  var body: some View {
    EmptyView()
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func besideGraph<Content: View>(
  _ app: BesideApp, columns: Int = 30, @ViewBuilder _ beside: () -> Content
) -> ViewGraph {
  let content = beside()
  let graph = ViewGraph(
    root: {
      HStack(spacing: 2) {
        content
        Button("Refresh") { app.refreshes += 1 }.keyboardShortcut("r")
      }
    }, size: TerminalSize(columns: columns, rows: 1))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func step(_ event: InputEvent, _ app: BesideApp, _ graph: ViewGraph)
  -> EventDisposition
{
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button routing` {
  @Test
  func `a button's key presses it while a focusable view beside it has focus`() {
    let app = BesideApp()
    let graph = besideGraph(app) { Listing() }
    let listing = graph.focusOrder.first

    let focused = step(InputEvent.key(Key(code: .tab)), app, graph)
    let pressed = step(refreshKey, app, graph)

    #expect(listing != nil)
    #expect(focused == .handled)
    #expect(graph.focusedIdentity == listing)
    #expect(pressed == .handled)
    #expect(app.refreshes == 1)
    #expect(app.applied.isEmpty)
    #expect(
      KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label) == ["move"])
  }

  @Test
  func `a button's key does not fire and is not listed while another view captures keys`()
  {
    let app = BesideApp()
    let graph = besideGraph(app) { Modal() }

    let pressed = step(refreshKey, app, graph)

    #expect(pressed == .handled)
    #expect(app.refreshes == 0)
    #expect(graph.keyDeclarations().map(\.declaration.label) == ["close"])
    #expect(
      KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label) == ["close"])
  }

  @Test
  func
    `a button clipped wholly out of sight declares no key and its key goes to the app`()
  {
    let app = BesideApp()
    let graph = ViewGraph(
      root: {
        HStack(spacing: 0) {
          Button("Publish everything") { app.refreshes += 1 }.keyboardShortcut("p")
          Button("Zap") { app.refreshes += 100 }.keyboardShortcut("z")
        }
      }, size: TerminalSize(columns: 12, rows: 1))
    graph.layoutIfNeeded()

    let zap = step(InputEvent.key(Key(code: .character("z"))), app, graph)

    #expect(graph.keyDeclarations().map(\.declaration.label) == ["publish everything"])
    #expect(zap == .ignored)
    #expect(app.refreshes == 0)
    #expect(app.applied == [InputEvent.key(Key(code: .character("z")))])
  }

  @Test
  func `a button clipped in part keeps its key`() {
    let app = BesideApp()
    let graph = ViewGraph(
      root: {
        Button("Publish everything") { app.refreshes += 1 }.keyboardShortcut("p")
      }, size: TerminalSize(columns: 12, rows: 1))
    graph.layoutIfNeeded()

    let published = step(InputEvent.key(Key(code: .character("p"))), app, graph)

    #expect(graph.keyDeclarations().map(\.declaration.label) == ["publish everything"])
    #expect(published == .handled)
    #expect(app.refreshes == 1)
  }
}

// MARK: - Looks and degradation

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button looks` {
  private func text(
    _ content: some View, columns: Int = 40, looks: KindLooks = KindLooks()
  ) async throws -> String {
    try await drawnPicture(
      content.environment(\.kindLooks, looks), columns: columns, rows: 1,
      profile: .unicode
    ).rows.joined(separator: "\n")
  }

  @Test
  func `the alternative danger look adds the warn mark to a danger button`() async throws
  {
    var warn = KindLooks()
    warn.buttonDanger = .warnMark

    let drawn = try await text(Button("Delete", role: .destructive))
    let marked = try await text(Button("Delete", role: .destructive), looks: warn)
    let other = try await text(Button("Delete"), looks: warn)

    #expect(drawn == "▐Delete▌")
    #expect(marked == "▐⚠ Delete▌")
    #expect(other == "▐Delete▌")
  }

  @Test
  func `the warn mark leads the icon of a danger button`() async throws {
    var warn = KindLooks()
    warn.buttonDanger = .warnMark

    let marked = try await text(
      Button("Delete", icon: .repeat, role: .destructive), looks: warn)

    #expect(marked == "▐⚠ ↻ Delete▌")
  }

  @Test
  func `a busy button with an icon and a key draws both, as wide as when idle`()
    async throws
  {
    let idle = try await text(Button("Save", icon: .save).keyboardShortcut("s"))
    let busy = try await text(Button("Save", icon: .save).keyboardShortcut("s").busy())
    let noIcon = try await text(Button("Save").keyboardShortcut("s").busy())

    #expect(idle == "▐⎙ Save  s▌")
    #expect(busy == "▐⠋ Save  s▌")
    #expect(noIcon == "▐Save  ⠋▌")
  }

  @Test
  func `a busy button keeps its width in both charsets whether or not its icon is drawn`()
    async throws
  {
    func row(_ button: some View, _ profile: PictureProfile) async throws -> String {
      try await drawnPicture(button, columns: 40, rows: 1, profile: profile).rows[0]
    }
    let keyed = Button("Retry", icon: .repeat).keyboardShortcut("s")

    // `repeat` draws as `↻` in Unicode and has no glyph in ASCII.
    #expect(try await row(keyed, .unicode) == "▐↻ Retry  s▌")
    #expect(try await row(keyed.busy(), .unicode) == "▐⠋ Retry  s▌")
    #expect(try await row(keyed, .ascii) == "[Retry  s]")
    #expect(try await row(keyed.busy(), .ascii) == "[Retry  |]")
  }

  @Test
  func `a busy button whose icon has no glyph draws as one with no icon`() async throws {
    let unmarked = try await drawnPicture(
      Button("Retry", icon: .repeat).busy(), columns: 40, rows: 1, profile: .ascii)
    let plain = try await drawnPicture(
      Button("Retry").busy(), columns: 40, rows: 1, profile: .ascii)

    #expect(unmarked.rows == ["[| Retry]"])
    #expect(unmarked.rows == plain.rows)
  }

  @Test
  func `a busy button's key is drawn only while its icon is`() {
    let busy = Button("Retry", icon: .repeat).keyboardShortcut("s").busy()

    #expect(busy.keyBindings(help: nil, charset: .unicode).map(\.isDrawn) == [true])
    #expect(busy.keyBindings(help: nil, charset: .ascii).map(\.isDrawn) == [false])
  }

  @Test
  func `a capital key draws as Shift and the letter in lower case`() async throws {
    let capital = try await text(Button("Redo").keyboardShortcut("R"))
    let chord = try await text(Button("Redo").keyboardShortcut("cmd", "R"))
    let shifted = try await text(Button("Redo").keyboardShortcut("shift", "R"))
    let lower = try await text(Button("Redo").keyboardShortcut("r"))

    #expect(capital == "▐Redo  ⇧ r▌")
    #expect(chord == "▐Redo  ⌘ ⇧ r▌")
    #expect(shifted == "▐Redo  ⇧ r▌")
    #expect(lower == "▐Redo  r▌")
  }

  @Test
  func `takes the standard size for a size it does not have`() {
    #expect(Button("Feed").controlSize(.lg).controlSize == .md)
    #expect(Button("Feed").controlSize(.sm).controlSize == .sm)
    #expect(Buttons { Button("Feed") }.controlSize(.lg).controlSize == .md)
    #expect(Menu("Pets", items: []).controlSize(.lg).controlSize == .md)
    let picker = Picker(
      "Pet", selection: "dog", options: [PickerOption("Dog", value: "dog")])
    #expect(picker.controlSize(.lg).controlSize == .md)

    // An extra small control is the small one, which only an avatar tells apart.
    #expect(Button("Feed").controlSize(.xs).controlSize == .sm)
    #expect(Buttons { Button("Feed") }.controlSize(.xs).controlSize == .sm)
    #expect(Menu("Pets", items: []).controlSize(.xs).controlSize == .sm)
    #expect(picker.controlSize(.xs).controlSize == .sm)
    #expect(Gauge(value: 0.5).controlSize(.xs).controlSize == .sm)
    #expect(Chart(line: [1.0, 2]).controlSize(.xs).controlSize == .sm)
  }

  @Test
  func `the padded size pads an md button inside its caps and leaves sm alone`()
    async throws
  {
    var padded = KindLooks()
    padded.buttonSize = .padded

    let md = try await text(Button("Deploy"), looks: padded)
    let sm = try await text(Button("Deploy").controlSize(.sm), looks: padded)
    let quiet = try await text(Button("More").buttonStyle(.plain), looks: padded)

    #expect(md == "▐ Deploy ▌")
    #expect(sm == "▐Deploy▌")
    #expect(quiet == "More")
  }

  @Test
  func `no colour keeps the variants apart by attribute alone`() async throws {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Deploy", role: .primary)
        Button("Refresh")
        Button("More").buttonStyle(.plain)
        Button("Delete", role: .destructive)
        Button("Follow").pressed()
        Button("Cancel").disabled()
      }, columns: 60, rows: 1, profile: .noColor)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐Deploy▌  [Refresh]  More  [Delete]  ▐Follow▌  [Cancel]
      ── style ──
      .AAAAAA...............................BBBBBB...CCCCCCCC
      ── legend ──
      .  default
      A  bold reverse
      B  reverse
      C  dim

      """
    }
  }

  @Test
  func `no colour draws a default and a danger button between brackets in their own ink`()
    async throws
  {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Delete", role: .destructive)
        Button("Cancel").disabled()
        Button("More").buttonStyle(.plain)
      }, columns: 40, rows: 1, profile: .noColor)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      [↻ Refresh  r]  [Delete]  [Cancel]  More
      ── style ──
      .A........BBB.............BBBBBBBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
  }

  @Test
  func `no colour draws an enabled button and a disabled one apart by dim alone`()
    async throws
  {
    let enabled = try await drawnPicture(
      Button("Cancel"), columns: 20, rows: 1, profile: .noColor)
    let disabled = try await drawnPicture(
      Button("Cancel").disabled(), columns: 20, rows: 1, profile: .noColor)

    #expect(enabled.rows == ["[Cancel]"])
    #expect(disabled.rows == enabled.rows)
    #expect(enabled.styles.contains("A  dim") == false)
    #expect(disabled.styles.contains("A  dim"))
  }

  @Test
  func `a button with no fill draws brackets, and a filled one keeps its caps`()
    async throws
  {
    let light = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Delete", role: .destructive)
        Button("Follow").pressed()
        Button("Deploy", role: .primary)
        Button("More").buttonStyle(.plain)
      }, columns: 60, rows: 1, profile: .light16)
    let dark = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Delete", role: .destructive)
        Button("Follow").pressed()
      }, columns: 60, rows: 1, profile: .dark16)

    #expect(light.rows == ["[↻ Refresh  r]  [Delete]  [Follow]  ▐Deploy▌  More"])
    #expect(dark.rows == ["▐↻ Refresh  r▌  ▐Delete▌  ▐Follow▌"])
  }

  @Test
  func `no colour draws a button group between brackets and keeps its divider`()
    async throws
  {
    let picture = try await drawnPicture(
      Buttons {
        Button("Roll back", icon: .history).keyboardShortcut("R")
        Button("Logs").keyboardShortcut("l")
      }, columns: 40, rows: 1, profile: .noColor)

    #expect(picture.rows == ["[↺ Roll back  ⇧ r ┊ Logs  l]"])
  }

  @Test
  func `a disabled button is brackets in one dim ink, with no fill, in a dark terminal`()
    async throws
  {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Restart", icon: .repeat).keyboardShortcut("S").disabled()
      }, columns: 40, rows: 1, profile: .dark)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐↻ Refresh  r▌  [↻ Restart  ⇧ s]
      ── style ──
      ABCCCCCCCCDDDA..EEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=#2d2d2d
      B  fg=indexed(14) bg=#2d2d2d
      C  bg=#2d2d2d
      D  fg=#8b8b8b bg=#2d2d2d
      E  fg=#707070

      """
    }
  }

  @Test
  func `a disabled button is brackets in one dim ink, with no fill, in a light terminal`()
    async throws
  {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Restart", icon: .repeat).keyboardShortcut("S").disabled()
      }, columns: 40, rows: 1, profile: .light)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐↻ Refresh  r▌  [↻ Restart  ⇧ s]
      ── style ──
      ABCCCCCCCCDDDA..EEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=#ededed
      B  fg=#006767 bg=#ededed
      C  bg=#ededed
      D  fg=#6d6d6d bg=#ededed
      E  fg=#8f8f8f

      """
    }
  }

  @Test
  func `a disabled button is dim brackets with no fill in 16 colours`() async throws {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("Refresh", icon: .repeat).keyboardShortcut("r")
        Button("Restart", icon: .repeat).keyboardShortcut("S").disabled()
      }, columns: 40, rows: 1, profile: .dark16)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐↻ Refresh  r▌  [↻ Restart  ⇧ s]
      ── style ──
      ABCCCCCCCCDDDA..EEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=indexed(8)
      B  fg=indexed(14) bg=indexed(8)
      C  bg=indexed(8)
      D  bg=indexed(8) dim
      E  dim

      """
    }
  }

  @Test
  func `a pressed quiet button is as wide disabled as enabled, in brackets`() async throws
  {
    let enabled = try await drawnPicture(
      Button("Follow").pressed().buttonStyle(.plain), columns: 20, rows: 1, profile: .dark
    )
    let disabled = try await drawnPicture(
      Button("Follow").pressed().disabled().buttonStyle(.plain), columns: 20, rows: 1,
      profile: .dark)
    #expect(enabled.rows == ["▐Follow▌"])
    #expect(disabled.rows == ["[Follow]"])
  }

  @Test
  func `a disabled quiet button is as wide as the enabled one and draws no caps`()
    async throws
  {
    let enabled = try await drawnPicture(
      Button("More").buttonStyle(.plain), columns: 20, rows: 1, profile: .dark)
    let disabled = try await drawnPicture(
      Button("More").disabled().buttonStyle(.plain), columns: 20, rows: 1, profile: .dark)

    #expect(enabled.rows == ["More"])
    #expect(disabled.rows == ["More"])
    assertInlineSnapshot(of: disabled.styles, as: .lines) {
      """
      ── chars ──
      More
      ── style ──
      AAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test(arguments: [PictureProfile.dark, .dark16, .light, .noColor])
  func `a disabled button is its enabled width in brackets, with no fill`(
    profile: PictureProfile
  ) async throws {
    func twins(_ button: Button) async throws -> (DrawnPicture, DrawnPicture) {
      (
        try await drawnPicture(button, columns: 40, rows: 1, profile: profile),
        try await drawnPicture(button.disabled(), columns: 40, rows: 1, profile: profile)
      )
    }
    let buttons = [
      Button("Refresh", icon: .repeat).keyboardShortcut("r"),
      Button("Promote", icon: .rocket, role: .primary).keyboardShortcut("p"),
      Button("Delete", role: .destructive),
    ]
    for button in buttons {
      let (enabled, disabled) = try await twins(button)
      let inside = try #require(enabled.rows.first).dropFirst().dropLast()

      #expect(disabled.rows == ["[\(inside)]"])
      let legend = try #require(disabled.styles.split(separator: "── legend ──").last)
      #expect(!legend.contains("bg="))
      #expect(!legend.contains("reverse"))
      let paint = disabled.styles.split(separator: "\n").drop { $0 != "── style ──" }
        .dropFirst().first
      #expect(Set(try #require(paint)).count == 1)
    }
  }

  @Test
  func `a disabled group member and a disabled quiet button keep the dim label`()
    async throws
  {
    let member = try await drawnPicture(
      Buttons {
        Button("Edit").disabled()
        Button("Logs")
      }.buttonsStyle(.joined), columns: 40, rows: 1, profile: .dark)
    let quiet = try await drawnPicture(
      Button("More").disabled().buttonStyle(.plain), columns: 40, rows: 1, profile: .dark)

    assertInlineSnapshot(of: member.styles, as: .lines) {
      """
      ── chars ──
      ▐Edit ┊ Logs▌
      ── style ──
      ABBBBBBBCCCCA
      ── legend ──
      .  default
      A  fg=#2d2d2d
      B  fg=#707070 bg=#2d2d2d
      C  bg=#2d2d2d

      """
    }
    assertInlineSnapshot(of: quiet.styles, as: .lines) {
      """
      ── chars ──
      More
      ── style ──
      AAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `a quiet button draws no caps, in ASCII too, and the rest draw brackets`()
    async throws
  {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Button("More").buttonStyle(.plain)
        Button("Retry", icon: .repeat).keyboardShortcut("cmd", "enter")
        Button("Save").busy()
      }, columns: 40, rows: 1, profile: .ascii)

    #expect(picture.rows == ["More  [Retry  cmd-enter]  [| Save]"])
  }

  @Test
  func `an icon-only button whose icon has no glyph draws its help`() async throws {
    let drawn = try await text(Button(icon: .search).help("Find"))
    let marked = try await drawnPicture(
      Button(icon: .search).help("Find"), columns: 10, rows: 1, profile: .ascii)

    #expect(drawn == "▐Find▌")
    #expect(marked.rows == ["[[/]]"])
  }

  @Test
  func `a button is as wide as its content however narrow the row is`() async throws {
    let drawn = try await text(Button("Publish"), columns: 5)

    #expect(drawn == "▐Publ")
  }
}

/// `Play`, which shows `Pause` on the same cell, and `Pause`, which shows `Play` again.
@MainActor
private final class PlayerApp: @MainActor Application {
  var isPlaying = false
  var log: [String] = []

  var body: some View {
    if isPlaying {
      Button("Pause") {
        self.log.append("pause")
        self.isPlaying = false
      }
    } else {
      Button("Play") {
        self.log.append("play")
        self.isPlaying = true
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button replaced at its cell` {
  @Test
  func `a quick second press reaches the button that replaced the first and it acts`() {
    let app = PlayerApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 1))
    graph.layoutIfNeeded()

    var heard: [Int] = []
    for milliseconds in [0, 300] {
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        Step.run(
          app, graph: graph,
          event: .mouse(
            MouseEvent(kind: kind, position: TerminalPosition(column: 2, row: 0))),
          time: .milliseconds(milliseconds), isolation: MainActor.shared)
        heard.append(app.log.count)
      }
    }

    #expect(app.log == ["play", "pause"])
    // Each release acts, and neither press.
    #expect(heard == [0, 1, 1, 2])
  }
}

// MARK: - The press area

/// Two buttons with a blank row above, between and below them, which count their presses.
private struct SpacedButtons: View {
  final class Counts {
    var upper = 0
    var lower = 0
  }

  let counts: Counts
  var isLowerDisabled = false

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Button("Upper") { [counts] in counts.upper += 1 }
      Button("Lower", role: .destructive) { [counts] in counts.lower += 1 }
        .disabled(isLowerDisabled)
    }
    .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button press area` {
  /// Clicks column 2 of rows 0 to 4 of `root`, `Upper` being on row 1 and `Lower` on row 3,
  /// and answers what each press did.
  private func pressRows<Root: View>(@ViewBuilder _ root: @escaping () -> Root)
    -> [EventDisposition]
  {
    let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: 5))
    graph.layoutIfNeeded()
    return (0..<5).map { row in
      let dispositions = click(column: 2, row: row).map { graph.dispatch($0) }
      return dispositions[0]
    }
  }

  @Test
  func `a button is pressed on its own row alone unless its area says otherwise`() {
    let counts = SpacedButtons.Counts()

    let unset = pressRows { SpacedButtons(counts: counts) }
    let drawn = pressRows { SpacedButtons(counts: counts).buttonPressArea(.drawn) }

    #expect(unset == [.ignored, .handled, .ignored, .handled, .ignored])
    #expect(drawn == unset)
    #expect([counts.upper, counts.lower] == [2, 2])
  }

  @Test
  func
    `with adjacent rows a press beside a button presses it, the lower one between two`()
  {
    let counts = SpacedButtons.Counts()

    let pressed = pressRows {
      SpacedButtons(counts: counts).buttonPressArea(.adjacentRows)
    }

    #expect(pressed == [.handled, .handled, .handled, .handled, .handled])
    #expect([counts.upper, counts.lower] == [2, 3])
  }

  @Test
  func `a disabled button takes no press beside it and leaves none to the one above`() {
    let counts = SpacedButtons.Counts()

    let pressed = pressRows {
      SpacedButtons(counts: counts, isLowerDisabled: true)
        .buttonPressArea(.adjacentRows)
    }

    #expect(pressed == [.handled, .handled, .ignored, .ignored, .ignored])
    #expect([counts.upper, counts.lower] == [2, 0])
  }

  @Test
  func `a button reads the nearest press area above it`() {
    let counts = SpacedButtons.Counts()

    let inner = pressRows {
      SpacedButtons(counts: counts).buttonPressArea(.drawn)
        .buttonPressArea(.adjacentRows)
    }
    let single = pressRows {
      VStack(alignment: .leading, spacing: 1) {
        Button("Upper") {}
        Button("Lower") {}.buttonPressArea(.adjacentRows)
      }
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
      .buttonPressArea(.drawn)
    }

    #expect(inner == [.ignored, .handled, .ignored, .handled, .ignored])
    #expect(single == [.ignored, .handled, .handled, .handled, .handled])
  }
}

// MARK: - Acting on the release

/// `Save` on row 1, with the key `s`, and `Other` on row 3, with a blank row above, between
/// and below them. A click on `Save` logs its title.
@MainActor
private final class HoldApp: @MainActor Application {
  var title = "Save"
  var isDisabled = false
  var isBusy = false
  var isHidden = false
  var isInert = false
  var isShown = true
  var asks = false
  var opensMenu = false
  let area: ButtonPressArea
  var log: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 1) {
        if isShown {
          Button(title) { [self, title] in log.append(title) }
            .keyboardShortcut("s").disabled(isDisabled).busy(isBusy)
            .hidden(isHidden).inert(isInert)
        } else {
          TextRows("gone")
        }
        Button("Other") { self.log.append("Other") }
      }
      .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
      if asks {
        Confirm("Sure?", action: "Go") {}.onCancel { self.log.append("cancel") }
      }
      MenuBar([
        MenuBarMenu("File", id: "file", items: [MenuItem(act: "new", label: "New")])
      ])
      .open(opensMenu ? "file" : nil)
    }
    .buttonPressArea(area)
  }

  init(area: ButtonPressArea) {
    self.area = area
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Button acting on the release` {
  /// What the app logged after `events`, `change` having run after the first of them.
  private func log(
    _ events: [InputEvent], area: ButtonPressArea = .drawn,
    startsBusy: Bool = false, then change: (HoldApp) -> Void = { _ in }
  ) -> [String] {
    let app = HoldApp(area: area)
    app.isBusy = startsBusy
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    for (index, event) in events.enumerated() {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      if index == 0 {
        change(app)
        graph.update()
      }
    }
    return app.log
  }

  private func press(_ row: Int, column: Int = 2) -> InputEvent {
    mouse(.press(.left), column: column, row: row)
  }

  private func drag(_ row: Int, column: Int = 2) -> InputEvent {
    mouse(.drag(.left), column: column, row: row)
  }

  private func release(_ row: Int, column: Int = 2) -> InputEvent {
    mouse(.release(.left), column: column, row: row)
  }

  @Test
  func `a press runs nothing and its release on the button acts once`() {
    #expect(log([press(1)]).isEmpty)
    #expect(log([press(1), release(1)]) == ["Save"])
    #expect(log([press(1), drag(1, column: 4), release(1, column: 4)]) == ["Save"])
    #expect(log([press(1), release(1), release(1)]) == ["Save"])
  }

  @Test
  func `a release with no button named, as older mouse reports send, acts`() {
    #expect(log([press(1), mouse(.release(nil), column: 2, row: 1)]) == ["Save"])
  }

  @Test
  func `dragging off the button and letting go runs nothing`() {
    #expect(log([press(1), drag(1, column: 20), release(1, column: 20)]).isEmpty)
    #expect(log([press(1), drag(3), release(3)]).isEmpty)
    #expect(log([press(1), release(2)]).isEmpty)
  }

  @Test
  func `dragging off the button and back before letting go acts`() {
    #expect(log([press(1), drag(3), drag(1), release(1)]) == ["Save"])
  }

  @Test
  func `a press on another view let go on the button runs nothing`() {
    #expect(log([press(0), release(1)]).isEmpty)
    #expect(log([press(3), release(1)]).isEmpty)
  }

  @Test
  func `a press whose release never comes runs nothing, and the next click acts once`() {
    #expect(log([press(1), press(1), release(1)]) == ["Save"])
  }

  @Test(arguments: [(0, 0), (0, 1), (1, 0)])
  func `with adjacent rows a press and a release each count on the button or beside it`(
    pressed: Int, released: Int
  ) {
    #expect(log([press(pressed), release(released)], area: .adjacentRows) == ["Save"])
  }

  @Test
  func `with adjacent rows a release where a press goes elsewhere runs nothing`() {
    // Row 2 is `Other`'s, the lower of the two; column 20 is past both.
    #expect(log([press(0), release(2)], area: .adjacentRows).isEmpty)
    #expect(log([press(1), release(2)], area: .adjacentRows).isEmpty)
    #expect(log([press(0), release(3)], area: .adjacentRows).isEmpty)
    #expect(log([press(0), release(0, column: 20)], area: .adjacentRows).isEmpty)
    #expect(log([press(4), release(2)], area: .adjacentRows) == ["Other"])
  }

  @Test
  func `without adjacent rows a release beside the button runs nothing`() {
    #expect(log([press(1), release(0)], area: .drawn).isEmpty)
  }

  @Test
  func `a button disabled, busy, hidden, inert or gone by the release runs nothing`() {
    let changes: [(HoldApp) -> Void] = [
      { $0.isDisabled = true }, { $0.isBusy = true }, { $0.isHidden = true },
      { $0.isInert = true }, { $0.isShown = false },
    ]
    for (index, change) in changes.enumerated() {
      for area in [ButtonPressArea.drawn, .adjacentRows] {
        let heard = log([press(1), release(1)], area: area, then: change)
        #expect(heard.isEmpty, "change \(index)")
      }
    }
  }

  @Test
  func `a button busy at the press runs nothing though it is idle by the release`() {
    let heard = log(
      [press(1), release(1)], startsBusy: true
    ) { $0.isBusy = false }

    #expect(heard.isEmpty)
  }

  @Test
  func
    `a button given another action while it is held runs the one it has at the release`()
  {
    let heard = log([press(1), release(1)]) { $0.title = "Saved" }

    #expect(heard == ["Saved"])
  }

  @Test
  func `a confirm that opens while a button is held keeps the release from it`() {
    #expect(log([press(1), release(1)]) { $0.asks = true }.isEmpty)
  }

  @Test(arguments: [0, 1])
  func `a menu that opens while a button is held keeps the release from it`(row: Int) {
    let heard = log(
      [press(1), release(row)], area: .adjacentRows
    ) { $0.opensMenu = true }

    #expect(heard.isEmpty)
  }

  @Test
  func `a button's key acts at once, though a press on it is held`() {
    let key = InputEvent.key(Key(code: .character("s")))

    #expect(log([press(1), key]) == ["Save"])
    #expect(log([press(1), key, release(1, column: 20)]) == ["Save"])
  }

  @Test
  func `the dispatch record says a press took the button and its release clicked it`()
    throws
  {
    let app = HoldApp(area: .drawn)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    let save = try node("Save", in: graph)
    let position = TerminalPosition(column: 2, row: 1)

    let foretold = graph.pressEvent(at: position, to: save)
    _ = graph.dispatch(press(1))
    let pressed = try #require(graph.lastDispatch)
    _ = graph.dispatch(release(1))
    let released = try #require(graph.lastDispatch)

    #expect(pressed.handler == save)
    #expect(pressed.describedEvent == DescribedEvent(name: "press"))
    #expect(released.handler == save)
    #expect(released.stage == .captured)
    #expect(released.describedEvent == DescribedEvent(name: "click"))
    #expect(foretold == released.describedEvent)
  }
}
