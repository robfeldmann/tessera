import CustomDump
import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A code over a button on `q`, with a field to move focus to.
@MainActor
private final class CodeApp: @MainActor Application {
  var text: String
  /// Every text the code asked the program for.
  var changes: [String] = []
  /// Every act a press sent, with its cell.
  var acts: [String] = []
  var presses = 0
  var verdict: OtpState?
  var cursor: Int?
  var looks = KindLooks()
  /// What the program makes of an edited text; `nil` refuses the edit.
  var answer: (String) -> String? = \.self
  /// The code with the props a test gives it.
  var configured: (Otp) -> Otp = \.self
  private(set) var applied: [InputEvent] = []

  var code: Otp {
    let binding = Binding(
      get: { self.text },
      set: { text in
        self.changes.append(text)
        if let answer = self.answer(text) {
          self.text = answer
        }
      })
    var code = Otp(binding).state(verdict).onAction {
      self.acts.append("\($0.name) \($1)")
    }
    if let cursor {
      code = code.cursor(cursor)
    }
    return configured(code)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      code.environment(\.kindLooks, looks)
      Button("Quit") { self.presses += 1 }.keyboardShortcut("q")
      Input("other")
    }
  }

  init(_ text: String = "", _ configured: @escaping (Otp) -> Otp = \.self) {
    self.text = text
    self.configured = configured
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// A `CodeApp` in a graph, driven event by event.
@MainActor
private struct Session {
  let app: CodeApp
  let graph: ViewGraph

  var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "otp" }
  }

  /// The active cell, counted from zero.
  var cursor: DescriptionValue? { node?.viewState["cursor"] }

  var isFocused: Bool { graph.focusedIdentity == node?.identity }

  init(_ app: CodeApp, columns: Int = 40) {
    self.app = app
    graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: columns, rows: 8))
    graph.layoutIfNeeded()
  }

  /// Draws the program again, as it is after a change of its own.
  func update() {
    graph.update()
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> [EventDisposition] {
    send(events)
  }

  @discardableResult
  func send(_ events: [InputEvent]) -> [EventDisposition] {
    events.map { event in
      let disposition = Step.run(
        app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }
  }

  @discardableResult
  func click(column: Int, row: Int = 1) -> [EventDisposition] {
    send(
      mouse(.press(.left), column: column, row: row),
      mouse(.release(.left), column: column, row: row))
  }

  @discardableResult
  func deliver(_ name: String, _ value: DescriptionValue? = nil) throws
    -> EventDisposition
  {
    let disposition = try Step.deliver(
      DescribedEvent(name: name, value: value), to: #require(node).identity, graph: graph,
      isolation: MainActor.shared)
    graph.layoutIfNeeded()
    return disposition
  }

  func parts() throws -> [DescribedPart] {
    try graph.describedParts()[#require(node).identity] ?? []
  }
}

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func control(_ letter: Character) -> InputEvent {
  key(.character(letter), .control)
}

private func typed(_ text: String) -> [InputEvent] {
  text.map { key(.character($0)) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Otp editing` {
  @Test
  func `typing writes the active cell and moves on, and the last cell stays active`() {
    let session = Session(CodeApp())

    session.send(typed("48192"))
    #expect(session.cursor == .integer(5))
    session.send(typed("75"))
    #expect(session.app.text == "481925")
    #expect(session.cursor == .integer(5))

    session.send([key(.home)] + typed("9"))
    #expect(session.app.text == "981925")
    #expect(session.cursor == .integer(1))
  }

  @Test
  func `the program sees one change for each key that edits and for each paste`() {
    let session = Session(CodeApp("48192"))

    session.send(typed("7"))
    // The character already there, typed or pasted again, is no edit.
    session.send(typed("7") + [.paste("481-927")])
    #expect(session.app.changes == ["481927"])

    session.send(.paste("555 555\r\n"))
    #expect(session.app.changes == ["481927", "555555"])
  }

  @Test
  func `a paste replaces the whole code, without what is no letter or digit`() {
    let session = Session(CodeApp("999"))

    session.send(key(.home), .paste(" 481-927\n"))
    #expect(session.app.text == "481927")
    #expect(session.cursor == .integer(5))

    session.send(.paste("12 34 56 789"))
    #expect(session.app.text == "123456")

    session.send(.paste("ab"))
    #expect(session.app.text == "ab")
    #expect(session.cursor == .integer(2))

    #expect(session.send(.paste("- \n")) == [.handled])
    #expect(session.app.text == "ab")
  }

  @Test
  func `a key that is no letter or digit writes nothing and reaches no one`() {
    let session = Session(CodeApp("48"))

    let dispositions = session.send(typed("- .#"))

    #expect(dispositions == [.handled, .handled, .handled, .handled])
    #expect(session.app.changes.isEmpty)
    #expect(session.app.applied.isEmpty)
    session.send(typed("q"))
    #expect(session.app.text == "48q")
    #expect(session.app.presses == 0)
  }

  @Test
  func `Backspace takes the character it stands on, or the one before an empty cell`() {
    let session = Session(CodeApp("481"))

    session.send(key(.backspace))
    #expect(session.app.text == "48")
    #expect(session.cursor == .integer(2))

    session.send(key(.home), key(.backspace))
    #expect(session.app.text == "8")
    #expect(session.cursor == .integer(0))

    session.send([.paste("481927"), key(.left), key(.left), key(.backspace)])
    #expect(session.app.text == "48127")
    #expect(session.cursor == .integer(3))

    session.send(key(.delete))
    #expect(session.app.text == "4817")
    #expect(session.cursor == .integer(3))
  }

  @Test
  func `the line deletions take what is before the active cell or from it on`() {
    for delete in [control("u"), control("w"), key(.backspace, .alt)] {
      let session = Session(CodeApp("481927"))
      session.send(key(.left), key(.left), delete)
      #expect(session.app.text == "927")
      #expect(session.cursor == .integer(0))
    }
    let session = Session(CodeApp("481927"))

    session.send(key(.left), key(.left), control("k"))

    #expect(session.app.text == "481")
    #expect(session.cursor == .integer(3))
  }

  @Test
  func `arrows, Home and End move between the cells and stop at both ends`() {
    let session = Session(CodeApp("48"))

    #expect(session.cursor == .integer(2))
    session.send(key(.right))
    #expect(session.cursor == .integer(2))
    session.send(key(.left), key(.left), key(.left))
    #expect(session.cursor == .integer(0))
    session.send(key(.end))
    #expect(session.cursor == .integer(2))
    session.send(control("a"))
    #expect(session.cursor == .integer(0))
    session.send(control("e"))
    #expect(session.cursor == .integer(2))

    session.send(.paste("481927"), key(.home), key(.end), key(.right))
    #expect(session.cursor == .integer(5))
  }

  @Test
  func `Enter, Escape, Tab and the keys of selection and words are not the code's`() {
    let session = Session(CodeApp("48"))
    let others = [
      key(.enter), key(.escape), control("r"), key(.left, .shift), key(.left, .alt),
      key(.up),
    ]

    session.send(others)

    #expect(session.app.applied == others)
    #expect(session.cursor == .integer(2))
    session.send(key(.tab))
    #expect(!session.isFocused)
    #expect(session.cursor == .integer(2))
  }

  @Test
  func `a masked code declares no key that shows its characters`() throws {
    let session = Session(CodeApp("48") { $0.mask(.dot) })

    let names = session.graph.keyDeclarations()
      .filter { $0.node == session.node?.identity }
      .map(\.declaration.event.name)

    #expect(names.contains("delete"))
    #expect(!names.contains("reveal"))
    #expect(try session.deliver("reveal") == .ignored)
  }

  @Test
  func `described events edit as the keys do`() throws {
    let session = Session(CodeApp())

    try session.deliver("insert", .string("4"))
    #expect(session.app.text == "4")
    try session.deliver("paste", .string("481-927"))
    #expect(session.app.text == "481927")
    try session.deliver("move", .name("textStart"))
    try session.deliver("delete", .name("characterForward"))
    #expect(session.app.text == "81927")
    try session.deliver("change", .string("12-34 5678 90"))
    #expect(session.app.text == "123456")
    #expect(try session.deliver("submit") == .ignored)
    #expect(try session.deliver("reveal") == .ignored)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Otp and its program` {
  @Test
  func `a program that clears a code it was given finds the first cell active`() {
    let app = CodeApp()
    app.answer = { $0.count == 6 ? "" : $0 }
    let session = Session(app)

    session.send(typed("481927"))
    #expect(app.text.isEmpty)
    #expect(session.cursor == .integer(0))

    session.send(typed("7"))
    #expect(app.text == "7")
  }

  @Test
  func `a character the program refuses leaves the code and the active cell`() {
    let app = CodeApp("481")
    app.answer = { $0.contains("9") ? nil : $0 }
    let session = Session(app)

    session.send(typed("9"))
    #expect(app.text == "481")
    #expect(session.cursor == .integer(3))

    session.send(typed("2"))
    #expect(app.text == "4812")
  }

  @Test(arguments: [OtpMask.none, .dot])
  func `a digit the program puts back keeps the cell Backspace left, or ends Delete`(
    mask: OtpMask
  ) {
    /// The active cell after `keys` on `text`, which the program puts back as it was.
    func cell(after keys: [InputEvent], on text: String) -> DescriptionValue? {
      let app = CodeApp(text) { $0.mask(mask) }
      app.answer = { _ in nil }
      let session = Session(app)
      session.send(keys)
      #expect(app.text == text)
      return session.cursor
    }
    let third = [key(.home), key(.right), key(.right)]

    // A full code: its last cell, then one in the middle.
    #expect(cell(after: [key(.backspace)], on: "481927") == .integer(5))
    #expect(cell(after: [key(.delete)], on: "481927") == .integer(5))
    #expect(cell(after: third + [key(.backspace)], on: "481927") == .integer(2))
    #expect(cell(after: third + [key(.delete)], on: "481927") == .integer(3))
    // A half-filled one: from the empty cell, and from one with a digit.
    #expect(cell(after: [key(.backspace)], on: "481") == .integer(2))
    #expect(cell(after: [key(.home), key(.delete)], on: "481") == .integer(1))
  }

  @Test
  func `a letter the program turns into the one already there moves the active cell on`()
  {
    let app = CodeApp("ABCDEF")
    app.answer = { $0.uppercased() }
    let session = Session(app)

    session.send([key(.home)] + typed("abx"))

    #expect(app.text == "ABXDEF")
    #expect(session.cursor == .integer(3))
    session.send(.paste("abxdef"))
    #expect(session.cursor == .integer(5))
  }

  @Test
  func `the same character typed over itself moves on without a change`() {
    let session = Session(CodeApp("ABC"))

    session.send([key(.home)] + typed("AB"))

    #expect(session.app.changes.isEmpty)
    #expect(session.cursor == .integer(2))
  }

  @Test
  func `a program that turns letters into capitals still refuses another letter`() {
    let app = CodeApp("ABC")
    app.answer = { $0.contains("x") ? nil : $0.uppercased() }
    let session = Session(app)

    session.send([key(.home)] + typed("x"))

    #expect(app.text == "ABC")
    #expect(session.cursor == .integer(0))
  }

  @Test
  func `a fullwidth letter or digit is written in its plain form`() throws {
    let session = Session(CodeApp())

    session.send(typed("４Ａ"))
    #expect(session.app.text == "4A")
    session.send(.paste("４８１－９２７"))
    #expect(session.app.text == "481927")
    try session.deliver("change", .string("ａｂ１"))
    #expect(session.app.text == "ab1")
    try session.deliver("insert", .string("９"))
    #expect(session.app.text == "ab19")
  }

  @Test
  func `a character wider than a cell is not written`() throws {
    let session = Session(CodeApp("48"))

    #expect(session.send(typed("好")) == [.handled])
    #expect(session.app.changes.isEmpty)
    session.send(.paste("好1ア2"))
    #expect(session.app.text == "12")
    try session.deliver("change", .string("3好4"))
    #expect(session.app.text == "34")
  }

  @Test
  func `an edit keeps the change handler and writes the binding`() {
    var seen: [String] = []
    let session = Session(CodeApp("4") { $0.onChange { seen.append($0) } })

    session.send(typed("8"))

    #expect(session.app.text == "48")
    #expect(seen == ["48"])
  }

  @Test
  func `an answer that arrives before the next key moves the active cell on`() {
    let app = CodeApp()
    app.answer = { _ in nil }
    let session = Session(app)

    for character in "48" {
      session.send(typed(String(character)))
      app.text = app.changes.last ?? ""
      session.update()
    }

    #expect(app.text == "48")
    #expect(session.cursor == .integer(2))

    // A cell before the end, written over.
    session.send(key(.left), key(.left))
    session.send(typed("0"))
    app.text = app.changes.last ?? ""
    session.update()

    #expect(app.text == "08")
    #expect(session.cursor == .integer(1))
  }

  @Test
  func `an answer that comes late leaves the cell pressed since`() {
    let app = CodeApp("48")
    app.answer = { _ in nil }
    let session = Session(app)

    session.send(typed("1"))
    session.click(column: 1)
    app.text = "481"
    session.update()

    #expect(session.cursor == .integer(0))
  }

  @Test
  func `an answer that comes late leaves the cell the program gave since`() {
    let app = CodeApp("48")
    app.answer = { _ in nil }
    let session = Session(app)

    session.send(typed("1"))
    app.cursor = 0
    session.update()
    app.text = "481"
    session.update()

    #expect(session.cursor == .integer(0))
  }

  @Test
  func `a verdict that comes late leaves the active cell where the person put it`() {
    let session = Session(CodeApp())
    session.send(.paste("481927"), key(.left), key(.left))

    session.app.verdict = .error
    session.update()
    #expect(session.cursor == .integer(3))

    session.send(typed("0"))
    #expect(session.app.text == "481027")
  }

  @Test
  func `a code the program clears late starts again at its first cell`() {
    let session = Session(CodeApp())
    session.send(.paste("481927"), key(.left))

    session.app.text = ""
    session.update()
    session.send(typed("7"))

    #expect(session.app.text == "7")
    #expect(session.cursor == .integer(1))
  }

  @Test
  func `a cursor the program gives moves the active cell once, when it changes`() {
    let app = CodeApp("481927")
    app.cursor = 1
    let session = Session(app)
    #expect(session.cursor == .integer(1))

    session.send(key(.right))
    session.update()
    #expect(session.cursor == .integer(2))

    app.cursor = 4
    session.update()
    #expect(session.cursor == .integer(4))
  }

  @Test
  func `a program that changes the code and the cell at once gets that cell`() {
    let app = CodeApp("481927")
    app.cursor = 5
    let session = Session(app)

    app.text = "27"
    app.cursor = 1
    session.update()
    session.send(typed("0"))

    #expect(app.text == "20")
  }

  @Test
  func `a cursor past the text stands on the first empty cell`() {
    let app = CodeApp("48")
    app.cursor = 5

    #expect(Session(app).cursor == .integer(2))
  }

  @Test
  func `a press takes its cell, or the first empty one, and says which`() {
    let session = Session(CodeApp("48"))
    session.send(key(.tab))
    #expect(!session.isFocused)

    // The second cell, the fifth, the dash, and the program's action for each.
    session.click(column: 4)
    #expect(session.isFocused)
    #expect(session.cursor == .integer(1))
    session.click(column: 16)
    #expect(session.cursor == .integer(2))
    session.click(column: 1, row: 0)
    #expect(session.cursor == .integer(0))
    session.click(column: 10)
    #expect(session.cursor == .integer(2))
    #expect(
      session.app.acts == ["focus 1", "focus 2", "focus 0", "focus 2"])
  }

  @Test
  func `a press past the text describes the first empty cell`() {
    let session = Session(CodeApp("48"))

    session.send(mouse(.press(.left), column: 16, row: 1))

    expectNoDifference(
      session.graph.lastDispatch?.describedEvent,
      DescribedEvent(
        name: "action", value: .record(["act": .name("focus"), "value": .integer(2)])))
  }

  @Test
  func `a press on the dash or the hint of a full code takes the last cell`() throws {
    let session = Session(CodeApp("481927") { $0.hint("Resend in 0:24") })

    session.send(key(.home))
    session.click(column: 10)
    #expect(session.cursor == .integer(5))

    session.send(key(.home))
    session.click(column: 2, row: 3)
    #expect(session.cursor == .integer(5))
    #expect(
      try session.deliver(
        "action", .record(["act": .name("focus"), "value": .integer(1)]))
        == .handled)
    #expect(session.cursor == .integer(1))
  }

  @Test
  func `only a press of the left button acts`() {
    let session = Session(CodeApp("481927"))

    session.send(mouse(.press(.right), column: 1, row: 1))
    session.send(mouse(.press(.middle), column: 1, row: 1))

    #expect(session.app.acts.isEmpty)
    #expect(session.cursor == .integer(5))
  }

  @Test
  func `a press on the hairline two joined cells share takes the later one`() {
    let session = Session(CodeApp("481927") { $0.variant(.joined) })

    session.click(column: 2)

    #expect(session.cursor == .integer(1))
  }

  @Test
  func `a press on the blank between two underlined cells takes the first empty one`() {
    let session = Session(CodeApp("48") { $0.variant(.underline) })

    session.click(column: 3, row: 0)

    #expect(session.app.acts == ["focus 2"])
  }

  @Test
  func `a press on a blank of a code on one row takes the first empty cell`() {
    let session = Session(CodeApp("48"), columns: 13)

    session.click(column: 1, row: 0)

    #expect(session.app.acts == ["focus 2"])
  }

  @Test
  func `the parts of a code in wells are one row high and a press on one takes its cell`()
    throws
  {
    let app = CodeApp("481927") { $0.hint("Resend in 0:24") }
    app.looks.otpCell = .wells
    let session = Session(app)

    let parts = try session.parts()
    #expect(parts.map(\.rect.size.rows) == Array(repeating: 1, count: 6))
    let third = try #require(parts.first { $0.label == "cell 3" }).rect
    session.click(
      column: third.origin.column + third.size.columns / 2,
      row: third.origin.row + third.size.rows / 2)

    #expect(session.cursor == .integer(2))
  }

  @Test
  func `the parts of a code are its cells`() throws {
    let session = Session(CodeApp())

    expectNoDifference(
      try session.parts(),
      [0, 3, 6, 12, 15, 18].enumerated().map { cell, column in
        DescribedPart(
          role: "control", label: "cell \(cell + 1)",
          rect: Rect(column: column, row: 0, columns: 3, rows: 3))
      })
  }

  @Test
  func `a disabled code takes no focus, no key and no press`() throws {
    let session = Session(CodeApp("48") { $0.disabled() })

    #expect(!session.isFocused)
    let elsewhere = session.graph.focusedIdentity
    session.send(mouse(.press(.left), column: 1, row: 1))
    #expect(session.graph.lastDispatch?.describedEvent == nil)
    session.send(mouse(.release(.left), column: 1, row: 1))
    #expect(session.graph.focusedIdentity == elsewhere)
    session.send(typed("7"))
    #expect(session.app.changes.isEmpty)
    #expect(session.app.text == "48")
    #expect(try session.deliver("insert", .string("7")) == .ignored)
    #expect(
      try session.deliver(
        "action", .record(["act": .name("focus"), "value": .integer(0)]))
        == .ignored)
    #expect(session.app.changes.isEmpty)
    #expect(session.app.acts.isEmpty)
    #expect(try session.parts().isEmpty)
    #expect(
      session.graph.keyDeclarations().allSatisfy { $0.node != session.node?.identity })
  }
}

