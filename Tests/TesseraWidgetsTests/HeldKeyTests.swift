import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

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
