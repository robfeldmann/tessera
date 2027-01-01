import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// An input or an editor with buttons of the program's own.
@MainActor
private final class DraftApp: @MainActor Application {
  var text = "hi"
  var log: [String] = []
  /// The view a test shows, over the app's text.
  var content: (DraftApp, Binding<String>) -> AnyView
  private(set) var applied: [InputEvent] = []

  var body: some View {
    content(self, Binding(get: { self.text }, set: { self.text = $0 }))
  }

  init(_ content: @escaping (DraftApp, Binding<String>) -> AnyView) {
    self.content = content
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private struct Session {
  let app: DraftApp
  let graph: ViewGraph
  let size: TerminalSize

  /// The rows drawn, without the empty ones at the end.
  var rows: String {
    var lines = drawnText(of: graph, columns: size.columns, rows: size.rows)
      .split(separator: "\n", omittingEmptySubsequences: false)
    while lines.last?.isEmpty == true {
      lines.removeLast()
    }
    return lines.joined(separator: "\n")
  }

  init(
    columns: Int = 40, rows: Int = 10,
    _ content: @escaping (DraftApp, Binding<String>) -> some View
  ) {
    let app = DraftApp { AnyView(content($0, $1)) }
    self.app = app
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: { app.body }, size: size)
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> [EventDisposition] {
    events.map { event in
      let disposition = Step.run(
        app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }
  }

  /// Clicks the first cell that `text` is drawn in.
  func click(_ text: String) throws {
    let lines = rows.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains(text) })
    let start = try #require(lines[row].firstRange(of: text)).lowerBound
    let position = TerminalPosition(
      column: lines[row].distance(from: lines[row].startIndex, to: start), row: row)
    send(
      .mouse(MouseEvent(kind: .press(.left), position: position)),
      .mouse(MouseEvent(kind: .release(.left), position: position)))
  }
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Buttons of the program on a field` {
  @Test
  func `a press runs the button's own action`() throws {
    let editor = Session { app, text in
      Editor(text: text).buttons {
        Button("Send", role: .primary) { app.log.append("send") }
        Button("Clear") { app.log.append("clear") }
      }
    }
    try editor.click("Clear")
    try editor.click("Send")
    #expect(editor.app.log == ["clear", "send"])

    let input = Session { app, text in
      Input(text: text).buttons { Button("Go") { app.log.append("go") } }
    }
    try input.click("Go")
    #expect(input.app.log == ["go"])
  }

  @Test
  func `if and ForEach add and leave out buttons`() throws {
    var isSending = false
    let session = Session { app, text in
      Editor(text: text).buttons {
        if isSending {
          Button("Stop") { app.log.append("stop") }
        } else {
          Button("Send") { app.log.append("send") }
        }
        ForEach(["Fast", "Slow"], id: \.self) { name in
          Button(name) { app.log.append(name) }
        }
      }
    }
    try session.click("Send")
    try session.click("Slow")
    isSending = true
    session.send(key(.end))
    #expect(!session.rows.contains("Send"))
    try session.click("Stop")
    try session.click("Fast")
    #expect(session.app.log == ["send", "Slow", "stop", "Fast"])
  }

  @Test
  func `the key of a button presses it before the field reads the key`() {
    let session = Session { app, text in
      Input(text: text).onSubmit { app.log.append("submit") }.buttons {
        Button("Go") { app.log.append("go") }.keyboardShortcut("enter")
      }
    }
    session.send(key(.enter))
    #expect(session.app.log == ["go"])
    #expect(session.app.text == "hi")
  }

