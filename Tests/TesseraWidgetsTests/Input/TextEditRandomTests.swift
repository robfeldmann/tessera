import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Long runs of random commands, held against a model that edits an array of characters and
/// works everything out from the whole text each time.
@Suite(.timeLimit(.minutes(2)))
struct TextEditRandomTests {
  /// SplitMix64: the same numbers from the same seed on every platform.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var mixed = state
      mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
      mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
      return mixed ^ (mixed >> 31)
    }
  }

  /// The slow, plain model: characters in an array and places counted in characters.
  private struct Reference {
    var characters: [Character]
    var cursor: Int
    var anchor: Int
    let takesBreaks: Bool

    var text: String { String(characters) }
    var selected: Range<Int> { min(cursor, anchor)..<max(cursor, anchor) }

    func bytes(before count: Int) -> Int { String(characters[..<count]).utf8.count }

    /// Puts `inserted` in place of `range`, then counts the characters again, since those on
    /// either side of an edit may have joined.
    mutating func replace(_ range: Range<Int>, with inserted: String) {
      let head = String(characters[..<range.lowerBound]) + inserted
      let place = head.utf8.count
      characters = Array(head + String(characters[range.upperBound...]))
      cursor = characters.count
      while cursor > 0, bytes(before: cursor - 1) >= place {
        cursor -= 1
      }
      anchor = cursor
    }

    /// The bounds of every word of the whole text. What takes no cell is none.
    func words() -> [Range<Int>] {
      let text = text
      let bounds = text.matches(of: /\b/).map {
        text.distance(from: text.startIndex, to: $0.range.lowerBound)
      }
      return zip(bounds, bounds.dropFirst()).map { $0..<$1 }.filter { range in
        characters[range].contains {
          !$0.isWhitespace && !$0.isPunctuation && !($0.isASCII && $0.isSymbol)
            && ($0.isASCII || isSupportedStoredGrapheme(String($0)))
        }
      }
    }

    func target(of movement: TextEditMovement) -> Int {
      let isBreak = { (character: Character) in character == "\n" || character == "\r\n" }
      switch movement {
      case .characterBack:
        return max(cursor - 1, 0)
      case .characterForward:
        return min(cursor + 1, characters.count)
      case .lineEnd where takesBreaks:
        return characters[cursor...].firstIndex(where: isBreak) ?? characters.count
      case .lineStart where takesBreaks:
        return (characters[..<cursor].lastIndex(where: isBreak) ?? -1) + 1
      case .textStart, .lineStart:
        return 0
      case .wordBack:
        return words().last { $0.lowerBound < cursor }?.lowerBound ?? 0
      case .wordForward:
        return words().first { $0.upperBound > cursor }?.upperBound ?? characters.count
      default:
        return characters.count
      }
    }

    mutating func perform(_ command: TextEditCommand) {
      switch command {
      case .delete(let movement):
        let target = target(of: movement)
        replace(
          selected.isEmpty ? min(cursor, target)..<max(cursor, target) : selected,
          with: "")
      case .insert(let text), .paste(let text):
        guard !text.isEmpty else {
          return
        }
        replace(
          selected,
          with: String(
            Array(text).map { character in
              character == "\r" || isLineBreak(character)
                ? (takesBreaks ? "\n" : " ") : character
            }))
      case .move(let movement, let extending):
        let edge: Int? =
          switch movement {
          case .characterBack where !extending && !selected.isEmpty: selected.lowerBound
          case .characterForward where !extending && !selected.isEmpty:
            selected.upperBound
          default: nil
          }
        cursor = edge ?? target(of: movement)
        if !extending {
          anchor = cursor
        }
      case .submit:
        break
      }
    }

    private func isLineBreak(_ character: Character) -> Bool {
      character == "\n" || character == "\r\n"
    }
  }

  /// Characters that join, take two cells, take none, or end a line, among plain ones.
  private static let pieces = [
    "a", "b", "word", " ", "  ", ".", "你", "好", "👩‍👩‍👧", "🎉", "🇺🇸", "🇺", "🇸", "e\u{301}",
    "\u{301}",
    "\u{200D}", "👩", "\t", "\n", "\r\n", "\r", "ﾞ", "\u{200B}", "\u{A0}", "-", "க்", "ᄀ",
    "ᅡ",
  ]
  private static let movements: [TextEditMovement] = [
    .characterBack, .characterForward, .lineEnd, .lineStart, .textEnd, .textStart,
    .wordBack,
    .wordForward,
  ]

  private static func text(_ count: Int, using generator: inout Generator) -> String {
    (0..<count).map { _ in pieces.randomElement(using: &generator) ?? "" }.joined()
  }

  private static func command(using generator: inout Generator) -> TextEditCommand {
    let movement = movements.randomElement(using: &generator) ?? .textEnd
    switch Int.random(in: 0..<20, using: &generator) {
    case 0..<8:
      return .insert(text(1, using: &generator))
    case 8:
      return .paste(text(Int.random(in: 0...12, using: &generator), using: &generator))
    case 9..<12:
      return .delete(.characterBack)
    case 12:
      return .delete(movement)
    default:
      return .move(movement, extending: Int.random(in: 0..<3, using: &generator) == 0)
    }
  }

  /// `text` with each `*` hidden.
  private static func starless(_ text: String) -> DecoratedText {
    DecoratedText(
      text,
      decorations: text.utf16.enumerated().filter { $0.element == 42 }
        .map { EditorDecor(from: $0.offset, to: $0.offset + 1, .hide) })
  }

  /// `text` as an editor draws it before wrapping: each control character that ends no line as
  /// U+FFFD, which a mark that would otherwise stand alone must not join.
  private static func shown(_ text: String) -> String {
    var shown = ""
    var isAfterControl = false
    for character in text {
      let isControl =
        character.unicodeScalars.first?.properties.generalCategory == .control
        && character != "\n" && character != "\r\n"
      if isControl {
        shown += "\u{FFFD}"
      } else {
        if isAfterControl, " \(character)".count == 1 {
          shown += "\u{200B}"
        }
        shown.append(character)
      }
      isAfterControl = isControl
    }
    return shown
  }

  /// The characters of `content` that take cells.
  private static func stored(_ content: Substring) -> String {
    String(content.filter { isSupportedStoredGrapheme(String($0)) })
  }

  @Test(arguments: [TextEditLines.single, .multiple, .wrapped(columns: 9)], 1...12)
  func `random edits agree with the plain model`(lines: TextEditLines, seed: UInt64) {
    var generator = Generator(state: seed)
    var text = ""
    var state = TextEditState(text: text)
    var reference = Reference(
      characters: [], cursor: 0, anchor: 0, takesBreaks: lines != .single)
    let rules = TextEditRules(lines: lines)
    for step in 0..<300 {
      let command = Self.command(using: &generator)
      _ = state.perform(command, on: &text, rules: rules)
      reference.perform(command)
      let agrees =
        Array(text.utf8) == Array(reference.text.utf8)
        && state.cursor == reference.bytes(before: reference.cursor)
        && state.anchor == reference.bytes(before: reference.anchor)
      guard agrees else {
        Issue.record("step \(step) \(command): \(text.debugDescription) \(state)")
        return
      }
    }
  }

  @Test(arguments: 101...112)
  func `random edits beside hidden text agree with the model of what shows`(seed: UInt64)
  {
    var generator = Generator(state: seed)
    let marks = ["\u{301}", "\u{200D}", "🏽"]
    let pieces = ["a", "word", " ", ".", "你", "👍", "*", "**"] + marks
    let start = (0..<8).map { _ in pieces.randomElement(using: &generator) ?? "" }
      .joined()
    var entry = TextEntry("a" + start)
    var state = TextEntryState(entry)
    // A mark after a hidden character is one character with it, and joins what shows before it.
    var hiddenCount = start.utf8.count { $0 == 42 }
    var reference = Reference(
      characters: Array(Self.starless(entry.text).text), cursor: 0, anchor: 0,
      takesBreaks: false)
    reference.perform(.move(.textEnd, extending: false))
    for step in 0..<300 {
      // An emptied field goes on with marks around new text.
      if entry.text.isEmpty {
        entry = TextEntry("*b*")
        state = TextEntryState(entry)
        hiddenCount = 2
        reference = Reference(
          characters: ["b"], cursor: 1, anchor: 1, takesBreaks: false)
      }
      var command = Self.command(using: &generator)
      switch command {
      case .insert, .paste: command = .insert((["x", "你", " "] + marks)[step % 6])
      default: break
      }
      let old = reference
      reference.perform(command)
      let event = TextEntryEvent.edit(command).described(isSecret: false)
      let outcome = entry.receive(event, state: &state) { _ in Self.starless(entry.text) }
      if case .changed(let text) = outcome {
        entry.text = text
        entry.settle(&state)
        if reference.characters.isEmpty || old.selected.count == old.characters.count {
          hiddenCount = 0
        }
      }
      let shown = Self.starless(entry.text)
      let agrees =
        shown.text == reference.text
        && shown.drawn(state.edit.cursor) == reference.bytes(before: reference.cursor)
        && shown.drawn(state.edit.anchor) == reference.bytes(before: reference.anchor)
        && entry.text.utf8.count { $0 == 42 } == hiddenCount
      guard agrees else {
        Issue.record("step \(step) \(command): \(entry.text) \(state.edit)")
        return
      }
    }
  }

  @Test(arguments: [TextEditLines.single, .multiple], 41...52)
  func `random edits taken back end in the first text, and made again in the last`(
    lines: TextEditLines, seed: UInt64
  ) {
    var generator = Generator(state: seed)
    let first = Self.text(6, using: &generator)
    var entry = TextEntry(first)
    entry.rules = TextEditRules(lines: lines)
    var state = TextEntryState(entry)
    // The texts there were, each of which an undo may stop at.
    var texts: Set<[UInt8]> = [Array(first.utf8)]
    func send(_ event: TextEntryEvent) -> Bool {
      guard
        case .changed(let text) = entry.receive(
          event.described(isSecret: false), state: &state)
      else {
        return false
      }
      entry.text = text
      entry.settle(&state)
      return true
    }
    for _ in 0..<150 {
      _ = send(.edit(Self.command(using: &generator)))
      texts.insert(Array(entry.text.utf8))
    }
    let last = entry.text
    var count = 0
    while send(.undo) {
      count += 1
      #expect(texts.contains(Array(entry.text.utf8)))
    }
    #expect(Array(entry.text.utf8) == Array(first.utf8))
    for _ in 0..<count {
      #expect(send(.redo))
    }
    #expect(!send(.redo))
    #expect(Array(entry.text.utf8) == Array(last.utf8))
  }

  @Test(arguments: [TextEditLines.single, .multiple, .wrapped(columns: 9)], 21...32)
  func `the caret is always on a cell the field shows`(lines: TextEditLines, seed: UInt64)
  {
    var generator = Generator(state: seed)
    var text = Self.text(20, using: &generator)
    var state = TextEditState(text: text)
    var layout = TextEditLayout(text, lines: lines)
    let rules = TextEditRules(lines: lines)
    let size = TerminalSize(columns: 9, rows: lines == .single ? 1 : 3)
    for step in 0..<300 {
      var command = Self.command(using: &generator)
      let vertical = [TextEditMovement.rowUp, .rowDown, .rowEnd, .rowStart]
      if Bool.random(using: &generator),
        let movement = vertical.randomElement(using: &generator)
      {
        command = .move(movement, extending: false)
      }
      let before = layout.position(of: state)
      let old = state
      let outcome = state.perform(command, on: &text, rules: rules)
      layout.update(to: text)
      let previous = state.reveal
      state.revealCaret(in: layout, size: size)

      let position = layout.position(of: state)
      let caret = state.caret(in: layout, size: size)
      var failures: [String] = []
      if layout != TextEditLayout(text, lines: lines) {
        failures.append("updating the layout differs from making it")
      }
      if caret == nil {
        failures.append("the caret is out of view")
      }
      if text.index(atUTF8: state.cursor).samePosition(in: text) == nil {
        failures.append("the caret is inside a character")
      }
      if (previous.row..<(previous.row + size.rows)).contains(position.row),
        previous.row != state.reveal.row, previous.row + size.rows <= layout.rowCount
      {
        failures.append("it scrolled with the caret in view")
      }
      if case .move(.rowDown, _) = command, outcome == .handled,
        position.row != before.row + 1
      {
        failures.append("down went to row \(position.row) from \(before.row)")
      }
      if case .move(.rowUp, _) = command, outcome == .handled,
        position.row != before.row - 1
      {
        failures.append("up went to row \(position.row) from \(before.row)")
      }
      if case .move(.rowEnd, _) = command, position.row != before.row {
        failures.append("the row's end is on row \(position.row), not \(before.row)")
      }
      if outcome == .ignored, state.cursor != old.cursor {
        failures.append("an ignored command moved the caret")
      }
      for row in 0..<size.rows where state.reveal.row + row < layout.rowCount {
        let visible = layout.visible(
          row: state.reveal.row + row, reveal: state.reveal.column, columns: size.columns)
        let cells = visible.content.reduce(visible.column) { cells, character in
          let grapheme = String(character)
          return cells
            + (isSupportedStoredGrapheme(grapheme) ? terminalCellWidth(of: grapheme) : 0)
        }
        if cells > size.columns {
          failures.append("row \(row) draws \(cells) cells")
        }
      }
      guard failures.isEmpty else {
        Issue.record(
          "step \(step) \(command): \(failures) \(text.debugDescription) \(state)")
        return
      }
    }
  }

  @Test(arguments: 81...92)
  func `a page goes where as many single rows go`(seed: UInt64) {
    var generator = Generator(state: seed)
    for _ in 0..<40 {
      let text = Self.text(30, using: &generator)
      let shown = Int.random(in: 1...5, using: &generator)
      let rules = TextEditRules(lines: .wrapped(columns: 6), visibleRows: shown)
      var paged = TextEditState(text: text)
      let place = Int.random(in: 0...text.utf8.count, using: &generator)
      paged.select(anchor: place, cursor: place, in: text)
      var stepped = paged
      var edited = text
      for _ in 0..<4 {
        let isDown = Bool.random(using: &generator)
        let outcome = paged.perform(
          .move(isDown ? .pageDown : .pageUp, extending: false), on: &edited, rules: rules
        )
        guard outcome == .handled else {
          break
        }
        for _ in 0..<max(shown - 1, 1) {
          _ = stepped.perform(
            .move(isDown ? .rowDown : .rowUp, extending: false), on: &edited, rules: rules
          )
        }
        #expect(paged == stepped, "\(text.debugDescription) by \(shown)")
      }
    }
  }

  @Test(arguments: 41...52)
  func `an editor wraps text where text itself does, and keeps a line's indent`(
    seed: UInt64
  ) {
    var generator = Generator(state: seed)
    for _ in 0..<40 {
      let text = Self.text(15, using: &generator).replacing("\t", with: "")
      let columns = Int.random(in: 3...14, using: &generator)
      let layout = TextEditLayout(text, lines: .wrapped(columns: columns))
      let rows = (0..<layout.rowCount).map { row in
        Self.stored(layout.visible(row: row, reveal: 0, columns: columns).content)
      }
      var expected: [String] = []
      let drawn = Self.shown(text)
      var end = drawn.startIndex
      for row in TextRows(drawn).wrappedRows(in: columns - 1) {
        // The spaces Text drops before a line's first word, one wider than the row, take
        // a row here.
        let gap = drawn[end..<row.lowerBound]
        let lineEnd = gap.lastIndex { $0 == "\n" || $0 == "\r\n" }
        if end == drawn.startIndex || lineEnd != nil {
          let indent = gap[(lineEnd.map { gap.index(after: $0) } ?? gap.startIndex)...]
          if indent.unicodeScalars.contains(" ") {
            expected.append(Self.stored(indent.prefix(columns - 1)))
          }
        }
        expected.append(Self.stored(drawn[row]))
        end = row.upperBound
      }
      #expect(rows == expected, "\(text.debugDescription) in \(columns)")
    }
  }

  @Test(arguments: 61...72)
  func `a caret follows any change of the text to a place between characters`(
    seed: UInt64
  ) {
    var generator = Generator(state: seed)
    for _ in 0..<200 {
      let head = Self.text(4, using: &generator)
      let tail = Self.text(4, using: &generator)
      let old = head + Self.text(4, using: &generator) + tail
      let text = head + Self.text(4, using: &generator) + tail
      var state = TextEditState(text: old)
      state.select(
        anchor: Int.random(in: 0...old.utf8.count, using: &generator),
        cursor: Int.random(in: 0...old.utf8.count, using: &generator), in: old)
      state.follow(text, from: old)
      for offset in [state.cursor, state.anchor] {
        #expect((0...text.utf8.count).contains(offset))
        #expect(text.index(atUTF8: offset).samePosition(in: text) != nil)
      }
    }
  }
}
