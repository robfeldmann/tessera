import Tessera

/// The enhancements of the kitty keyboard protocol a program asked for, which decide how a
/// key reaches it. With none, keys are sent as every terminal sends them.
struct KeyboardFlags: OptionSet, Hashable, Sendable {
  /// Escape and the keys with Alt or Control held are sent as escape codes.
  static let disambiguate = Self(rawValue: 1)
  /// Every key is sent as an escape code, text and Return among them.
  static let reportsAllKeys = Self(rawValue: 8)
  /// The text a key types comes with its escape code.
  static let reportsText = Self(rawValue: 16)

  let rawValue: Int
}

/// Turns a key or a paste the host was sent into the bytes a terminal sends a program.
///
/// Presses and repeats are sent, both as presses, and releases are not, also to a program
/// that asked for them.
enum InputEncoder {
  /// Shift, Alt, Control and Super, the modifiers a key's parameter carries.
  private static let sentModifiers: Modifiers = [.shift, .alt, .control, .super]

  /// The bytes of `key` for a program that asked for `flags`; none for a release, and for a
  /// key the encoding in force has no form for.
  static func bytes(for key: Key, flags: KeyboardFlags) -> [UInt8] {
    guard key.kind != .release else {
      return []
    }
    let modifiers = key.modifiers.intersection(sentModifiers)
    switch key.code {
    case .up: return letterKey("A", modifiers)
    case .down: return letterKey("B", modifiers)
    case .right: return letterKey("C", modifiers)
    case .left: return letterKey("D", modifiers)
    case .home: return letterKey("H", modifiers)
    case .end: return letterKey("F", modifiers)
    case .insert: return numberKey(2, modifiers)
    case .delete: return numberKey(3, modifiers)
    case .pageUp: return numberKey(5, modifiers)
    case .pageDown: return numberKey(6, modifiers)
    case .function(let number): return functionKey(number, modifiers)
    case .escape:
      return flags.isDisjoint(with: [.disambiguate, .reportsAllKeys])
        ? altPrefixed([0x1B], modifiers) : escapeCode(27, modifiers)
    case .enter: return controlKey(13, legacy: [0x0D], modifiers, flags)
    case .backspace:
      return controlKey(
        127, legacy: [modifiers.contains(.control) ? 0x08 : 0x7F], modifiers, flags)
    case .tab:
      let legacy = modifiers.contains(.shift) ? Array("\u{1B}[Z".utf8) : [0x09]
      return controlKey(9, legacy: legacy, modifiers, flags)
    case .character(let character): return textKey(character, of: key, modifiers, flags)
    default: return []
    }
  }

  /// The bytes of pasting `text`: between the paste markers when `bracketed`, without any
  /// end marker the text holds, and otherwise as typed, each line break a Return.
  static func paste(_ text: String, bracketed: Bool) -> [UInt8] {
    if bracketed {
      let end = Array("\u{1B}[201~".utf8)
      var bytes = Array("\u{1B}[200~".utf8)
      for byte in text.utf8 {
        bytes.append(byte)
        // Looked for in what is kept, since taking one out can join the halves of another.
        if byte == end.last, bytes.suffix(end.count) == end[...] {
          bytes.removeLast(end.count)
        }
      }
      return bytes + end
    }
    return Array(text.replacing("\r\n", with: "\r").replacing("\n", with: "\r").utf8)
  }

  /// The parameter `modifiers` are sent as: 1 and the sum of their bits.
  private static func parameter(_ modifiers: Modifiers) -> Int {
    1 + (modifiers.contains(.shift) ? 1 : 0) + (modifiers.contains(.alt) ? 2 : 0)
      + (modifiers.contains(.control) ? 4 : 0) + (modifiers.contains(.super) ? 8 : 0)
  }

  /// `CSI A`, or `CSI 1 ; m A` with a modifier.
  private static func letterKey(_ letter: String, _ modifiers: Modifiers) -> [UInt8] {
    let held = modifiers.isEmpty ? "" : "1;\(parameter(modifiers))"
    return Array("\u{1B}[\(held)\(letter)".utf8)
  }

