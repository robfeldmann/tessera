import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private func insert(_ text: String) -> DescribedEvent {
  TextEntryEvent.edit(.insert(text)).described(isSecret: false)
}

private func move(_ movement: TextEditMovement) -> DescribedEvent {
  TextEntryEvent.edit(.move(movement, extending: false)).described(isSecret: false)
}

private func delete(_ movement: TextEditMovement) -> DescribedEvent {
  TextEntryEvent.edit(.delete(movement)).described(isSecret: false)
}

private func replace(_ text: String) -> DescribedEvent {
  TextEntryEvent.replace(text).described(isSecret: false)
}

/// `text` with its caret after `caret` characters.
private func entry(_ text: String, caret: Int) -> (TextEntry, TextEntryState) {
  let entry = TextEntry(text)
  var state = TextEntryState(entry)
  _ = entry.receive(entry.place(caret), state: &state)
  return (entry, state)
}

@Suite
struct `Text entry answers` {
  @Test
  func `an edit with no answer is refused and the next builds on the program's text`() {
    var (entry, state) = entry("hello", caret: 2)

    #expect(entry.receive(insert("1"), state: &state) == .changed("he1llo"))
    entry.settle(&state)
    #expect(state.edit.cursor == 2)
    #expect(entry.receive(insert("X"), state: &state) == .changed("heXllo"))

    entry.text = "heXllo"
    entry.settle(&state)
    #expect(state.edit.cursor == 3)
  }

  @Test
  func `a refused edit gives the selection back`() {
    let entry = TextEntry("hello")
    var state = TextEntryState(entry)
    state.edit.select(anchor: 1, cursor: 4, in: "hello")

    _ = entry.receive(insert("1"), state: &state)
    entry.settle(&state)

    #expect(state.edit.selection == 1..<4)
  }

  @Test
  func `Backspace steps over a separator the program puts back`() {
    var (entry, state) = entry("1,234", caret: 2)

    #expect(entry.receive(delete(.characterBack), state: &state) == .changed("1234"))
    entry.settle(&state)
    #expect(state.edit.cursor == 1)
    #expect(entry.receive(delete(.characterBack), state: &state) == .changed(",234"))

    entry.text = "234"
    entry.settle(&state)
    #expect(state.edit.cursor == 0)
  }

  @Test
  func `Delete steps over a separator the program puts back`() {
    var (entry, state) = entry("5,555", caret: 1)

    #expect(entry.receive(delete(.characterForward), state: &state) == .changed("5555"))
    entry.settle(&state)
    #expect(state.edit.cursor == 2)
    #expect(entry.receive(delete(.characterForward), state: &state) == .changed("5,55"))

    entry.text = "555"
    entry.settle(&state)
    #expect(state.edit.cursor == 1)
  }

  @Test
  func `a cell of a code the program fills again stays the active one`() {
    var (entry, state) = entry("1234", caret: 2)
    entry.rules.codeLength = 4

    #expect(entry.receive(delete(.characterBack), state: &state) == .changed("124"))
    entry.settle(&state)

    #expect(state.edit.selection == 2..<2)

    // From the empty cell, Backspace takes the one before it.
    entry.text = "12"
    state = TextEntryState(entry)
    _ = entry.receive(delete(.characterBack), state: &state)
    entry.settle(&state)
    #expect(state.edit.selection == 1..<1)
  }

  @Test
  func `a refused deletion of a selection gives the selection back`() {
    let entry = TextEntry("hello")
    var state = TextEntryState(entry)
    state.edit.select(anchor: 1, cursor: 4, in: "hello")

    _ = entry.receive(delete(.characterBack), state: &state)
    entry.settle(&state)

    #expect(state.edit.selection == 1..<4)
  }

  @Test
  func `a letter the program turns into the one it replaced moves the caret on`() {
    var entry = TextEntry("ABC")
    var state = TextEntryState(entry)
    state.edit.select(anchor: 1, cursor: 2, in: "ABC")

    for letter in ["b", "x"] {
      guard case .changed(let text) = entry.receive(insert(letter), state: &state) else {
        Issue.record("\(letter) changed nothing")
        return
      }
      entry.text = text.uppercased()
      entry.settle(&state)
    }

    #expect(entry.text == "ABXC")
    #expect(state.edit.cursor == 3)
  }

