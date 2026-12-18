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
    guard let code = Self.code(last) else {
      return nil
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