@MainActor
@Suite
struct `Otp drawing` {
  /// The rows of `code` alone in `columns` columns.
  private func rows(
    _ code: Otp, columns: Int = 40, _ change: (CodeApp) -> Void = { _ in }
  ) async throws -> [String] {
    var registry = ApplicationRegistry()
    registry.register("code", viewports: [.desktop]) { LoneApp(code) }
    var rows: [String] = []
    try await registry.withHeadlessHost(
      "code", at: .custom(TerminalSize(columns: columns, rows: 3))
    ) { host in
      rows = host.screen.textRows
    }
    return rows
  }

  @Test
  func `a disabled code draws its characters and hint in the disabled color`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("disabled", viewports: [.desktop]) {
      LoneApp(Otp("48", length: 2).hint("Closed").disabled())
    }
    var grid = ""
    try await registry.withHeadlessHost(
      "disabled", at: .custom(TerminalSize(columns: 6, rows: 4)),
      terminal: TerminalProfile(colors: .truecolor, theme: .probe)
    ) { host in
      grid = try host.screen.styledGridText()
    }
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╭─╮╭─╮
      │4││8│
      ╰─╯╰─╯
      Closed
      ── style ──
      AAAAAA
      AAAAAA
      AAAAAA
      AAAAAA
      ── legend ──
      .  default
      A  fg=disabled