  @Test
  func `an older text that arrives late leaves the newest one expected`() {
    // Typing the second `l` of `ll` changes nothing a comparison of the texts can place.
    var (entry, state) = entry("hello", caret: 2)
    for letter in ["X", "l"] {
      _ = entry.receive(insert(letter), state: &state)
      entry.settle(&state)
    }

    for text in ["heXllo", "helllo"] {
      entry.text = text
      entry.settle(&state)
    }

    #expect(state.edit.cursor == 3)
  }

  @Test
  func `the text last sent puts the caret where its edit left it, however late`() {
    // Typing the second `l` of `ll` changes nothing a comparison of the texts can place.
    var (entry, state) = entry("hello", caret: 2)
    _ = entry.receive(insert("l"), state: &state)
    entry.settle(&state)
    entry.settle(&state)
    #expect(state.edit.cursor == 2)

    entry.text = "helllo"
    entry.settle(&state)

    #expect(state.edit.cursor == 3)
  }

  @Test
  func `a late text leaves the caret with a person who moved it since`() {
    var (entry, state) = entry("hello", caret: 2)
    _ = entry.receive(insert("X"), state: &state)
    _ = entry.receive(move(.textStart), state: &state)
    _ = entry.receive(move(.characterForward), state: &state)
    _ = entry.receive(move(.characterForward), state: &state)

    entry.text = "heXllo"
    entry.settle(&state)

    #expect(state.edit.cursor == 2)
  }
}

@Suite
struct `Text entry rules` {
  @Test
  func `a press past the end of a wrapped row stays on that row`() {
    var entry = TextEntry("aaaa bbbb")
    entry.rules.lines = .wrapped(columns: 6)
    var state = TextEntryState(entry)
    state.isFocused = true
    let size = TerminalSize(columns: 6, rows: 2)
    let press = TextEntryDrawing(entry, state: state, size: size)
      .character(at: TerminalPosition(column: 5, row: 0))

    _ = entry.receive(
      entry.place(press.place, holdsRowEnd: press.holdsRowEnd), state: &state)

    #expect(TextEntryDrawing(entry, state: state, size: size).caret?.row == 0)
  }

  @Test
  func `a row past the text draws nothing, and a shortened text scrolls back into sight`()
  {
    var entry = TextEntry("a\nb\nc\nd\ne")
    entry.rules.lines = .multiple
    var state = TextEntryState(entry)
    state.isFocused = true
    let size = TerminalSize(columns: 6, rows: 2)
    entry.revealCaret(&state, size: size)
    #expect(state.edit.reveal.row == 3)

    state.isFocused = false
    entry.text = "a"
    let drawing = TextEntryDrawing(entry, state: state, size: size)
    let look = TextEntryLook(TextEntryStatus(), in: EnvironmentValues())
    let rows = (0..<2).map { row in
      drawing.runs(row: row, styles: look.text, cutMark: "").map(\.text)
    }

    #expect(rows == [["a"], []])
  }

