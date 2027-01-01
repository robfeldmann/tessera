import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A binding that draws `reactions` as a person can press them and takes no write, telling
/// `heard` of the one a press would have changed.
@MainActor
func refusing(
  _ reactions: [MessageReaction],
  heard: @escaping @MainActor (String, Bool) -> Void = { _, _ in }
) -> Binding<[MessageReaction]> {
  Binding(
    get: { reactions },
    set: { written in
      for (old, new) in zip(reactions, written) where old.isOn != new.isOn {
        heard(new.text, new.isOn)
      }
    })
}

/// What a message told its program.
@MainActor @Observable
private final class Heard {
  var lines: [String] = []
  // swiftlint:disable:next discouraged_optional_collection
  private var written: [MessageReaction]?

  /// A binding that holds `reactions` once a press has written them, and tells of the one
  /// each write changed.
  func keeping(_ reactions: [MessageReaction]) -> Binding<[MessageReaction]> {
    Binding(
      get: { self.written ?? reactions },
      set: { written in
        for (old, new) in zip(self.written ?? reactions, written)
        where old.isOn != new.isOn {
          self.lines.append("\(new.text) \(new.isOn ? "on" : "off")")
        }
        self.written = written
      })
  }
}

/// A row of a program's own, which draws through its `body`.
private struct NamedRow: View {
  let name: String

  var body: some View { Text(name) }
}

@MainActor
private func noor<Content: View>(
  _ time: String, @ViewBuilder content: () -> Content
) -> Message<Content, some View> {
  Message("Noor Lindqvist", time: time, content: content) {
    Avatar("NL").controlSize(.sm)
  }
}

/// The message of the flat thread that says its actions are always in sight.
@MainActor
private func turnThem() -> some View {
  Message("Ida Berg", time: "15:21") {
    Text("Turn them by forty-five degrees and leave out every second one.")
  } avatar: {
    Avatar("IB").controlSize(.sm)
  }
  .actions([IconAct("copy"), IconAct("reply")], reveal: .always)
  .onAction { _ in }
  .status("Edited")
}

@MainActor
private func question(status: String) -> some View {
  Message(side: .trailing) {
    Text("Look at Skerry Point in the file. What is its lamp?")
  }
  .status(status)
}

@MainActor
private func opening() -> Message<some View, some View> {
  noor("15:04") {
    Text("The first four harbours draw. Then it stops, and I can't see why.")
  }
}

@MainActor
private func anatomy() -> some View {
  VStack(spacing: .none) {
    opening()
    question(status: "Read 15:21")
    noor("15:23") { Text("It says null! So there is no colour to ask for.") }
    noor("15:23") { Text("I'll draw a grey dot there instead.") }
      .continued()
      .reactions(refusing([MessageReaction("Good idea", count: 1, isOn: true)]))
  }
}

@MainActor
private func bubbles() -> some View {
  VStack(spacing: .none) {
    opening()
    noor("15:04") { Text("I ran it twice.") }.continued()
    Message(side: .trailing) { Text("Look at Skerry Point in the file.") }
    Message(time: "15:21", side: .trailing) { Text("What is its lamp?") }.continued()
  }
  .messageStyle(.bubble)
}

@MainActor
private func shortBubbles() -> some View {
  VStack(spacing: .none) {
    opening()
    Message(time: "15:21", side: .trailing) { Text("Look at Skerry Point in the file.") }
  }
  .messageStyle(.bubble)
}

@MainActor
private func flatThread() -> some View {
  VStack(spacing: .none) {
    noor("15:04") {
      Text("I added a scale to the plot, but the labels sit on top of each other.")
    }
    .reactions(refusing([MessageReaction("Same here", count: 2)]))
    turnThem()
    Message("Tomas Okoye", time: "15:30") {
      Text("That worked for mine.")
    } avatar: {
      Avatar("TO").controlSize(.sm)
    }
  }
  .messageStyle(.flat)
}

@MainActor
private func attached() -> some View {
  noor("15:40") {
    Text("Here is the new one.")
    Text(" PY    draw.py  1.3 kB")
    Text(" PNG   harbour.png  24 kB")
  }
}

@MainActor
private func sending() -> some View {
  Message(side: .trailing) { Text("Look at Skerry Point.") }
    .pending()
    .status("Sending")
}

@MainActor
private func twoReactions() -> some View {
  opening()
    .reactions(
      refusing([
        MessageReaction("Same here", count: 2),
        MessageReaction("Good question", count: 1, isOn: true),
      ]))
}

