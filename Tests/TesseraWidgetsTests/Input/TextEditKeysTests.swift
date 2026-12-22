import TesseraCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// Which key is which edit, for each kind of field.
@Suite(.timeLimit(.minutes(1)))
struct TextEditKeysTests {
  private static let allRules: [TextEditRules] = [
    .single, .multiple, .wrapped(columns: 20),
  ].flatMap { (lines: TextEditLines) in
    [.bubbles, .insertsLineBreak, .submits].map { (enter: TextEditRules.Enter) in
      TextEditRules(lines: lines, enter: enter)
    }
  }

  private static func command(
    _ code: KeyCode, _ modifiers: Modifiers = [], rules: TextEditRules = TextEditRules()
  ) -> TextEditCommand? {
    TextEditKeys.command(for: Key(code: code, modifiers: modifiers), rules: rules)
  }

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
  func `enter does what the rules say, and breaks no line in a field of one row`() {
    func enter(
      _ enter: TextEditRules.Enter, _ lines: TextEditLines, _ modifiers: Modifiers = []
    ) -> TextEditCommand? {
      Self.command(.enter, modifiers, rules: TextEditRules(lines: lines, enter: enter))
    }
    #expect(enter(.bubbles, .single) == nil)
    #expect(enter(.bubbles, .multiple) == nil)
    #expect(enter(.submits, .single) == .submit)
    #expect(enter(.submits, .single, .alt) == nil)
    #expect(enter(.submits, .multiple) == .submit)
    #expect(enter(.submits, .multiple, .alt) == .insert("\n"))
    #expect(enter(.submits, .multiple, .shift) == .insert("\n"))
    #expect(enter(.insertsLineBreak, .multiple) == .insert("\n"))
    #expect(enter(.insertsLineBreak, .single) == nil)
  }

  @Test
  func `arrows move by rows only where there are several`() {
    #expect(Self.command(.up) == nil)
    #expect(Self.command(.down) == nil)
    let several = TextEditRules(lines: .multiple)
    #expect(Self.command(.up, rules: several) == .move(.rowUp, extending: false))
    #expect(
      Self.command(.down, .shift, rules: several) == .move(.rowDown, extending: true))
    #expect(Self.command(.left, [.alt, .shift]) == .move(.wordBack, extending: true))
  }

  @Test
  func `a character key types what it prints and nothing on release`() {
    #expect(Self.command(.character("é")) == .insert("é"))
    #expect(Self.command(.character(" "), .numLock) == .insert(" "))
    let shifted = Key(
      code: .character("1"), modifiers: .shift, shiftedCode: .character("!"))
    #expect(TextEditKeys.command(for: shifted, rules: TextEditRules()) == .insert("!"))
    let released = Key(code: .character("a"), kind: .release)
    #expect(TextEditKeys.command(for: released, rules: TextEditRules()) == nil)
  }

  @Test
  func `the legend lists only the keys a reader could not guess`() {
    let listed = TextEditKeys.bindings(
      for: TextEditRules(lines: .multiple, enter: .submits)
    )
    .filter(\.isListed)
    #expect(listed.map(\.label) == ["submit", "new line"])
    #expect(
      listed.map(\.key) == [KeyPattern(.enter), KeyPattern(.enter, modifiers: .alt)])
  }
}
