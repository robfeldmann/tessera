import TesseraCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// Which key is which edit, for each kind of field.
@Suite(.timeLimit(.minutes(1)))
struct TextEditKeysTests {
  /// A key and the command it must give.
  private typealias Row = (code: KeyCode, modifiers: Modifiers, command: TextEditCommand)

  private static let input = TextEditRules(enter: .submits)
  private static let editor = TextEditRules(
    lines: .wrapped(columns: 20), enter: .insertsLineBreak)
  private static let composer = TextEditRules(
    lines: .wrapped(columns: 20), enter: .submits)
  private static let oneTimeCodeField = TextEditRules(codeLength: 6)

  private static let allRules =
    [TextEditLines.single, .multiple, .wrapped(columns: 20)].flatMap { lines in
      [TextEditRules.Enter.bubbles, .insertsLineBreak, .submits].map { enter in
        TextEditRules(lines: lines, enter: enter)
      }
    } + [oneTimeCodeField]

  /// The keys a text of any number of rows has.
  private static let shared: [Row] = [
    (.backspace, [], .delete(.characterBack)),
    (.backspace, .shift, .delete(.characterBack)),
    (.delete, [], .delete(.characterForward)),
    (.character("w"), .control, .delete(.wordBack)),
    (.backspace, .alt, .delete(.wordBack)),
    (.backspace, .control, .delete(.wordBack)),
    (.character("d"), .alt, .delete(.wordForward)),
    (.delete, .alt, .delete(.wordForward)),
    (.delete, .control, .delete(.wordForward)),
    (.character("u"), .control, .delete(.lineStart)),
    (.character("k"), .control, .delete(.lineEnd)),
    (.left, [], .move(.characterBack, extending: false)),
    (.right, [], .move(.characterForward, extending: false)),
    (.left, .shift, .move(.characterBack, extending: true)),
    (.right, .shift, .move(.characterForward, extending: true)),
    (.left, .alt, .move(.wordBack, extending: false)),
    (.left, .control, .move(.wordBack, extending: false)),
    (.character("b"), .alt, .move(.wordBack, extending: false)),
    (.right, .alt, .move(.wordForward, extending: false)),
    (.right, .control, .move(.wordForward, extending: false)),
    (.character("f"), .alt, .move(.wordForward, extending: false)),
    (.left, [.alt, .shift], .move(.wordBack, extending: true)),
    (.left, [.control, .shift], .move(.wordBack, extending: true)),
    (.right, [.alt, .shift], .move(.wordForward, extending: true)),
    (.right, [.control, .shift], .move(.wordForward, extending: true)),
    (.home, [], .move(.rowStart, extending: false)),
    (.end, [], .move(.rowEnd, extending: false)),
    (.character("a"), .control, .move(.rowStart, extending: false)),
    (.character("e"), .control, .move(.rowEnd, extending: false)),
    (.home, .shift, .move(.rowStart, extending: true)),
    (.end, .shift, .move(.rowEnd, extending: true)),
    (.home, .control, .move(.textStart, extending: false)),
    (.end, .control, .move(.textEnd, extending: false)),
    (.home, [.control, .shift], .move(.textStart, extending: true)),
    (.end, [.control, .shift], .move(.textEnd, extending: true)),
  ]

  /// The keys a text of several rows has besides.
  private static let several: [Row] = [
    (.enter, .shift, .insert("\n")),
    (.enter, .alt, .insert("\n")),
    (.character("j"), .control, .insert("\n")),
    (.up, [], .move(.rowUp, extending: false)),
    (.down, [], .move(.rowDown, extending: false)),
    (.up, .shift, .move(.rowUp, extending: true)),
    (.down, .shift, .move(.rowDown, extending: true)),
    (.pageUp, [], .move(.pageUp, extending: false)),
    (.pageDown, [], .move(.pageDown, extending: false)),
  ]

  private static func command(
    _ code: KeyCode, _ modifiers: Modifiers = [], rules: TextEditRules = TextEditRules()
  ) -> TextEditCommand? {
    TextEditKeys.command(for: Key(code: code, modifiers: modifiers), rules: rules)
  }

