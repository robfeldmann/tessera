import TesseraCore
import TesseraTerminalInput

extension KeyPattern {
  /// The key a chord of key ids names, such as `["cmd", "enter"]` or `["r"]`: the modifiers
  /// first, the key last. `nil` when the chord is empty or its key is not one that is
  /// named or a single character.
  init?(chord: [String]) {
    guard let last = chord.last else {
      return nil
    }
    var modifiers: Modifiers = []
    for id in chord.dropLast() {
      guard let modifier = Self.modifier(id) else {
        return nil
      }
      modifiers.insert(modifier)
    }
    guard var code = Self.code(last) else {
      return nil
    }
    // A chord that names Shift and a letter is the capital the terminal sends, when the
    // capital is one character. A capital says Shift already, and a character key is
    // matched without regard to Shift, so the pattern carries no Shift for it: `"R"`,
    // `["shift", "r"]` and `["shift", "R"]` are one key.
    if case .character(let character) = code, character.isLetter {
      if modifiers.contains(.shift) {
        let capital = character.uppercased()
        if capital.count == 1, let single = capital.first {
          code = .character(single)
        }
      }
      if case .character(let letter) = code, letter.isUppercase {
        modifiers.remove(.shift)
      }
    }
    self.init(code, modifiers: modifiers)
  }

  private static func modifier(_ id: String) -> Modifiers? {
    switch id.lowercased() {
    case "ctrl", "control", "⌃": .control
    case "alt", "option", "opt", "⌥": .alt
    case "shift", "⇧": .shift
    case "cmd", "command", "meta", "super", "win", "⌘": .super
    default: nil
    }
  }

  private static func code(_ id: String) -> KeyCode? {
    switch id.lowercased() {
    case "enter", "return", "⏎": return .enter
    case "esc", "escape": return .escape
    case "tab", "⇥": return .tab
    case "space": return .character(" ")
    case "backspace", "⌫": return .backspace
    case "delete", "del", "⌦": return .delete
    case "up", "↑": return .up
    case "down", "↓": return .down
    case "left", "←": return .left
    case "right", "→": return .right
    case "home", "↖": return .home
    case "end", "↘": return .end
    case "pageup", "⇞": return .pageUp
    case "pagedown", "⇟": return .pageDown
    default: break
    }
    let lowered = id.lowercased()
    if lowered.count > 1, lowered.first == "f", let number = Int(lowered.dropFirst()) {
      return .function(number)
    }
    return id.count == 1 ? .character(Character(id)) : nil
  }
}

extension KeyGlyph {
  /// Whether `chord` is a capital letter written without Shift: a capital reads as Shift
  /// held, so a keycap draws the Shift and the letter in lower case, and the key binds the
  /// capital.
  static func impliesShift(_ chord: [String]) -> Bool {
    guard let id = chord.last, id.count == 1, id.uppercased() == id,
      id.lowercased() != id
    else {
      return false
    }
    return !chord.dropLast().contains { label($0, in: .ascii) == "shift" }
  }

  /// The keys of `chord` as a keycap shows them in `charset`, one string each: a one-letter
  /// key in lower case, as typed, and the Shift a capital stands for before it.
  static func keycapLabels(_ chord: [String], in charset: Charset) -> [String] {
    var labels = chord.map { id -> String in
      if id.count == 1, !isNamed(id) {
        return id.lowercased()
      }
      return label(id, in: charset)
    }
    if impliesShift(chord) {
      labels.insert(label("shift", in: charset), at: labels.count - 1)
    }
    return labels
  }
}