  @Test
  func `a whole text is held to what a person can type`() {
    func replaced(
      _ text: String, _ new: String, _ rules: TextEditRules
    ) -> TextEntry.Outcome {
      var entry = TextEntry(text)
      entry.rules = rules
      var state = TextEntryState(entry)
      return entry.receive(replace(new), state: &state)
    }

    #expect(
      replaced("", "12-34 5678 90", TextEditRules(codeLength: 6)) == .changed("123456"))
    #expect(replaced("12", "", TextEditRules(codeLength: 6)) == .changed(""))
    #expect(replaced("12", "1-2", TextEditRules(codeLength: 6)) == .handled)
    #expect(replaced("a", "b\nc", TextEditRules()) == .changed("b c"))
    #expect(
      replaced("abcd", "abXYZcd", TextEditRules(limit: .caps(6))) == .changed("abXYcd"))
    #expect(replaced("abcd", "abXcd", TextEditRules(limit: .caps(4))) == .handled)
  }

  @Test
  func `a kind that shows no secret has no key and no event for it`() {
    var entry = TextEntry("a")
    entry.isSecret = true
    var state = TextEntryState(entry)
    let key = InputEvent.key(Key(code: .character("r"), modifiers: .control))
    #expect(entry.event(for: key, state: state)?.name == "reveal")

    entry.allowsReveal = false

    #expect(!entry.keys(in: Wording()).contains { $0.label == "show or hide" })
    #expect(entry.event(for: key, state: state)?.name != "reveal")
    #expect(
      entry.receive(DescribedEvent(name: "reveal"), state: &state) == .ignored)
    #expect(entry.isMasked(state))
  }

  @Test
  func `a disabled secret is dots even when it was revealed`() {
    var entry = TextEntry("abc")
    entry.isSecret = true
    entry.isRevealed = true
    let state = TextEntryState(entry)
    #expect(!entry.isMasked(state))

    entry.access = .disabled

    #expect(entry.isMasked(state))
    #expect(entry.stateDescription(state)["shown"] == .bool(false))
  }

  @Test
  func `a secret that cannot be edited takes a paste and keeps it to itself`() {
    var entry = TextEntry("abc")
    entry.isSecret = true
    entry.access = .reads
    var state = TextEntryState(entry)

    let event = entry.event(for: .paste("swordfish"), state: state)

    #expect(event?.isSecret == true)
    #expect(event?.value == nil)
    #expect(event.map { entry.receive($0, state: &state) } == .handled)
    entry.isSecret = false
    #expect(entry.event(for: .paste("swordfish"), state: state) == nil)
  }

  @Test
  func `a word of a masked text is all of it`() {
    var entry = TextEntry("one two three")
    entry.isSecret = true
    var state = TextEntryState(entry)

    _ = entry.receive(move(.wordBack), state: &state)
    #expect(state.edit.cursor == 0)
    _ = entry.receive(move(.wordForward), state: &state)
    #expect(state.edit.cursor == 13)
    #expect(entry.receive(delete(.wordBack), state: &state) == .changed(""))

    entry.isRevealed = true
    state = TextEntryState(entry)
    #expect(entry.receive(delete(.wordBack), state: &state) == .changed("one two "))
  }

  @Test
  func `the caret steps over hidden text and an edit keeps it`() {
    let entry = TextEntry("a**b**c")
    let shown = DecoratedText(
      "a**b**c",
      decorations: [
        EditorDecor(from: 1, to: 3, .hide), EditorDecor(from: 4, to: 6, .hide),
      ])
    var state = TextEntryState(entry)

    let places = (0..<4).map { _ in
      _ = entry.receive(move(.characterBack), state: &state) { _ in shown }
      return state.edit.cursor
    }
    #expect(places == [6, 3, 0, 0])

    _ = entry.receive(entry.place(1, in: shown), state: &state) { _ in shown }
    #expect(state.edit.cursor == 3)
    #expect(
      entry.receive(insert("X"), state: &state) { _ in shown }
        == .changed("a**Xb**c"))
  }
}

/// `a`, `b` and `c` with a hidden `**` on each side of the `b`.
@Suite
struct `Text entry edits beside hidden text` {
  private static let text = "a**b**c"

  /// The text that `events` make of `start` and the caret then, `anchor` and `cursor` being
  /// bytes of it. Each `*` of the text is hidden, and the program holds what `answering`
  /// makes of each edit.
  private func edited(
    _ start: String = text, anchor: Int? = nil, cursor: Int, limit: TextEditLimit? = nil,
    answering: (String) -> String = \.self, _ events: DescribedEvent...
  ) -> [String] {
    var entry = TextEntry(start)
    entry.rules.limit = limit ?? entry.rules.limit
    var state = TextEntryState(entry)
    state.edit.select(anchor: anchor ?? cursor, cursor: cursor, in: start)
    for event in events {
      let text = entry.text
      let outcome = entry.receive(event, state: &state) { _ in
        DecoratedText(
          text,
          decorations: text.utf16.enumerated().filter { $0.element == 42 }
            .map { EditorDecor(from: $0.offset, to: $0.offset + 1, .hide) })
      }
      if case .changed(let new) = outcome {
        entry.text = answering(new)
        entry.settle(&state)
      }
    }
    return [entry.text, "\(state.edit.anchor)-\(state.edit.cursor)"]
  }

  @Test
  func `a caret between a letter and a mark that shows on it is after both`() {
    // The mark joins the hidden character before it, and shows on the letter.
    let text = "a*\u{323}b"
    #expect(edited(text, cursor: 1, delete(.characterBack)) == ["*b", "0-0"])
    #expect(edited(text, cursor: 1, insert("x")) == ["a*\u{323}xb", "5-5"])
    #expect(edited(text, cursor: 1, move(.characterBack)) == [text, "0-0"])
  }

  @Test
  func `a caret inside a character that shows whole again is after it`() {
    let entry = TextEntry("e\u{323}a")
    var state = TextEntryState(entry)
    // Where a move left it while a range that ended there was hidden.
    state.edit.place(at: 1)
    #expect(entry.receive(delete(.characterBack), state: &state) == .changed("a"))
  }