  @Test
  func `the key of a disabled button is the program's, and a busy one keeps it`() {
    let disabled = Session { app, text in
      Editor(text: text).buttons {
        Button("Send") { app.log.append("send") }.keyboardShortcut("ctrl", "s").disabled()
      }
    }
    disabled.send(key(.character("s"), .control))
    #expect(disabled.app.log.isEmpty)
    #expect(disabled.app.applied == [key(.character("s"), .control)])

    let busy = Session { app, text in
      Editor(text: text).buttons {
        Button("Send") { app.log.append("send") }.keyboardShortcut("ctrl", "s").busy()
      }
    }
    busy.send(key(.character("s"), .control))
    #expect(busy.app.log.isEmpty)
    #expect(busy.app.applied.isEmpty)
  }

  @Test
  func `a key that types a character stays the text's and is not shown`() {
    let session = Session { app, text in
      Input(text: text).buttons {
        Button("Send") { app.log.append("send") }.keyboardShortcut("z")
      }
    }
    #expect(!session.rows.contains("z"))
    session.send(key(.end), key(.character("z")))
    #expect(session.app.log.isEmpty)
    #expect(session.app.text == "hiz")
  }

  @Test(arguments: [["tab"], ["shift", "tab"]])
  func `a button on Tab shows no key and the legend lists none`(keys: [String]) {
    for isEditor in [false, true] {
      let session = Session(columns: 60) { app, text in
        let fill = Button("Fill") { app.log.append("fill") }.keyboardShortcut(keys)
        return VStack(alignment: .leading, spacing: 0) {
          if isEditor {
            Editor(text: text).buttons { fill }
          } else {
            Input(text: text).buttons { fill }.readOnly()
          }
          KeyLegend()
        }
      }
      #expect(session.rows.contains("▐Fill▌"))
      #expect(!session.rows.contains("fill"))
      #expect(!session.rows.contains("⇥"))
      session.send(key(.tab, keys.count > 1 ? .shift : []))
      #expect(session.app.log.isEmpty)
    }
  }

  @Test
  func `the description of a field gives a button only the key it shows`() throws {
    var text = "hi"
    let input = Input(text: Binding(get: { text }, set: { text = $0 })).buttons {
      Button("Letter").keyboardShortcut("z")
      Button("Fill").keyboardShortcut("tab")
      Button("Send").keyboardShortcut("ctrl", "s")
      Button("Stop").keyboardShortcut("ctrl", "s")
    }
    guard case .list(let buttons)? = input.viewDescription.props["buttons"] else {
      Issue.record("no buttons: \(input.viewDescription)")
      return
    }
    let keys = buttons.map { button -> DescriptionValue? in
      guard case .record(let fields) = button else {
        return nil
      }
      return fields["keys"]
    }
    #expect(keys == [nil, nil, ["ctrl", "s"].descriptionValue, nil])
  }