@MainActor
private func monochrome() -> some View {
  VStack(spacing: .none) {
    twoReactions()
    question(status: "Read 15:21")
  }
}

@MainActor
private func asciiThread() -> some View {
  VStack(spacing: .none) {
    twoReactions()
    Message(side: .trailing) { Text("Look at Skerry Point in the file.") }
    Message(side: .trailing) { Text("What is its lamp?") }
      .continued()
      .pending()
      .status("Sending")
  }
}

/// `root` with the keys elsewhere, so that its messages are at rest: a view under it has
/// the focus.
@MainActor
private func resting(_ root: @MainActor () -> some View) -> some View {
  VStack(spacing: .none) {
    root()
    Elsewhere().prefersDefaultFocus()
  }
}

/// The difference between what `root` draws and `wireframe`, whose
/// rows start under the blank row the first message brings.
@MainActor
private func difference<Root: View>(
  _ wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let screen = try await listScreen(
    of: { ListViewApp { resting(root) } }, columns: columns, rows: wireframe.rowCount + 2,
    profile: profile)
  guard screen.textRows[0].allSatisfy({ $0 == " " }) else {
    return "the row above the first message is not blank"
  }
  return wireframe.difference(from: screen, column: 0, row: 1, isWholeScreen: false)
    .map { "\($0)" }
}

/// Runs `steps` on a host that draws `root` at `columns` by `rows`.
@MainActor
private func hosting<Root: View>(
  columns: Int = 40, rows: Int = 8, _ root: @escaping @MainActor () -> Root,
  steps: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { ListViewApp { resting(root) } }
  try await registry.withHeadlessHost(
    "view", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: listProbe
  ) { host in
    try await steps(host)
  }
}