  @Test
  func `a deletion takes the character that shows beside the caret`() {
    // The caret after `b` stands after the range hidden there.
    #expect(edited(cursor: 6, delete(.characterBack)) == ["a****c", "3-3"])
    #expect(edited(cursor: 4, delete(.characterBack)) == ["a****c", "3-3"])
    #expect(edited(cursor: 1, delete(.characterForward)) == ["a****c", "3-3"])
    #expect(edited(cursor: 3, delete(.characterBack)) == ["**b**c", "0-0"])
    #expect(
      edited(cursor: 6, delete(.characterBack), delete(.characterBack))
        == ["****c", "0-0"])
    #expect(edited(cursor: 0, delete(.characterBack)) == ["a**b**c", "0-0"])
  }

  @Test
  func `a deletion by a word or to an end of the line keeps what is hidden`() {
    #expect(edited(cursor: 6, delete(.wordBack)) == ["****c", "0-0"])
    #expect(edited(cursor: 6, delete(.lineStart)) == ["****c", "0-0"])
    #expect(edited(cursor: 3, delete(.lineEnd)) == ["a****", "3-3"])
  }

  @Test
  func `an edit over a selection keeps what is hidden in it`() {
    #expect(edited(anchor: 0, cursor: 6, delete(.characterBack)) == ["****c", "0-0"])
    #expect(
      edited(anchor: 3, cursor: 6, insert("x"), insert("y")) == ["a**xy**c", "5-5"])
    let paste = TextEntryEvent.edit(.paste("xyz")).described(isSecret: false)
    #expect(edited(anchor: 6, cursor: 0, paste) == ["xyz****c", "3-3"])
  }

  @Test
  func `a deletion that leaves nothing to see leaves nothing`() {
    #expect(edited(anchor: 0, cursor: 7, delete(.characterBack)) == ["", "0-0"])
    #expect(edited(cursor: 7, delete(.lineStart)) == ["", "0-0"])
    let back = delete(.characterBack)
    #expect(edited(cursor: 7, back, back) == ["a****", "3-3"])
    #expect(edited(cursor: 7, back, back, back) == ["", "0-0"])
    for movement in [TextEditMovement.characterBack, .characterForward, .wordBack] {
      #expect(edited("**", cursor: 2, delete(movement)) == ["", "0-0"])
    }
  }

  @Test
  func `an edit over all that shows replaces what is hidden too`() {
    let paste = TextEntryEvent.edit(.paste("xyz")).described(isSecret: false)
    #expect(edited(anchor: 7, cursor: 0, insert("x")) == ["x", "1-1"])
    #expect(edited(anchor: 7, cursor: 0, paste) == ["xyz", "3-3"])
    #expect(
      edited(anchor: 0, cursor: 7, delete(.characterBack), insert("x")) == ["x", "1-1"])
    // With nothing selected, a mark that is all there is stays before what is typed.
    #expect(edited("**", cursor: 2, insert("x")) == ["**x", "3-3"])
  }

  @Test
  func `hidden text the program puts back leaves the caret past it`() {
    let puttingBack = { (text: String, cursor: Int, event: DescribedEvent) in
      edited(text, cursor: cursor, answering: { _ in text }, event)
    }
    #expect(puttingBack("**b", 3, delete(.characterBack)) == ["**b", "2-2"])
    #expect(puttingBack("**", 2, delete(.characterBack)) == ["**", "2-2"])
    #expect(puttingBack("a**b**c", 7, delete(.wordBack)) == ["a**b**c", "0-0"])
    #expect(puttingBack("a**b**c", 0, delete(.characterForward)) == ["a**b**c", "3-3"])
    #expect(puttingBack("a**b**c", 0, delete(.wordForward)) == ["a**b**c", "7-7"])
  }

  @Test
  func `a character typed inside a hidden range goes after it`() {
    #expect(edited(cursor: 2, insert("x")) == ["a**xb**c", "4-4"])
  }

  @Test
  func `the limit counts what is hidden, and what it stops leaves the selection`() {
    #expect(
      edited(anchor: 3, cursor: 6, limit: .caps(7), insert("xy")) == ["a**x**c", "4-4"])
    #expect(
      edited(anchor: 3, cursor: 6, limit: .caps(6), insert("x")) == ["a**b**c", "3-6"])
  }
}
