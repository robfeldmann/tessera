import TesseraCore
import TesseraTerminalInput

/// A key of an editable field and what it does to the text.
package struct TextEditBinding: Equatable, Sendable {
  /// The key.
  package var key: KeyPattern
  /// What the key does, as the key legend shows it.
  package var label: String
  /// What the key does to the text.
  package var command: TextEditCommand
  /// Whether the key legend lists the key. It lists what a reader could not guess: that Enter
  /// submits, not that an arrow moves the caret.
  package var isListed: Bool

  /// Creates a binding of `key` to `command`.
  package init(
    _ key: KeyPattern, label: String, command: TextEditCommand, isListed: Bool = false
  ) {
    self.key = key
    self.label = label
    self.command = command
    self.isListed = isListed
  }
}

/// The keys of every editable field: the one table that says which key is which edit.
///
/// A key the table does not hold, and that types no character, is not the field's: Tab,
/// Escape, and the application's own chords go to whatever holds the field. So do Up and Down
/// in a field of one row, and Enter where the rules give it nothing to do.
package enum TextEditKeys {
  private static let deletionBindings: [TextEditBinding] = [
    TextEditBinding(
      KeyPattern(.backspace), label: "delete back", command: .delete(.characterBack)),
    TextEditBinding(
      KeyPattern(.backspace, modifiers: .shift), label: "delete back",
      command: .delete(.characterBack)),
    TextEditBinding(
      KeyPattern(.delete), label: "delete forward", command: .delete(.characterForward)),
    TextEditBinding(
      KeyPattern(.backspace, modifiers: .alt), label: "delete word back",
      command: .delete(.wordBack)),
    TextEditBinding(
      KeyPattern(.backspace, modifiers: .control), label: "delete word back",
      command: .delete(.wordBack)),
    TextEditBinding(
      KeyPattern(.character("w"), modifiers: .control), label: "delete word back",
      command: .delete(.wordBack)),
    TextEditBinding(
      KeyPattern(.delete, modifiers: .alt), label: "delete word forward",
      command: .delete(.wordForward)),
    TextEditBinding(
      KeyPattern(.delete, modifiers: .control), label: "delete word forward",
      command: .delete(.wordForward)),
    TextEditBinding(
      KeyPattern(.character("d"), modifiers: .alt), label: "delete word forward",
      command: .delete(.wordForward)),
    TextEditBinding(
      KeyPattern(.character("u"), modifiers: .control), label: "delete to line start",
      command: .delete(.lineStart)),
    TextEditBinding(
      KeyPattern(.character("k"), modifiers: .control), label: "delete to line end",
      command: .delete(.lineEnd)),
  ]

  /// The keys of a field with `rules`, no key twice.
  package static func bindings(for rules: TextEditRules) -> [TextEditBinding] {
    enterBindings(for: rules) + movementBindings(for: rules) + deletionBindings
  }

  /// The command `key` gives a field with `rules`: that of its binding, or the insertion of
  /// the character it types. `nil` when the key is not the field's, or is released.
  package static func command(for key: Key, rules: TextEditRules) -> TextEditCommand? {
    if let binding = bindings(for: rules).first(where: { $0.key.matches(key) }) {
      return binding.command
    }
    let typing: Modifiers = [.capsLock, .numLock, .shift]
    guard key.kind != .release, key.modifiers.subtracting(typing).isEmpty,
      case .character(let character) = key.code
    else {
      return nil
    }
    if let text = key.associatedText, !text.isEmpty {
      return .insert(text)
    }
    if key.modifiers.contains(.shift), case .character(let shifted) = key.shiftedCode {
      return .insert(String(shifted))
    }
    return .insert(String(character))
  }

  private static func enterBindings(for rules: TextEditRules) -> [TextEditBinding] {
    let lineBreak = TextEditCommand.insert("\n")
    switch rules.enter {
    case .bubbles:
      return []
    case .insertsLineBreak:
      return rules.lines == .single
        ? []
        : [TextEditBinding(KeyPattern(.enter), label: "new line", command: lineBreak)]
    case .submits:
      let submit = TextEditBinding(
        KeyPattern(.enter), label: "submit", command: .submit, isListed: true)
      guard rules.lines != .single else {
        return [submit]
      }
      // A terminal without the kitty keyboard protocol sends Shift-Enter as Enter, so the
      // legend names the chord every terminal sends.
      return [
        submit,
        TextEditBinding(
          KeyPattern(.enter, modifiers: .alt), label: "new line", command: lineBreak,
          isListed: true),
        TextEditBinding(
          KeyPattern(.enter, modifiers: .shift), label: "new line", command: lineBreak),
      ]
    }
  }

  private static func movementBindings(for rules: TextEditRules) -> [TextEditBinding] {
    var movements:
      [(code: KeyCode, modifiers: Modifiers, label: String, to: TextEditMovement)] =
        [
          (.left, [], "back", .characterBack),
          (.right, [], "forward", .characterForward),
          (.left, .alt, "word back", .wordBack),
          (.left, .control, "word back", .wordBack),
          (.right, .alt, "word forward", .wordForward),
          (.right, .control, "word forward", .wordForward),
          (.home, [], "row start", .rowStart),
          (.end, [], "row end", .rowEnd),
          (.home, .control, "text start", .textStart),
          (.end, .control, "text end", .textEnd),
        ]
    if rules.lines != .single {
      movements.append((.up, [], "up", .rowUp))
      movements.append((.down, [], "down", .rowDown))
    }
    let letters:
      [(letter: Character, modifiers: Modifiers, label: String, to: TextEditMovement)] =
        [
          ("a", .control, "line start", .lineStart),
          ("e", .control, "line end", .lineEnd),
          ("b", .alt, "word back", .wordBack),
          ("f", .alt, "word forward", .wordForward),
        ]
    return movements.flatMap { code, modifiers, label, movement in
      [
        TextEditBinding(
          KeyPattern(code, modifiers: modifiers), label: label,
          command: .move(movement, extending: false)),
        TextEditBinding(
          KeyPattern(code, modifiers: modifiers.union(.shift)), label: "select \(label)",
          command: .move(movement, extending: true)),
      ]
    }
      + letters.map { letter, modifiers, label, movement in
        TextEditBinding(
          KeyPattern(.character(letter), modifiers: modifiers), label: label,
          command: .move(movement, extending: false))
      }
  }
}
