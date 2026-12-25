@_spi(Kinds) import TesseraCore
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

  /// ``label``, in `wording` for a key that is listed: one that submits or starts a line.
  func label(in wording: Wording) -> String {
    guard isListed else {
      return label
    }
    return switch command {
    case .insert("\n"): wording.legend.newLine
    case .submit: wording.legend.submit
    default: label
    }
  }
}

/// What a key that copies or cuts asks of a selection.
package enum TextEditClipboardKey: Equatable, Sendable {
  case copy
  case cut
  /// Ctrl-C, which copies, and with nothing selected is the program's.
  case interrupt
}

/// Which way a key goes through the edits a person made.
package enum TextEditHistoryKey: Equatable, Sendable {
  case redo
  case undo
}

/// The keys of every editable field: the one table that says which key is which edit.
///
/// A key the table does not hold, and that types no character, is not the field's: Tab,
/// Escape, and the application's own chords go to whatever holds the field. So do Up and Down
/// in a field of one row, and Enter where the rules give it nothing to do.
package enum TextEditKeys {
  /// The keys of a code, whose whole text is a few cells every key can reach.
  private static let codeBindings: [TextEditBinding] = [
    TextEditBinding(
      KeyPattern(.left), label: "back", command: .move(.characterBack, extending: false)),
    TextEditBinding(
      KeyPattern(.right), label: "forward",
      command: .move(.characterForward, extending: false)),
    TextEditBinding(
      KeyPattern(.home), label: "start", command: .move(.textStart, extending: false)),
    TextEditBinding(
      KeyPattern(.character("a"), modifiers: .control), label: "start",
      command: .move(.textStart, extending: false)),
    TextEditBinding(
      KeyPattern(.end), label: "end", command: .move(.textEnd, extending: false)),
    TextEditBinding(
      KeyPattern(.character("e"), modifiers: .control), label: "end",
      command: .move(.textEnd, extending: false)),
    TextEditBinding(
      KeyPattern(.backspace), label: "delete back", command: .delete(.characterBack)),
    TextEditBinding(
      KeyPattern(.delete), label: "delete", command: .delete(.characterForward)),
    TextEditBinding(
      KeyPattern(.backspace, modifiers: .alt), label: "delete to start",
      command: .delete(.textStart)),
    TextEditBinding(
      KeyPattern(.character("u"), modifiers: .control), label: "delete to start",
      command: .delete(.textStart)),
    TextEditBinding(
      KeyPattern(.character("w"), modifiers: .control), label: "delete to start",
      command: .delete(.textStart)),
    TextEditBinding(
      KeyPattern(.character("k"), modifiers: .control), label: "delete to end",
      command: .delete(.textEnd)),
  ]

  /// The keys of a text that delete.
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

  /// The keys that take an edit back or make it again, none of them listed. A terminal
  /// without the kitty keyboard protocol sends Ctrl-Shift-Z as Ctrl-Z, which pauses the
  /// program, so Ctrl-`_` undoes as well.
  package static let historyKeys: [(key: KeyPattern, does: TextEditHistoryKey)] = [
    (KeyPattern(.character("z"), modifiers: [.control, .shift]), .undo),
    (KeyPattern(.character("_"), modifiers: .control), .undo),
    (KeyPattern(.character("y"), modifiers: .control), .redo),
  ]

  /// Which way the key that is let go went through the edits, or `nil` when it is none of
  /// ``historyKeys``. Its modifiers do not count: they are often let go before it.
  package static func released(_ key: Key) -> TextEditHistoryKey? {
    guard key.kind == .release else {
      return nil
    }
    return historyKeys.first { pattern, _ in
      if pattern.code == .character("_") {
        // Without Shift a terminal names the key by its other character, which is `-` on
        // most layouts.
        return [key.code, key.shiftedCode].contains(pattern.code)
          || key.code == .character("-")
      }
      var chord = key
      chord.kind = .press
      chord.modifiers = pattern.modifiers
      return pattern.matches(chord.standard)
    }?.does
  }

  /// The keys of a field with `rules`, no key twice.
  package static func bindings(for rules: TextEditRules) -> [TextEditBinding] {
    rules.codeLength == nil
      ? enterBindings(for: rules) + movementBindings(for: rules) + deletionBindings
      : codeBindings
  }

  /// What `key` asks of a selection, or `nil` when it is none of the keys that copy or cut.
  /// They are those of macOS, of Linux and of Windows, and none of them is listed.
  package static func clipboard(for key: Key) -> TextEditClipboardKey? {
    guard key.kind != .release else {
      return nil
    }
    let modifiers = key.modifiers.subtracting([.capsLock, .numLock])
    switch key.code {
    case .character("c"):
      return modifiers == .control
        ? .interrupt
        : modifiers == .super || modifiers == [.control, .shift] ? .copy : nil
    case .character("w"):
      return modifiers == .alt ? .copy : nil
    case .character("x"):
      return modifiers == .control || modifiers == .super ? .cut : nil
    case .insert:
      return modifiers == .control ? .copy : nil
    case .delete:
      return modifiers == .shift ? .cut : nil
    default:
      return nil
    }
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
    var bindings: [TextEditBinding] = []
    switch rules.enter {
    case .bubbles:
      break
    case .insertsLineBreak where rules.lines == .single:
      break
    case .insertsLineBreak:
      bindings.append(
        TextEditBinding(KeyPattern(.enter), label: "new line", command: lineBreak))
    case .submits:
      bindings.append(
        TextEditBinding(
          KeyPattern(.enter), label: "submit", command: .submit, isListed: true))
    }
    guard rules.lines != .single else {
      return bindings
    }
    // A terminal without the kitty keyboard protocol sends Shift-Enter as Enter, so where
    // Enter submits the legend names the chord every terminal sends.
    return bindings + [
      TextEditBinding(
        KeyPattern(.character("j"), modifiers: .control), label: "new line",
        command: lineBreak, isListed: rules.enter == .submits),
      TextEditBinding(
        KeyPattern(.enter, modifiers: .alt), label: "new line", command: lineBreak),
      TextEditBinding(
        KeyPattern(.enter, modifiers: .shift), label: "new line", command: lineBreak),
    ]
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
    // The keys that only move, with no Shift of their own to select by.
    var plain:
      [(code: KeyCode, modifiers: Modifiers, label: String, to: TextEditMovement)] =
        [
          (.character("a"), .control, "row start", .rowStart),
          (.character("e"), .control, "row end", .rowEnd),
          (.character("b"), .alt, "word back", .wordBack),
          (.character("f"), .alt, "word forward", .wordForward),
        ]
    if rules.lines != .single {
      plain.append((.pageUp, [], "page up", .pageUp))
      plain.append((.pageDown, [], "page down", .pageDown))
    }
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
      + plain.map { code, modifiers, label, movement in
        TextEditBinding(
          KeyPattern(code, modifiers: modifiers), label: label,
          command: .move(movement, extending: false))
      }
  }
}
