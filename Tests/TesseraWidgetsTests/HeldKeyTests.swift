import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// A program with a default button.
@MainActor
private final class Program {
  private(set) var applied = 0
  private var parser = InputParser()
  private var root: ViewGraph?
  private var time = Duration.zero

  var graph: ViewGraph {
    guard let root else {
      preconditionFailure("The program has not started.")
    }
    return root
  }

  func start(key: String, @ViewBuilder _ content: @escaping @MainActor () -> some View) {
    root = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          content()
          Button("Apply") { self.apply() }.keyboardShortcut(key)
        }
      }, size: TerminalSize(columns: 40, rows: 12))
    graph.clipboardLimit = 1_000
    // As the program's loop does, so that the first stop takes the focus.
    graph.layoutIfNeeded()
    settle()
  }

  func apply() {
    applied += 1
  }

  @discardableResult
  func send(_ code: KeyCode, kind: KeyEventKind = .press) -> EventDisposition {
    let disposition = graph.dispatch(.key(Key(code: code, kind: kind)))
    settle()
    return disposition
  }

  /// Sends what a terminal writes, `pause` after the last.
  func type(_ text: String, after pause: Duration = .milliseconds(30)) {
    time += pause
    for event in parser.feed(contentsOf: Array(text.utf8)) {
      _ = graph.dispatch(event, at: time)
      settle()
    }
  }

  func settle() {
    for _ in 0..<2 {
      graph.update()
      graph.layoutIfNeeded()
    }
  }
}

/// A key that presses a default button.
private enum PressKey: String, CaseIterable {
  case enter
  case space

  var code: KeyCode {
    self == .enter ? .enter : .character(" ")
  }
}

/// What Escape puts away before it closes a search panel, by a text it shows.
private enum PanelLayer: String, CaseIterable {
  case menu = "Fresh"
  case question = "Really"
}

@MainActor
@Suite
struct HeldKeyTests {
  /// Output whose fold is out of sight once it is open, so that it leaves the key.
  private var output: some View {
    ANSIText((1...40).map { "line \($0)" }.joined(separator: "\n"))
      .preview(lines: 3)
      .frame(height: 5)
  }

  @Test(arguments: PressKey.allCases)
  private func `a held key that opened a preview does not press the default button`(
    key: PressKey
  ) {
    let program = Program()
    program.start(key: key.rawValue) { output }

    program.send(key.code)
    for _ in 0..<3 {
      program.send(key.code, kind: .repeat)
    }
    #expect(drawnText(of: program.graph, columns: 40, rows: 12).contains("line 5"))
    #expect(program.applied == 0)

    program.send(key.code, kind: .release)
    program.send(key.code)
    program.send(key.code, kind: .repeat)
    #expect(program.applied == 2)
  }

  @Test
  func `a held arrow goes on over the rows of a search panel`() {
    var selection: Int? = 0
    let program = Program()
    program.start(key: "enter") {
      SearchPanel(
        items: (0..<9).map { SearchPanelItem("row \($0)", value: $0) },
        selection: Binding(get: { selection }, set: { selection = $0 }))
    }

    program.send(.down)
    for _ in 0..<3 {
      program.send(.down, kind: .repeat)
    }
    #expect(selection == 4)

    program.send(.down, kind: .release)
    program.send(.up)
    program.send(.up, kind: .repeat)
    #expect(selection == 2)
  }

  @Test(arguments: PanelLayer.allCases)
  private func `a held Escape puts away one thing of a search panel`(layer: PanelLayer) {
    var closed = 0
    var scope = 0
    let program = Program()
    program.start(key: "space") {
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
        .scopes(
          selection: Binding(get: { scope }, set: { scope = $0 }),
          items: [SearchPanelScope("All", value: 0), SearchPanelScope("Fresh", value: 1)]
        )
        .actions([
          SearchPanelAction("Eat", confirm: { _ in "Really eat it?" }, action: { _ in })
            .keyboardShortcut("enter")
        ])
        .onClose { closed += 1 }
    }
    var screen: String { drawnText(of: program.graph, columns: 40, rows: 12) }

    switch layer {
    case .menu:
      program.send(.tab)
      program.send(.tab, kind: .release)
      program.send(.enter)
      program.send(.enter, kind: .release)
    case .question:
      program.send(.enter)
      program.send(.enter, kind: .release)
    }
    #expect(screen.contains(layer.rawValue))

    program.send(.escape)
    let afterPress = screen
    program.send(.escape, kind: .repeat)
    program.send(.escape, kind: .repeat)
    #expect(screen == afterPress)
    #expect(!screen.contains(layer.rawValue))
    #expect(closed == 0)

    program.send(.escape, kind: .release)
    program.send(.escape)
    #expect(closed == 1)
  }