  /// Expects `rows` to be every key of a field with `rules`, each with its command.
  private static func expect(
    _ rows: [Row], from rules: TextEditRules,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    for row in rows {
      #expect(
        command(row.code, row.modifiers, rules: rules) == row.command,
        "\(row.modifiers) \(row.code)", sourceLocation: sourceLocation)
    }
    let keys = rows.map { KeyPattern($0.code, modifiers: $0.modifiers) }
    let others = TextEditKeys.bindings(for: rules).map(\.key).filter {
      !keys.contains($0)
    }
    #expect(others.isEmpty, sourceLocation: sourceLocation)
  }

  // MARK: The table of each field

  @Test
  func `an input's keys`() {
    Self.expect(Self.shared + [(.enter, [], .submit)], from: Self.input)
    for code in [KeyCode.up, .down, .pageUp, .pageDown] {
      #expect(Self.command(code, rules: Self.input) == nil, "\(code)")
    }
    #expect(Self.command(.character("j"), .control, rules: Self.input) == nil)
  }

  @Test
  func `an editor's keys`() {
    Self.expect(
      Self.shared + Self.several + [(.enter, [], .insert("\n"))], from: Self.editor)
    Self.expect(Self.shared + Self.several + [(.enter, [], .submit)], from: Self.composer)
  }

  @Test
  func `a code's keys`() {
    Self.expect(
      [
        (.backspace, [], .delete(.characterBack)),
        (.delete, [], .delete(.characterForward)),
        (.character("u"), .control, .delete(.textStart)),
        (.character("w"), .control, .delete(.textStart)),
        (.backspace, .alt, .delete(.textStart)),
        (.character("k"), .control, .delete(.textEnd)),
        (.left, [], .move(.characterBack, extending: false)),
        (.right, [], .move(.characterForward, extending: false)),
        (.home, [], .move(.textStart, extending: false)),
        (.character("a"), .control, .move(.textStart, extending: false)),
        (.end, [], .move(.textEnd, extending: false)),
        (.character("e"), .control, .move(.textEnd, extending: false)),
      ], from: Self.oneTimeCodeField)
    #expect(Self.command(.character("7"), rules: Self.oneTimeCodeField) == .insert("7"))
    #expect(Self.command(.enter, rules: Self.oneTimeCodeField) == nil)
    #expect(Self.command(.left, .shift, rules: Self.oneTimeCodeField) == nil)
    #expect(Self.command(.left, .alt, rules: Self.oneTimeCodeField) == nil)
  }

  // MARK: From what the terminal sends

  @Test(
    arguments: [
      // Each as a terminal without the kitty keyboard protocol sends it.
      ([0x01], .move(.rowStart, extending: false)),
      ([0x05], .move(.rowEnd, extending: false)),
      ([0x0B], .delete(.lineEnd)),
      ([0x15], .delete(.lineStart)),
      ([0x17], .delete(.wordBack)),
      ([0x7F], .delete(.characterBack)),
      ([0x0A], .insert("\n")),
      ([0x0D], .submit),
      ([0x1B, 0x0D], .insert("\n")),
      ([0x1B, 0x7F], .delete(.wordBack)),
      (Array("\u{1B}b".utf8), .move(.wordBack, extending: false)),
      (Array("\u{1B}d".utf8), .delete(.wordForward)),
      (Array("\u{1B}[H".utf8), .move(.rowStart, extending: false)),
      (Array("\u{1B}[1;2D".utf8), .move(.characterBack, extending: true)),
      (Array("\u{1B}[1;5F".utf8), .move(.textEnd, extending: false)),
      (Array("\u{1B}[3~".utf8), .delete(.characterForward)),
      (Array("\u{1B}[5~".utf8), .move(.pageUp, extending: false)),
      (Array("\u{1B}[6~".utf8), .move(.pageDown, extending: false)),
      (Array("A".utf8), .insert("A")),
      (Array("好".utf8), .insert("好")),
      // As one with the protocol sends them.
      (Array("\u{1B}[97;5u".utf8), .move(.rowStart, extending: false)),
      (Array("\u{1B}[13;2u".utf8), .insert("\n")),
      (Array("\u{1B}[106;5u".utf8), .insert("\n")),
    ] as [([UInt8], TextEditCommand)])
  func `the bytes of a key reach its command`(bytes: [UInt8], command: TextEditCommand) {
    var parser = InputParser()
    let commands = (parser.feed(contentsOf: bytes) + parser.flush()).map { event in
      guard case .key(let key) = event else {
        return TextEditCommand?.none
      }
      return TextEditKeys.command(for: key, rules: Self.composer)
    }
    #expect(commands == [command])
  }

  // MARK: Every field

  @Test(arguments: allRules)
  func `no key is in the table twice`(rules: TextEditRules) {
    let keys = TextEditKeys.bindings(for: rules).map(\.key)
    for (index, key) in keys.enumerated() {
      #expect(!keys[(index + 1)...].contains(key), "\(key)")
    }
  }

  @Test(arguments: allRules)
  func `tab and escape and unlisted chords are not the field's`(rules: TextEditRules) {
    #expect(Self.command(.tab, rules: rules) == nil)
    #expect(Self.command(.tab, .shift, rules: rules) == nil)
    #expect(Self.command(.escape, rules: rules) == nil)
    #expect(Self.command(.character("s"), .control, rules: rules) == nil)
    #expect(Self.command(.function(1), rules: rules) == nil)
  }

  @Test
  func `enter the rules give nothing to do is not the field's`() {
    for (enter, lines) in [
      (TextEditRules.Enter.bubbles, TextEditLines.single), (.bubbles, .multiple),
      (.insertsLineBreak, .single),
    ] {
      let rules = TextEditRules(lines: lines, enter: enter)
      #expect(Self.command(.enter, rules: rules) == nil, "\(rules)")
    }
  }

  @Test
  func `a character key types what it prints and nothing on release`() {
    #expect(Self.command(.character("é")) == .insert("é"))
    #expect(Self.command(.character(" "), .numLock) == .insert(" "))
    let shifted = Key(
      code: .character("1"), modifiers: .shift, shiftedCode: .character("!"))
    #expect(TextEditKeys.command(for: shifted, rules: TextEditRules()) == .insert("!"))
    let composed = Key(code: .character("e"), associatedText: "é")
    #expect(TextEditKeys.command(for: composed, rules: TextEditRules()) == .insert("é"))
    let released = Key(code: .character("a"), kind: .release)
    #expect(TextEditKeys.command(for: released, rules: TextEditRules()) == nil)
  }

  @Test
  func `the legend lists only the keys a reader could not guess`() {
    let listed = TextEditKeys.bindings(for: Self.composer).filter(\.isListed)
    #expect(listed.map(\.label) == ["submit", "new line"])
    // The one chord for a line break that every terminal sends.
    #expect(
      listed.map(\.key)
        == [KeyPattern(.enter), KeyPattern(.character("j"), modifiers: .control)])
    let editorKeys = TextEditKeys.bindings(for: Self.editor).filter(\.isListed)
    #expect(editorKeys.isEmpty)
  }
}