private func move(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

/// A message with a reaction and an action the pointer brings, on rows 1 to 4: the
/// reaction on row 3 and `Reply` on row 4.
@MainActor
private func answerable(_ heard: Heard) -> some View {
  noor("15:04") { Text("It stops.") }
    .reactions(heard.keeping([MessageReaction("Good idea", count: 1)]))
    .actions([IconAct("reply", help: "Reply")])
    .onAction { heard.lines.append($0.name) }
}

/// What `copy` on a message holding `content` asks of the clipboard, and what its program
/// hears.
@MainActor
private func copying<Content: View>(
  @ViewBuilder _ content: @escaping @MainActor () -> Content
) throws -> (text: String?, heard: [String]) {
  let heard = Heard()
  let graph = ViewGraph(
    root: {
      noor("15:04", content: content)
        .actions([IconAct("copy")], reveal: .always)
        .onAction { heard.lines.append($0.name) }
    }, size: TerminalSize(columns: 40, rows: 12))
  graph.clipboardLimit = 1_000
  graph.layoutIfNeeded()
  let message = try #require(graph.describedNodes().first)
  let disposition = try graph.deliver(
    DescribedEvent(name: "action", value: .name("copy")), to: message.identity)
  #expect(disposition == .handled)
  return (graph.takeCopyRequest()?.text, heard.lines)
}

/// The message a program's cursor is on.
@Observable
private final class Cursor {
  var message = 0
}

@MainActor
struct MessageTests {
  @Test
  func `the block stays under a list and a meter, and a cell with a fill keeps it`()
    throws
  {
    let graph = ViewGraph(
      root: {
        Message("Ada", time: "14:01", side: .trailing) {
          List { Item("Deploy") }
          Gauge(value: 1)
          Text("own").style(Style(background: .indexed(1)))
        }
      }, size: TerminalSize(columns: 40, rows: 6))
    var buffer = Buffer(size: TerminalSize(columns: 40, rows: 6))
    var cursor: TerminalPosition?
    graph.layoutIfNeeded()
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }

    // The block is three quarters of the message, at its right, and the body stands a
    // column in from each side of it.
    let body = 11..<39
    let surface = EnvironmentValues().styleRoles[.surface].background
    for row in 1...2 {
      #expect(
        body.allSatisfy { buffer[row, $0].style.background == surface }, "row \(row)")
    }
    #expect(buffer[3, 11].style.background == .indexed(1))
    #expect(surface != .default)
  }

  @Test(
    arguments: [
      (Charset.unicode, "▐OM▌✔Omar  14:01"), (.ascii, "[OM][ok] Omar  14:01"),
    ])
  func `a status sign wider than the cell beside the tile stands in the header row`(
    charset: Charset, header: String
  ) {
    let view = Message("Omar", time: "14:01") {
      Text("Done.")
    } avatar: {
      Avatar("Omar").status(.success)
    }
    .environment(\.charset, charset)

    let lines = drawnText(view, columns: 30, rows: 4).split(separator: "\n")
    #expect(lines == [header[...], "     Done."])
  }

  @Test
  func `a message with no header row leaves a wide status sign out`() {
    let view = Message {
      Text("Done.")
    } avatar: {
      Avatar("Omar").status(.success)
    }
    .environment(\.charset, .ascii)

    #expect(drawnText(view, columns: 30, rows: 3).contains("[OM] Done."))
  }

  @Test
  func `actions a press kept go when a press lands elsewhere, on a message in sight too`()
    throws
  {
    let cursor = Cursor()
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack(spacing: .none) {
        ForEach(0..<2, id: \.self) { index in
          noor("15:0\(index)") { Text("It stops.") }
            .actions(
              [IconAct("reply")], reveal: cursor.message == index ? .always : .hover
            )
            .onAction { _ in }
        }
        Elsewhere().prefersDefaultFocus()
      }
    }

    try screen.click("Reply")
    try screen.click("Elsewhere")
    cursor.message = 1

    let rows = screen.text.split(separator: "\n", omittingEmptySubsequences: false)
    let replies = rows.indices.filter { rows[$0].contains("Reply") }
    let second = try #require(rows.firstIndex { $0.contains("15:01") })
    #expect(replies.count == 1)
    #expect(replies.allSatisfy { $0 > second })
  }

  @Test
  func `copy reads an item's label, detail and value without its icon and hints`() throws
  {
    let copied = try copying {
      Item("Lamp").detail("Skerry Point").value("2 s").icon(.check).hint("enter")
    }
    #expect(copied.text == "Lamp Skerry Point 2 s")
    #expect(copied.heard.isEmpty)
  }

  @Test
  func `copy reads a badge's label without its caps`() throws {
    let copied = try copying {
      Text("Harbour Lights is a")
      Badge("Draft")
    }
    #expect(copied.text == "Harbour Lights is a\nDraft")
  }

  @Test
  func `copy reads a section's head and body without its chevron`() throws {
    let copied = try copying {
      Section("Notes") { Text("It stops.") }.collapsible()
    }
    #expect(copied.text == "Notes\nIt stops.")
  }

  @Test
  func `copy reads a card's head and body without its marks`() throws {
    let copied = try copying {
      Card("Harbour Lights", icon: .terminal, meta: "draft 2") { Text("Act one.") }
        .status(.done)
        .collapsible()
    }
    #expect(copied.text == "Harbour Lights\ndraft 2\nDone\nAct one.")
  }

  @Test
  func `copy reads a row that draws through its own body where every row is built`()
    throws
  {
    let copied = try copying {
      List {
        NamedRow(name: "Skerry Point")
        Item("Kettle Row")
      }
    }
    #expect(copied.text == "Skerry Point\nKettle Row")
  }

  @Test
  func `copy reads a capped list's rows before, in and after its view, in order`() throws
  {
    let copied = try copying {
      List(selection: "2") {
        Item("Skerry Point").value("2 s")
        NamedRow(name: "Kettle Row")
        Item("Tern Steps").detail("unlit").id("2")
        Text("Old Pier")
      }
      .max(.lines(2))
    }
    #expect(copied.text == "Skerry Point 2 s\nKettle Row\nTern Steps unlit\nOld Pier")
  }

  @Test
  func `copy reads a tree of JSON as its source, and a text that is not JSON as it is`()
    throws
  {
    let source = "{\"lamp\": \"Skerry Point\",\n \"turns\": [2, 2.50]}"
    let copied = try copying {
      JSON(text: "\u{FEFF}" + source)
      JSON(["turns": [2, 4], "lamp": "Skerry \"Point\"", "spare": []])
      JSON(text: "{\"lamp\":")
    }
    let written = """
      {
        "lamp": "Skerry \\"Point\\"",
        "spare": [],
        "turns": [
          2,
          4
        ]
      }
      """
    #expect(copied.text == source + "\n" + written + "\n" + "{\"lamp\":")
  }

  @Test
  func `copy reads a code block's whole source, folded lines and long ones too`() throws {
    let source = """
      func turn(lamp: Lamp, by degrees: Double, leavingOut every: Int = 2) -> [Lamp] {
        guard every > 0 else {
          return []
        }
        return lamp.turned(by: degrees)
      }
      """
    let copied = try copying {
      Code(source).path("Sources/Harbour/Lamp.swift").folds([CodeFold(2...4)])
        .copyable()
    }
    #expect(copied.text == source)
  }

  @Test
  func `copy of a body with no words leaves the clipboard and tells the program`() throws
  {
    let copied = try copying { Divider() }
    #expect(copied.text == nil)
    #expect(copied.heard == ["copy"])
  }

  @Test
  func `the automatic look draws as the page draws it`() async throws {
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "anatomy"), columns: 80,
        of: anatomy) == nil)
    let narrow = try await difference(
      Wireframe.fence("docs/design/kinds/message.md", "auto-40"), columns: 40
    ) {
      VStack(spacing: .none) {
        opening()
        question(status: "Read 15:21")
      }
    }
    #expect(narrow == nil)
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "body-40"), columns: 40,
        of: attached) == nil)
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "pending-40"), columns: 40,
        of: sending) == nil)
  }

  @Test
  func `the bubble and flat looks draw as the page draws them`() async throws {
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "bubble-80"), columns: 80,
        of: bubbles) == nil)
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "bubble-40"), columns: 40,
        of: shortBubbles) == nil)
    #expect(
      try await difference(
        Wireframe.fence("docs/design/kinds/message.md", "flat-80"), columns: 80,
        of: flatThread) == nil)
    let narrow = try await difference(
      Wireframe.fence("docs/design/kinds/message.md", "flat-40"), columns: 40
    ) {
      turnThem().messageStyle(.flat)
    }
    #expect(narrow == nil)
  }

  @Test
  func `without colour your own words stand between lines, in ASCII too`() async throws {
    let mono = try await difference(
      Wireframe.fence("docs/design/kinds/message.md", "mono-40"), columns: 40,
      profile: listNoColour, of: monochrome)
    #expect(mono == nil)
    let ascii = try await difference(
      Wireframe.fence("docs/design/kinds/message.md", "ascii-40"), columns: 40,
      profile: listAscii, of: asciiThread)
    #expect(ascii == nil)
  }

  @Test
  func `a word with nowhere to break wraps inside its block`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Message(side: .trailing) {
            Text("SkerryPointLighthouseKeeperColourTableIsMissingItsLamp")
          }
        }
      }, columns: 40, rows: 4, profile: listNoColour)

    #expect(
      screen.textRows == [
        "",
        "          │SkerryPointLighthouseKeeperC│",
        "          │olourTableIsMissingItsLamp  │",
        "",
      ])
  }

  @Test(arguments: [true, false])
  func `a click on a view drawn over a message presses nothing under it`(
    isOverlay: Bool
  ) throws {
    let heard = Heard()
    func message() -> some View {
      Message("Noor") { Text("High water.") }
        .actions([IconAct("reply"), IconAct("delete")], reveal: .always)
        .onAction { heard.lines.append($0.name) }
    }
    func jump() -> some View {
      Button("Jump down") { heard.lines.append("jump") }
    }
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        if isOverlay {
          message().overlay(alignment: .bottomLeading) { jump() }
        } else {
          ZStack(alignment: .bottomLeading) {
            message()
            jump()
          }
        }
        Spacer()
      }
    }
    let lines = screen.text.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("Jump down") })
    // The button covers the cells that Reply would be drawn in.
    #expect(!lines[row].contains("Reply"))
    for column in 1..<10 {
      screen.tap(column: column, row: row)
    }
    #expect(heard.lines == Array(repeating: "jump", count: 9))
    // Delete stands clear of the button.
    try screen.click("Delete")
    #expect(heard.lines.last == "delete")
  }

  @Test(arguments: [4, 12])
  func `a message not as tall as it draws takes clicks where its parts are`(
    rows: Int
  ) throws {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: rows) {
      Message("Noor") { Text("High water.") }
        .actions([IconAct("reply")], reveal: .always)
        .reactions(
          refusing([MessageReaction("Good", count: 1)]) { value, _ in
            heard.lines.append(value)
          }
        )
        .onAction { heard.lines.append($0.name) }
    }
    try screen.click("Good")
    if rows > 4 {
      try screen.click("Reply")
    }
    #expect(heard.lines == (rows > 4 ? ["Good", "reply"] : ["Good"]))
  }

  @Test
  func `the first click on an action the pointer brought up uses it`() async throws {
    let heard = Heard()
    try await hosting(
      { answerable(heard) },
      steps: { host in
        try await host.send(move(column: 6, row: 2))
        #expect(host.screen.textRows[4].contains("Reply"))
        try await host.send(listClick(column: 6, row: 4))
        #expect(heard.lines == ["reply"])
      })
  }

  @Test
  func `a press where no pointer brought the actions only shows them`() async throws {
    let heard = Heard()
    try await hosting(
      { resting { answerable(heard) } },
      steps: { host in
        #expect(!host.screen.textRows[4].contains("Reply"))
        try await host.send(listClick(column: 6, row: 4))
        #expect(host.screen.textRows[4].contains("Reply"))
        #expect(heard.lines.isEmpty)
        try await host.send(listClick(column: 6, row: 4))
        #expect(heard.lines == ["reply"])
      })
  }

  @Test
  func `a click on a reaction writes the binding and draws what it then reads`()
    async throws
  {
    let heard = Heard()
    try await hosting(
      { answerable(heard) },
      steps: { host in
        try await host.send(listClick(column: 7, row: 3))
        #expect(host.screen.textRows[3].contains("Good idea 2"))
        try await host.send(listClick(column: 7, row: 3))
        #expect(host.screen.textRows[3].contains("Good idea 1"))
        #expect(heard.lines == ["Good idea on", "Good idea off"])
      })
  }

  @Test
  func `your own time stays at the edge and the actions stand before it`() async throws {
    let heard = Heard()
    try await hosting(
      {
        Message(time: "15:21", side: .trailing) { Text("Which key?") }
          .actions([IconAct("copy"), IconAct("reply")])
          .onAction { heard.lines.append($0.name) }
      },
      steps: { host in
        let resting = host.screen.textRows[2]
        #expect(resting.hasSuffix(" 15:21"))
        try await host.send(move(column: 30, row: 1))
        #expect(host.screen.textRows[2].hasSuffix("Copy  Reply  15:21"))
        #expect(host.screen.textRows[2].count == resting.count)
        try await host.send(listClick(column: 30, row: 2))
        #expect(heard.lines == ["reply"])
      })
  }

  @Test
  func `your own status that fills its row keeps the actions under it`() async throws {
    try await hosting(
      {
        Message(time: "15:21", side: .trailing) { Text("Minus.") }
          .actions([IconAct("copy"), IconAct("reply")], reveal: .always)
          .onAction { _ in }
          .status("answer to the question about the key")
      },
      steps: { host in
        #expect(
          host.screen.textRows[2].hasSuffix("answer to the question about the key"))
        #expect(host.screen.textRows[3].hasSuffix("Copy  Reply"))
      })
  }

  @Test
  func `only the action under the pointer is underlined`() async throws {
    try await hosting(
      {
        noor("15:04") { Text("It stops.") }
          .actions([IconAct("copy"), IconAct("reply")])
          .onAction { _ in }
      },
      steps: { host in
        try await host.send(move(column: 12, row: 3))
        let row = host.screen.rows[3]
        let underlined = row.filter { $0.cell.underlineStyle != .none }
        #expect(String(underlined.map(\.cell.character)) == "Reply")
      })
  }

  @Test
  func `a disabled message takes no press and brings no actions`() async throws {
    let heard = Heard()
    try await hosting(
      { answerable(heard).disabledAround() },
      steps: { host in
        try await host.send(move(column: 7, row: 3))
        try await host.send(listClick(column: 7, row: 3))
        #expect(host.screen.textRows[3].contains("Good idea 1"))
        #expect(!host.screen.textRows[4].contains("Reply"))
        #expect(heard.lines.isEmpty)
      })
  }

  @Test
  func `copy takes the words of the body, one text to a line, and nothing around them`() {
    let size = TerminalSize(columns: 40, rows: 6)
    let graph = ViewGraph(
      root: {
        noor("15:04") {
          Text("Look at Skerry Point.")
          Text("What is its lamp?")
        }
        .reactions(refusing([MessageReaction("Good idea", count: 1)]))
        .actions([IconAct("copy")], reveal: .always)
        .onAction { _ in }
        .status("Read 15:21")
      }, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()

    _ = graph.dispatch(listClick(column: 18, row: 5))
    #expect(
      graph.takeCopyRequest()?.text == "Look at Skerry Point.\nWhat is its lamp?")
  }
}

@MainActor
@Test
func `a line separator in a reaction's words keeps them apart`() {
  let drawn = drawnText(
    Message("Noor", time: "15:04") {
      Text("Hello")
    } avatar: {
      Avatar("NL").controlSize(.sm)
    }
    .reactions(refusing([MessageReaction("Good\u{2028}idea", count: 1)])),
    columns: 40, rows: 4)

  #expect(drawn.contains("Good idea 1"))
}

extension StyledScreen {
  /// Clicks the cell at `column` and `row`.
  func tap(column: Int, row: Int) {
    let position = TerminalPosition(column: column, row: row)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
    }
    graph.update()
  }
}
