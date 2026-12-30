import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// An application with a view that takes some keys, and one that captures input.
private final class Held: Application {
  private(set) var applied: [Key] = []
  var takenKeys: [Character] = ["c", "h", "C", "?", "!", "с", "q"]
  var showsTaker = true
  var captures = false

  var releasesApplied: [KeyCode] {
    applied.filter { $0.kind == .release }.map(\.code)
  }

  var body: some View {
    VStack {
      if showsTaker {
        Taker(keys: takenKeys, capturesInput: captures)
      }
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      applied.append(key)
    }
  }
}

private struct Taker: DescribedView {
  let keys: [Character]
  let capturesInput: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "taker")
  }

  var isFocusable: Bool { true }

  var declaredKeys: [KeyDeclaration] {
    keys.map {
      KeyDeclaration(
        KeyPattern(.character($0)), label: "take", event: DescribedEvent(name: "take"))
    }
  }

  var body: some View {
    TextRows("taker")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

@MainActor
private struct Session {
  let app = Held()
  let graph: ViewGraph

  init() {
    let app = app
    graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 4))
    graph.update()
  }

  func send(_ event: InputEvent) {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  }

  func press(_ character: Character, _ modifiers: Modifiers = []) {
    send(.key(Key(code: .character(character), modifiers: modifiers)))
  }

  /// Sends what the terminal writes, as the program reads it.
  func receive(_ bytes: String) {
    var parser = InputParser()
    parser.feed(contentsOf: Array(bytes.utf8)).forEach(send)
  }

  func release(
    _ character: Character, _ modifiers: Modifiers = [], shifted: Character? = nil,
    base: Character? = nil
  ) {
    send(
      .key(
        Key(
          code: .character(character), modifiers: modifiers, kind: .release,
          shiftedCode: shifted.map(KeyCode.character),
          baseLayoutCode: base.map(KeyCode.character))))
  }
}

@Test @MainActor
func `the program does not hear the release of a key a view took`() {
  let session = Session()

  // A held text key repeats as its text again.
  session.receive("cc\u{1B}[99;1:3u")

  #expect(session.app.applied.isEmpty)
}

@Test @MainActor
func `the program hears the release of a key it was given`() {
  let session = Session()
  session.app.showsTaker = false
  session.graph.update()
  session.press("c")
  session.app.showsTaker = true
  session.app.captures = true
  session.graph.update()

  session.release("c")

  #expect(session.app.releasesApplied == [.character("c")])
}

@Test @MainActor
func `the program hears a release that follows no press`() {
  let session = Session()

  session.release("c")

  #expect(session.app.releasesApplied == [.character("c")])
}

@Test @MainActor
func `keys held together are each released to whoever took the press`() {
  let session = Session()

  session.press("c")
  session.press("z")
  session.press("h")
  session.release("z")
  session.release("c")
  session.release("h")

  #expect(session.app.releasesApplied == [.character("z")])
}

@Test @MainActor
func `a release is matched to its press however the modifiers were let go`() {
  let session = Session()

  // Shift let go first: the typed capital is released as the small letter.
  session.press("C")
  session.release("c")
  // Shift still held.
  session.press("C")
  session.release("c", .shift, shifted: "C")
  // Shifted punctuation and digits of a US layout, with Shift let go first.
  session.press("?")
  session.release("/")
  session.press("!")
  session.release("1")
  // A modifier taken up after the press.
  session.press("h")
  session.release("h", .control)
  // Another script: the release names the key of a US layout in that place too.
  session.press("с")
  session.release("с", base: "c")
  // Shifted punctuation of a layout that has it on another key than a US one.
  session.press("?")
  session.release("ß", .shift, shifted: "?", base: "-")

  #expect(session.app.applied.isEmpty)
}