  /// A panel with keys put on it, over a page with one of its own; `log` is told what ran.
  private func startPanel(
    _ program: Program, scope: Binding<Int>, query: Binding<String>,
    log: @escaping (String) -> Void
  ) {
    program.start(key: "ctrl") {
      SearchPanel(items: [SearchPanelItem("grow", value: 0)], selection: 0)
        .query(query)
        .scopes(
          selection: scope,
          items: [SearchPanelScope("All", value: 0), SearchPanelScope("Fresh", value: 1)]
        )
        .actions([
          SearchPanelAction("Eat", confirm: { _ in "Really eat it?" }, action: { _ in })
            .keyboardShortcut("enter"),
          SearchPanelAction("Blue") { log("blue") }.keyboardShortcut("ctrl", "b"),
        ])
        .id(1)
        .keyBinding("ctrl", "r", label: "rows") { log("rows") }
        .wording(Wording())
        .keyBinding("ctrl", "b", label: "never") { log("never") }
        .keyBinding("g", label: "typed") { log("typed") }
      Text("page")
        .keyBinding("ctrl", "o", label: "outside") { log("outside") }
    }
  }

  @Test
  func `a search panel leaves the keys put on it to the program, and no others`() {
    var ran: [String] = []
    var query = ""
    let program = Program()
    startPanel(
      program, scope: .constant(0), query: Binding(get: { query }, set: { query = $0 })
    ) { ran.append($0) }
    func press(_ character: Character, kind: KeyEventKind = .press) {
      let key = Key(code: .character(character), modifiers: .control, kind: kind)
      _ = program.graph.dispatch(.key(key))
      program.settle()
    }

    press("r")
    press("r", kind: .repeat)
    press("r", kind: .release)
    #expect(ran == ["rows", "rows"])
    press("o")
    press("b")
    #expect(ran == ["rows", "rows", "blue"])
    program.send(.character("g"))
    #expect(query == "g")
    #expect(ran == ["rows", "rows", "blue"])

    let labels = program.graph.keyDeclarations().map(\.declaration.label)
    #expect(labels.contains("rows"))
    #expect(!labels.contains("outside"))
    #expect(!labels.contains("typed"))
  }

  @Test(arguments: PanelLayer.allCases)
  private func `the keys put on a search panel wait for its question or menu`(
    layer: PanelLayer
  ) {
    var ran = 0
    let program = Program()
    startPanel(program, scope: .constant(0), query: .constant("")) { _ in ran += 1 }
    if layer == .menu {
      program.send(.tab)
    }
    program.send(.enter)
    #expect(
      drawnText(of: program.graph, columns: 40, rows: 12).contains(layer.rawValue))

    let key = Key(code: .character("r"), modifiers: .control)
    _ = program.graph.dispatch(.key(key))
    program.settle()
    #expect(ran == 0)
    #expect(!program.graph.keyDeclarations().contains { $0.declaration.label == "rows" })