  /// `CSI n ~`, or `CSI n ; m ~` with a modifier.
  private static func numberKey(_ number: Int, _ modifiers: Modifiers) -> [UInt8] {
    let held = modifiers.isEmpty ? "" : ";\(parameter(modifiers))"
    return Array("\u{1B}[\(number)\(held)~".utf8)
  }

  private static func functionKey(_ number: Int, _ modifiers: Modifiers) -> [UInt8] {
    let letters = ["P", "Q", "R", "S"]
    let numbers = [15, 17, 18, 19, 20, 21, 23, 24]
    switch number {
    case 1...4 where modifiers.isEmpty: return Array("\u{1B}O\(letters[number - 1])".utf8)
    case 3: return numberKey(13, modifiers)
    case 1...4: return letterKey(letters[number - 1], modifiers)
    case 5...12: return numberKey(numbers[number - 5], modifiers)
    default: return []
    }
  }

  /// `CSI code u`, with the modifiers held and the text typed when there are any.
  private static func escapeCode(
    _ code: UInt32, _ modifiers: Modifiers, text: String? = nil
  ) -> [UInt8] {
    var fields = "\(code)"
    if !modifiers.isEmpty { fields += ";\(parameter(modifiers))" }
    if let text {
      let scalars = text.unicodeScalars.map { "\($0.value)" }.joined(separator: ":")
      fields += (modifiers.isEmpty ? ";" : "") + ";" + scalars
    }
    return Array("\u{1B}[\(fields)u".utf8)
  }

  /// Return, Tab or Backspace, which stay the bytes they always were until a modifier is
  /// held under the kitty protocol or every key is asked for.
  private static func controlKey(
    _ code: UInt32, legacy: [UInt8], _ modifiers: Modifiers, _ flags: KeyboardFlags
  ) -> [UInt8] {
    if flags.contains(.reportsAllKeys)
      || flags.contains(.disambiguate) && !modifiers.isEmpty
    {
      return escapeCode(code, modifiers)
    }
    return altPrefixed(legacy, modifiers)
  }

  private static func textKey(
    _ character: Character, of key: Key, _ modifiers: Modifiers, _ flags: KeyboardFlags
  ) -> [UInt8] {
    let text = typedText(character, of: key, modifiers)
    let isCommand = !modifiers.isDisjoint(with: [.alt, .control, .super])
    if flags.contains(.reportsAllKeys) || flags.contains(.disambiguate) && isCommand {
      guard let code = String(character).lowercased().unicodeScalars.first?.value else {
        return []
      }
      let sendsText = flags.isSuperset(of: [.reportsAllKeys, .reportsText]) && !isCommand
      return escapeCode(code, modifiers, text: sendsText ? text : nil)
    }
    guard modifiers.contains(.control) else {
      return altPrefixed(Array(text.utf8), modifiers)
    }
    switch character.asciiValue {
    case let byte? where (0x40...0x7E).contains(byte):
      return altPrefixed([byte & 0x1F], modifiers)
    case 0x20: return altPrefixed([0], modifiers)
    case UInt8(ascii: "?"): return altPrefixed([0x7F], modifiers)
    case UInt8(ascii: "/"), UInt8(ascii: "-"): return altPrefixed([0x1F], modifiers)
    default: return []
    }
  }

  /// What `key` types: a terminal that names a key by its unshifted character says apart
  /// what Shift makes of it.
  private static func typedText(
    _ character: Character, of key: Key, _ modifiers: Modifiers
  ) -> String {
    if let text = key.associatedText, !text.isEmpty {
      return text
    }
    guard modifiers.contains(.shift) else {
      return String(character)
    }
    if case .character(let shifted)? = key.shiftedCode {
      return String(shifted)
    }
    return String(character).uppercased()
  }

  private static func altPrefixed(_ bytes: [UInt8], _ modifiers: Modifiers) -> [UInt8] {
    modifiers.contains(.alt) ? [0x1B] + bytes : bytes
  }
}