@Test @MainActor
func `a release is matched to its own key before one that only shares its place`() {
  let session = Session()

  // AZERTY: its Q is where a US layout has A, and its A where a US layout has Q.
  session.press("q")
  session.press("a")
  session.release("q", base: "a")
  session.release("a", base: "q")

  #expect(session.app.releasesApplied == [.character("a")])
}

@Test @MainActor
func `a release stays from the program after the view that took the press left`() {
  let session = Session()
  session.press("c")
  session.app.showsTaker = false
  session.graph.update()

  session.release("c")

  #expect(session.app.applied.isEmpty)
}

@Test @MainActor
func `the program hears the release of its key though a view took a repeat`() {
  let session = Session()
  session.app.showsTaker = false
  session.graph.update()
  session.receive("c")
  session.app.showsTaker = true
  session.graph.update()

  session.receive("cc\u{1B}[99;1:3u")

  #expect(session.app.releasesApplied == [.character("c")])
}

@Test @MainActor
func `a taken key's release stays from the program though it was given a repeat`() {
  let session = Session()
  session.receive("c")
  session.app.showsTaker = false
  session.graph.update()

  session.receive("c\u{1B}[99;1:3u")

  #expect(session.app.releasesApplied.isEmpty)
}

@Test(arguments: [("#", "3"), ("&", "7")] as [(Character, Character)]) @MainActor
func `two keys a US layout has in one place are two keys`(
  own: Character, digit: Character
) {
  // German and UK have `#` on a key of its own, AZERTY has `&` where a US layout has 1.
  let session = Session()
  session.app.takenKeys = [digit]
  session.graph.update()

  session.press(own)
  session.press(digit)
  session.release(own, base: "1")
  session.release(digit)

  #expect(session.app.releasesApplied == [.character(own)])
}

@Test @MainActor
func `a number pad digit is not the digit of the main block`() {
  let session = Session()
  session.app.takenKeys = ["1"]
  session.graph.update()
  let pad = Key(code: .keypad(.one))

  // Taken as the digit it stands for, then the main block's own, which is left alone.
  session.send(.key(pad))
  session.app.showsTaker = false
  session.graph.update()
  session.press("1")
  session.send(.key(Key(code: pad.code, kind: .release)))
  session.release("1")

  #expect(session.app.releasesApplied == [.character("1")])
}

@Test(arguments: [
  // The key before it is let go late.
  ("ac", "\u{1B}[97;1:3uc\u{1B}[99;1:3u"),
  // Shift goes down while it is held.
  ("c", "C\u{1B}[99:67;2:3u"),
  // Ctrl is let go while it is held.
  ("\u{1B}[99;5u", "c\u{1B}[99;1:3u"),
]) @MainActor
func `a held key stays with the program whatever else is pressed or let go`(
  first: String, rest: String
) {
  let session = Session()
  session.app.showsTaker = false
  session.graph.update()
  session.receive(first)
  session.app.showsTaker = true
  session.graph.update()

  session.receive(rest)

  #expect(session.app.releasesApplied.last == .character("c"))
}

@Test @MainActor
func `losing the terminal's focus forgets the held keys`() {
  let session = Session()
  session.press("c")
  session.send(.focusLost)

  session.release("c")

  #expect(session.app.releasesApplied == [.character("c")])
}

@Test @MainActor
func `a new press of a key forgets one whose release was lost`() {
  let session = Session()
  session.press("c")
  session.app.showsTaker = false
  session.graph.update()

  // Another key let go in between tells a new press from a repeat.
  session.release("z")
  session.press("c")
  session.release("c")

  #expect(session.app.releasesApplied == [.character("z"), .character("c")])
}

@Test @MainActor
func `presses that are never released are not all remembered`() {
  let session = Session()
  let letters = (0..<100).compactMap { Unicode.Scalar(0x4E00 + $0).map(Character.init) }
  session.app.takenKeys = letters
  session.graph.update()
  for letter in letters {
    session.press(letter)
  }

  session.release(letters[0])
  session.release(letters[99])

  #expect(session.app.releasesApplied == [.character(letters[0])])
}