  @Test
  func `a disabled field disables its buttons`() throws {
    let session = Session { app, text in
      Editor(text: text).buttons { Button("Send") { app.log.append("send") } }.disabled()
    }
    try session.click("Send")
    #expect(session.app.log.isEmpty)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Settings of a field for programs` {
  @Test
  func `the arrows of a stepper run their closures`() throws {
    let session = Session { app, text in
      Input(text: text).stepper(
        onIncrement: { app.log.append("up") }, onDecrement: { app.log.append("down") })
    }
    session.send(key(.up), key(.down), key(.up))
    #expect(session.app.log == ["up", "down", "up"])
  }

  @Test
  func `line numbers align, and a line that wraps has one`() {
    let session = Session(columns: 30, rows: 14) { _, _ in
      Editor(text: "one two three four five six seven\n2\n3\n4\n5\n6\n7\n8\n9\nten")
        .lineNumbers()
    }
    expectNoDifference(
      session.rows,
      """
      ▌ 1 one two three four five  ▐
      ▌   six seven                ▐
      ▌ 2 2                        ▐
      ▌ 3 3                        ▐
      ▌ 4 4                        ▐
      ▌ 5 5                        ▐
      ▌ 6 6                        ▐
      ▌ 7 7                        ▐
      ▌ 8 8                        ▐
      ▌ 9 9                        ▐
      ▌10 ten                      ▐
      """)
  }

  @Test
  func `a narrow editor gives the cells of its line numbers to the text`() {
    func rows(_ isNumbered: Bool) -> String {
      Session(columns: 20) { _, _ in Editor(text: "one\ntwo").lineNumbers(isNumbered) }
        .rows
    }
    #expect(rows(true) == rows(false))
  }

  @Test
  func `no suggested text draws and types nothing`() {
    var suggestion: String? = " there"
    let session = Session { _, text in Editor(text: text).suggestedText(suggestion) }
    session.send(key(.end))
    #expect(session.rows.contains("hi there"))
    suggestion = nil
    session.send(key(.end), key(.right))
    #expect(!session.rows.contains("there"))
    #expect(session.app.text == "hi")
  }

  @Test
  func `an editor counts the characters left`() {
    let session = Session(columns: 30) { _, text in
      Editor(text: text).buttons { Button("Send") {} }.characterLimit(4)
    }
    expectNoDifference(
      session.rows,
      """
      ▌hi                          ▐
                            2 ▐Send▌
      """)
    session.send(
      key(.end), key(.character("a")), key(.character("b")), key(.character("c")))
    #expect(session.app.text == "hiabc")
    expectNoDifference(
      session.rows,
      """
      ▌hiabc                       ▐
                           +1 ▐Send▌
      """)
  }

  @Test
  func `a text that does not wrap keeps its line on one row`() {
    let text = "one two three four five six seven eight nine ten"
    func lines(_ wraps: Bool) -> Int {
      Session(columns: 30) { _, _ in Editor(text: text).wrap(wraps) }.rows
        .split(separator: "\n").count
    }
    #expect(lines(true) > lines(false))
  }
}

/// What a button is doing when its key is pressed.
private enum Phase: CaseIterable {
  case busy, disabled, ready
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Buttons of a field that share a key` {
  /// What Ctrl-S does on a screen with two buttons on it.
  private struct Press: Equatable {
    var log: [String]
    var reachesProgram: Bool
  }

  private static let columns = 70

  /// The screen `content` makes of the two buttons, over a legend.
  private static func session(
    _ first: Phase, _ second: Phase,
    content: @escaping (Button, Button, Binding<String>) -> some View
  ) -> Session {
    Session(columns: columns) { app, text in
      @MainActor
      func button(_ name: String, _ phase: Phase) -> Button {
        Button(name) { app.log.append(name) }.keyboardShortcut("ctrl", "s")
          .disabled(phase == .disabled).busy(phase == .busy)
      }
      return VStack(alignment: .leading, spacing: 0) {
        content(button("Send", first), button("Stop", second), text)
        KeyLegend()
      }
    }
  }

  private static func field(_ first: Phase, _ second: Phase) -> Session {
    session(first, second) { first, second, text in
      Input(text: text).buttons {
        first
        second
      }
    }
  }

  private static func press(_ session: Session) -> Press {
    session.send(key(.character("s"), .control))
    return Press(log: session.app.log, reachesProgram: !session.app.applied.isEmpty)
  }

  @Test
  func `the key does what it does with the same buttons on a page`() {
    for first in Phase.allCases {
      for second in Phase.allCases {
        let page = Self.session(first, second) { first, second, _ in
          HStack {
            first
            second
          }
        }
        expectNoDifference(
          Self.press(Self.field(first, second)), Self.press(page), "\(first), \(second)")
      }
    }
  }

  @Test
  func `the key presses an enabled button after a disabled one, as the legend says`() {
    let session = Self.field(.disabled, .ready)
    #expect(session.rows.contains("[Send  ⌃ s] ▐Stop  ⌃ s▌"))
    #expect(session.rows.contains("⌃s stop"))
    expectNoDifference(Self.press(session), Press(log: ["Stop"], reachesProgram: false))
  }

  @Test
  func `a busy button keeps the key from one after it, which does not show it`() {
    let session = Self.field(.busy, .ready)
    #expect(session.rows.contains("▐Send  ⠋  ▌ ▐Stop     ▌"))
    #expect(!session.rows.contains("⌃"))
    expectNoDifference(Self.press(session), Press(log: [], reachesProgram: false))
  }

  @Test
  func `only the first of two enabled buttons shows the key`() {
    let session = Self.field(.ready, .ready)
    #expect(session.rows.contains("▐Send  ⌃ s▌ ▐Stop     ▌"))
    #expect(session.rows.contains("⌃s send"))
  }
}

/// `view` with `help` as any view takes it, whatever `help` the view has of its own.
@MainActor
private func viewHelp(_ view: some View, _ text: String) -> some View {
  view.help(text)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `The help of a button` {
  private static let finder = Button(icon: .search) {}.keyboardShortcut("f")

  /// The rows a page with `content` over a legend draws, and what each of its nodes is
  /// described with.
  private static func page(_ content: some View) -> (
    rows: String, help: [DescriptionValue]
  ) {
    let session = Session(columns: 60) { _, _ in
      VStack(alignment: .leading, spacing: 0) {
        content
        KeyLegend()
      }
    }
    func help(of nodes: [DescribedNode]) -> [DescriptionValue] {
      nodes.flatMap { node in
        [node.nodeProps["help"]].compactMap(\.self) + help(of: node.children)
      }
    }
    return (session.rows, help(of: session.graph.describedNodes()))
  }

  @Test
  func `on a page it is what the help of any view is`() {
    func check(
      _ own: some View, _ modifier: some View, _ comment: Comment
    ) {
      let (own, modifier) = (Self.page(own), Self.page(modifier))
      expectNoDifference(own.rows, modifier.rows, "\(comment)")
      expectNoDifference(own.help, modifier.help, "\(comment)")
    }
    let finder = Self.finder
    #expect(Self.page(finder.help("Find")).help == [.string("Find")])
    check(finder.help("Find"), viewHelp(finder, "Find"), "alone")
    check(
      finder.help("Find").help("Seek"), viewHelp(viewHelp(finder, "Find"), "Seek"),
      "twice")
    check(
      finder.help("Find").tone(.warning).padding(1).help("Seek"),
      viewHelp(viewHelp(finder, "Find").tone(.warning).padding(1), "Seek"), "around")
    check(
      Buttons {
        Button("Wide enough to drop the next one, and then some more")
        finder.help("Find")
      },
      Buttons {
        Button("Wide enough to drop the next one, and then some more")
        viewHelp(finder, "Find")
      }, "in a group that drops it")
  }

  @Test
  func `a new help is drawn and described`() {
    var help = "Find"
    let session = Session { _, _ in Button(icon: .search).help(help) }
    #expect(session.rows == "▐Find▌")
    help = "Seek"
    session.graph.update()
    session.graph.layoutIfNeeded()
    #expect(session.rows == "▐Seek▌")
  }

  @Test
  func `it names a button of a field that shows only an icon`() {
    for isEditor in [false, true] {
      let session = Session(columns: 60) { app, text in
        let attach = Button(icon: .search) { app.log.append("attach") }
          .keyboardShortcut("ctrl", "r").help("Attach a file")
        return VStack(alignment: .leading, spacing: 0) {
          if isEditor {
            Editor(text: text).buttons { attach }
          } else {
            Input(text: text).buttons { attach }
          }
          KeyLegend()
        }
        .help("The draft")
      }
      #expect(session.rows.contains("▐Attach a file  ⌃ r▌"))
      #expect(session.rows.contains("⌃r attach a file"))
    }
  }

  @Test
  func `the description of a field has the help of its buttons`() {
    let input = Input(text: "hi").buttons { Button(icon: .search).help("Find") }
    guard case .list(let buttons)? = input.viewDescription.props["buttons"],
      case .record(let button)? = buttons.first
    else {
      Issue.record("no buttons: \(input.viewDescription)")
      return
    }
    #expect(button["help"] == .string("Find"))
  }
}