      """
    }
  }

  @Test
  func `an empty hint adds no row`() {
    let session = Session(CodeApp("48") { $0.hint("") })

    #expect(session.node?.frame.size.rows == 3)
  }

  @Test
  func `the groups split the length, and none or the whole length draws one`()
    async throws
  {
    let five = try await rows(Otp("", length: 5).group(2).withoutCursor())
    #expect(five[0] == "╭─╮╭─╮   ╭─╮╭─╮   ╭─╮")
    #expect(five[1] == "│ ││ │ – │ ││ │ – │ │")
    for group in [-2, 0, 3] {
      let one = try await rows(Otp(length: 3).group(group).withoutCursor())
      #expect(one[0] == "╭─╮╭─╮╭─╮")
    }
  }

  @Test
  func `a code has from one to twelve cells`() async throws {
    let none = try await rows(Otp(length: 0).withoutCursor())
    #expect(none[0] == "╭─╮")
    let many = try await rows(Otp(length: 40).group(0).withoutCursor())
    #expect(many[0] == String(repeating: "╭─╮", count: 12))
  }

  @Test
  func `a width too narrow drops the rings, and then the dash`() async throws {
    let dashed = try await rows(Otp("481"), columns: 13)
    #expect(dashed[0] == "4 8 1 – _ _ _")
    let bare = try await rows(Otp("481"), columns: 12)
    #expect(bare[0] == "4 8 1 _ _ _")
    #expect(bare[1].isEmpty)
  }

  @Test
  func `characters past the length are not drawn, and a wide one is a question mark`()
    async throws
  {
    let long = try await rows(Otp("4819", length: 2).withoutCursor())
    #expect(long[1] == "│4││8│")
    let wide = try await rows(Otp("好8", length: 2).withoutCursor())
    #expect(wide[1] == "│?││8│")
  }

  @Test
  func `the active cell of a joined group keeps both of its sides`() async throws {
    let joined = try await rows(Otp("481").variant(.joined).cursor(1))

    assertInlineSnapshot(of: joined.joined(separator: "\n"), as: .lines) {
      """
      ╭─┳━┳─╮   ╭─┬─┬─╮
      │4┃8┃1│ – │ │ │ │
      ╰─┻━┻─╯   ╰─┴─┴─╯
      """
    }
  }

  @Test
  func `ASCII masks with a star, whatever mark the program picked`() async throws {
    for mask in [OtpMask.dot, .character("●")] {
      var registry = ApplicationRegistry()
      registry.register("ascii", viewports: [.desktop]) {
        LoneApp(Otp("4", length: 1).mask(mask).withoutCursor())
      }
      var drawn: [String] = []
      try await registry.withHeadlessHost(
        "ascii", at: .custom(TerminalSize(columns: 3, rows: 3)),
        terminal: TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
      ) { host in
        drawn = host.screen.textRows
      }
      #expect(drawn[1] == "|*|")
    }
  }

  @Test
  func `a field with an error rings its code as a wrong one`() async throws {
    var registry = ApplicationRegistry()
    registry.register("invalid", viewports: [.desktop]) {
      LoneApp(Otp("48").hint("Try again"), isInvalid: true)
    }
    registry.register("wrong", viewports: [.desktop]) {
      LoneApp(Otp("48").hint("Try again").state(.error))
    }
    var grids: [String] = []
    for name in ["invalid", "wrong"] {
      try await registry.withHeadlessHost(
        name, at: .custom(TerminalSize(columns: 40, rows: 4)),
        terminal: TerminalProfile(colors: .truecolor, theme: .probe)
      ) { host in
        grids.append(try host.screen.styledGridText())
      }
    }

    #expect(grids[0] == grids[1])
    #expect(grids[0].contains("✘ Try again"))
  }

  @Test
  func `the wells look draws each cell as a well of one row`() async throws {
    var registry = ApplicationRegistry()
    registry.register("wells", viewports: [.desktop]) {
      LoneApp(Otp("481"), wells: true)
    }
    var grid = ""
    try await registry.withHeadlessHost(
      "wells", at: .custom(TerminalSize(columns: 21, rows: 1)),
      terminal: TerminalProfile(colors: .truecolor, theme: .probe)
    ) { host in
      grid = try host.screen.styledGridText()
    }

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
       4  8  1  – ┃ ┃
      ── style ──
      ABAABAABA.C.DADAAAAAA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface bold
      C  fg=secondary
      D  fg=focus bg=surface bold

      """
    }
  }
}

/// A code alone.
@MainActor
private final class LoneApp: @MainActor Application {
  private let code: Otp
  private let isInvalid: Bool
  private let looks: KindLooks

  var body: some View {
    code.environment(\.isFieldInvalid, isInvalid).environment(\.kindLooks, looks)
  }

  init(_ code: Otp, isInvalid: Bool = false, wells: Bool = false) {
    self.code = code
    self.isInvalid = isInvalid
    var looks = KindLooks()
    looks.otpCell = wells ? .wells : .rings
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}
}