    program.send(.escape)
    _ = program.graph.dispatch(.key(key))
    #expect(ran == 1)
  }

  @Test(arguments: [nil] + PanelLayer.allCases)
  private func `Ctrl-C and Ctrl-Z put on a search panel stay the program's`(
    layer: PanelLayer?
  ) {
    var interrupts = 0
    let program = Program()
    program.start(key: "ctrl") {
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
        .scopes(
          selection: .constant(0),
          items: [SearchPanelScope("All", value: 0), SearchPanelScope("Fresh", value: 1)]
        )
        .actions([
          SearchPanelAction("Eat", confirm: { _ in "Really eat it?" }, action: { _ in })
            .keyboardShortcut("enter")
        ])
        .keyBinding("ctrl", "c", label: "stop") { interrupts += 1 }
        .keyBinding("ctrl", "z", label: "undo") {}
    }
    if layer == .menu {
      program.send(.tab)
    }
    if layer != nil {
      program.send(.enter)
    }
    let screen = drawnText(of: program.graph, columns: 40, rows: 12)
    #expect(layer.map { screen.contains($0.rawValue) } ?? true)

    let interrupt = Key(code: .character("c"), modifiers: .control)
    #expect(program.graph.keyOffers(for: interrupt).count == 1)
    _ = program.graph.dispatch(.key(interrupt))
    #expect(interrupts == 1)
    #expect(program.graph.lastDispatch?.isUntakenInterrupt == false)
    #expect(
      program.graph.ownsKey(Key(code: .character("z"), modifiers: .control)))
  }

  @Test
  private func `Ctrl-C put on a disabled search panel ends the program`() {
    var interrupts = 0
    let program = Program()
    program.start(key: "ctrl") {
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
        .keyBinding("ctrl", "c", label: "off") { interrupts += 1 }
        .disabled(true)
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
    }

    _ = program.graph.dispatch(
      .key(Key(code: .character("c"), modifiers: .control)))
    #expect(interrupts == 0)
    #expect(program.graph.lastDispatch?.isUntakenInterrupt == true)
  }

  @Test(arguments: [false, true])
  private func `Ctrl-C put on a page of nothing but a search panel is taken`(
    showsMenu: Bool
  ) {
    var interrupts = 0
    let graph = ViewGraph(
      root: {
        VStack {
          SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
            .scopes(
              selection: .constant(0),
              items: [
                SearchPanelScope("All", value: 0), SearchPanelScope("Fresh", value: 1),
              ])
        }
        .keyBinding("ctrl", "c", label: "stop") { interrupts += 1 }
      }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    if showsMenu {
      _ = graph.dispatch(.key(Key(code: .tab)))
      _ = graph.dispatch(.key(Key(code: .enter)))
    }
    #expect(drawnText(of: graph, columns: 40, rows: 12).contains("Fresh") == showsMenu)

    let interrupt = Key(code: .character("c"), modifiers: .control)
    #expect(graph.keyOffers(for: interrupt).count == 1)
    _ = graph.dispatch(.key(interrupt))
    #expect(interrupts == 1)
  }

  @Test
  private func `Ctrl-C put around a disabled search panel is taken`() {
    var interrupts = 0
    let program = Program()
    program.start(key: "ctrl") {
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
        .disabled(true)
        .keyBinding("ctrl", "c", label: "stop") { interrupts += 1 }
      SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
    }

    _ = program.graph.dispatch(.key(Key(code: .character("c"), modifiers: .control)))
    #expect(interrupts == 1)
    #expect(program.graph.lastDispatch?.isUntakenInterrupt == false)
  }

  @Test(arguments: [false, true])
  private func `Ctrl-C put on a disabled page does nothing`(showsDialog: Bool) {
    var interrupts = 0
    let program = Program()
    program.start(key: "ctrl") {
      VStack {
        Text("page")
        Overlay(isPresented: .constant(showsDialog)) { Text("dialog") }
      }
      .keyBinding("ctrl", "c", label: "stop") { interrupts += 1 }
      .disabled(true)
    }

    _ = program.graph.dispatch(.key(Key(code: .character("c"), modifiers: .control)))
    #expect(interrupts == 0)
  }

  @Test(arguments: [false, true])
  private func `the innermost Ctrl-C around a search panel is taken`(showsMenu: Bool) {
    var ran: [String] = []
    let graph = ViewGraph(
      root: {
        VStack {
          Text("Header")
          VStack {
            SearchPanel(items: [SearchPanelItem("row", value: 0)], selection: 0)
              .scopes(
                selection: .constant(0),
                items: [
                  SearchPanelScope("All", value: 0), SearchPanelScope("Fresh", value: 1),
                ])
          }
          .keyBinding("ctrl", "c", label: "inner") { ran.append("inner") }
        }
        .keyBinding("ctrl", "c", label: "outer") { ran.append("outer") }
      }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    if showsMenu {
      _ = graph.dispatch(.key(Key(code: .tab)))
      _ = graph.dispatch(.key(Key(code: .enter)))
    }
    #expect(drawnText(of: graph, columns: 40, rows: 12).contains("Fresh") == showsMenu)

    _ = graph.dispatch(.key(Key(code: .character("c"), modifiers: .control)))
    #expect(ran == ["inner"])
  }

  /// Such a terminal does not tell a held key from one pressed again.
  @Test(arguments: PressKey.allCases)
  private func `repeats sent as presses are presses`(key: PressKey) {
    let program = Program()
    program.start(key: key.rawValue) { output }

    for _ in 0..<4 {
      program.send(key.code)
    }
    #expect(program.applied == 3)
  }

  /// What a terminal with the kitty protocol writes with the flags Tessera asks for: the main
  /// Enter's repeats are the bytes of its press, and its release is not told.
  @Test(arguments: [
    (name: "enter", press: "\r", again: "\r", applied: 3),
    (name: "enter", press: "\u{1B}[57414u", again: "\u{1B}[57414;1:2u", applied: 0),
    (name: "space", press: " ", again: " ", applied: 0),
  ])
  private func
    `of the keys a kitty terminal writes only the main Enter hides its repeats`(
      name: String, press: String, again: String, applied: Int
    )
  {
    let program = Program()
    program.start(key: name) { output }
    program.type("x")
    program.type("\u{1B}[120;1:3u")

    program.type(press)
    #expect(drawnText(of: program.graph, columns: 40, rows: 12).contains("line 5"))
    program.type(again, after: .milliseconds(500))
    program.type(again)
    program.type(again)
    #expect(program.applied == applied)
  }

  /// The first press after the lost release may be the first repeat; the next is too late.
  @Test
  func `a press after a lost release is taken for a repeat once`() {
    let program = Program()
    program.start(key: "space") { output }
    program.type("x")
    program.type("\u{1B}[120;1:3u")

    program.type(" ")
    program.type(" ", after: .milliseconds(600))
    #expect(program.applied == 0)
    for count in 1...3 {
      program.type(" ", after: .milliseconds(600))
      #expect(program.applied == count)
    }
  }

  @Test(arguments: PressKey.allCases)
  private func `a default button is pressed again by the key held on it`(key: PressKey) {
    let program = Program()
    program.start(key: key.rawValue) { Text("nothing to focus") }

    program.send(key.code)
    program.send(key.code, kind: .repeat)
    program.send(key.code, kind: .repeat)
    #expect(program.applied == 3)
  }

  /// The second button has another place in the tree than the first.
  @Test(arguments: PressKey.allCases)
  private func `a held key goes on from a button to the one that takes its place`(
    key: PressKey
  ) {
    let program = Program()
    var isAsked = true
    program.start(key: "x") {
      if isAsked {
        Button("Next") { isAsked = false }.keyboardShortcut(key.rawValue)
      } else {
        Button("Apply") { program.apply() }.keyboardShortcut(key.rawValue)
      }
    }

    program.send(key.code)
    #expect(program.applied == 0)
    program.send(key.code, kind: .repeat)
    #expect(program.applied == 1)
  }

  /// Its press came before the button did, or went to another window.
  @Test(arguments: PressKey.allCases)
  private func `a held key whose press nothing took presses no default button`(
    key: PressKey
  ) {
    let program = Program()
    program.start(key: key.rawValue) { Text("nothing to focus") }

    program.send(key.code, kind: .repeat)
    #expect(program.applied == 0)
  }

  /// Output that hands the focus to a diff, which copies by the key as a last resort.
  @Test(arguments: PressKey.allCases)
  private func `a held key copies a diff only when its press did`(key: PressKey) {
    let program = Program()
    let patch = "@@ -1 +1 @@\n-one\n+two"
    var focus: String?
    let binding = Binding(get: { focus }, set: { focus = $0 })
    program.start(key: "x") {
      ANSIText("one\ntwo\nthree").preview(
        lines: 1, isExpanded: Binding(get: { false }, set: { _ in focus = "diff" })
      )
      .focused(binding, equals: "output")
      Diff(patch).copyable().focused(binding, equals: "diff")
    }

    // Output takes the focus only once it is laid out.
    focus = "output"
    program.settle()
    #expect(focus == "output")

    #expect(program.send(key.code) == .handled)
    #expect(focus == "diff")
    #expect(program.send(key.code, kind: .repeat) == .ignored)

    program.send(key.code, kind: .release)
    #expect(program.send(key.code) == .handled)
    #expect(program.graph.takeCopyRequest()?.text == patch)
    #expect(program.send(key.code, kind: .repeat) == .handled)
  }
}
