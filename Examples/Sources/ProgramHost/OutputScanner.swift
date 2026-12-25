/// Reads the bytes a program writes that are not TSP, for the few a host has to act on.
///
/// The host is not a terminal emulator: it keeps no cells and no cursor. The scanner finds
/// the two requests a program waits for an answer to (its device attributes and its kitty
/// keyboard flags), the modes that decide how keys and pastes reach the program, a switch of
/// the screen and a reset. It gives the text between them, for the log. Every other control
/// character and sequence is dropped, whole, however the program's writes cut it.
struct OutputScanner {
  /// What the scanner found, in the order the program wrote it.
  enum Found: Equatable {
    /// The program asked for the primary device attributes (`CSI c`).
    case deviceAttributesRequest
    /// The program asked for its kitty keyboard flags (`CSI ? u`), which are these.
    case keyboardFlagsRequest(KeyboardFlags)
    /// The program reset the terminal (`ESC c`).
    case reset
    /// The program went to the alternate screen, or back.
    case screen(isAlternate: Bool)
    /// Text, with its newlines, carriage returns and tabs, in bytes of UTF-8 that may end
    /// inside a character.
    case text([UInt8])
  }

  private enum State {
    case ground
    /// After `ESC`.
    case escape
    /// After `ESC` and a byte from 0x20 to 0x2F.
    case escapeIntermediate
    /// After `ESC [`.
    case controlSequence
    /// Inside an OSC, DCS, APC, PM or SOS string.
    case string
    /// After an `ESC` inside a string, which `\` makes the string's end.
    case stringEscape
  }

  /// The longest run of parameters kept: a longer sequence is read to its end and ignored.
  private static let parameterLimit = 64
  /// How many flags a screen's stack holds; a push beyond drops the oldest.
  private static let stackLimit = 16

  /// Whether the program shows the alternate screen.
  private(set) var isAlternateScreen = false
  /// Whether the program turned bracketed paste on.
  private(set) var isBracketedPaste = false

  private var state = State.ground
  private var parameters: [UInt8] = []
  private var mainFlags: [KeyboardFlags] = []
  private var alternateFlags: [KeyboardFlags] = []

  /// The kitty keyboard flags in force: the last pushed on the shown screen, or none.
  var keyboardFlags: KeyboardFlags {
    (isAlternateScreen ? alternateFlags : mainFlags).last ?? []
  }

  /// Reads the next piece of the program's output.
  mutating func scan(_ bytes: [UInt8]) -> [Found] {
    var found: [Found] = []
    var text: [UInt8] = []
    for byte in bytes {
      if case .ground = state, byte != 0x1B {
        if byte >= 0x20 && byte != 0x7F || [0x09, 0x0A, 0x0D].contains(byte) {
          text.append(byte)
        }
        continue
      }
      guard let action = take(byte) else {
        continue
      }
      if !text.isEmpty {
        found.append(.text(text))
        text = []
      }
      found.append(action)
    }
    if !text.isEmpty {
      found.append(.text(text))
    }
    return found
  }

  /// Reads one byte of a sequence, giving what the sequence asks for once it is whole.
  private mutating func take(_ byte: UInt8) -> Found? {
    switch state {
    case .ground:
      state = .escape
    case .escape:
      return takeAfterEscape(byte)
    case .escapeIntermediate:
      if byte == 0x1B {
        state = .escape
      } else if !(0x20...0x2F).contains(byte) {
        state = .ground
      }
    case .controlSequence:
      switch byte {
      case 0x20...0x3F:
        // One past the limit marks the sequence as too long to act on.
        if parameters.count <= Self.parameterLimit { parameters.append(byte) }
      case 0x40...0x7E:
        state = .ground
        return parameters.count > Self.parameterLimit ? nil : act(on: byte)
      case 0x18, 0x1A:
        state = .ground
      case 0x1B:
        state = .escape
      default:
        break
      }
    case .string:
      if byte == 0x07 {
        state = .ground
      } else if byte == 0x1B {
        state = .stringEscape
      }
    case .stringEscape:
      if byte == UInt8(ascii: "\\") {
        state = .ground
      } else {
        return takeAfterEscape(byte)
      }
    }
    return nil
  }

  private mutating func takeAfterEscape(_ byte: UInt8) -> Found? {
    switch byte {
    case UInt8(ascii: "["):
      parameters = []
      state = .controlSequence
    case UInt8(ascii: "]"), UInt8(ascii: "P"), UInt8(ascii: "X"), UInt8(ascii: "^"),
      UInt8(ascii: "_"):
      state = .string
    case UInt8(ascii: "c"):
      self = Self()
      return .reset
    case 0x1B:
      state = .escape
    case 0x20...0x2F:
      state = .escapeIntermediate
    default:
      state = .ground
    }
    return nil
  }

  /// Acts on the whole control sequence of ``parameters`` and `final`.
  private mutating func act(on final: UInt8) -> Found? {
    let marker = parameters.first.flatMap { (0x3C...0x3F).contains($0) ? $0 : nil }
    let fields = parameters.dropFirst(marker == nil ? 0 : 1)
      .split(separator: UInt8(ascii: ";"), omittingEmptySubsequences: false)
      // swiftlint:disable:next optional_data_string_conversion
      .map { Int(String(decoding: $0, as: UTF8.self)) }
    switch (marker, final) {
    case (nil, UInt8(ascii: "c")) where parameters.isEmpty || fields == [0]:
      return .deviceAttributesRequest
    case (UInt8(ascii: "?"), UInt8(ascii: "h")), (UInt8(ascii: "?"), UInt8(ascii: "l")):
      let isOn = final == UInt8(ascii: "h")
      if fields.contains(2_004) { isBracketedPaste = isOn }
      guard fields.contains(1_049), isAlternateScreen != isOn else {
        return nil
      }
      isAlternateScreen = isOn
      return .screen(isAlternate: isOn)
    case (UInt8(ascii: "?"), UInt8(ascii: "u")):
      return .keyboardFlagsRequest(keyboardFlags)
    case (UInt8(ascii: ">"), UInt8(ascii: "u")):
      let flags = KeyboardFlags(rawValue: (fields.first ?? 0) ?? 0)
      editFlags { stack in
        stack.append(flags)
        if stack.count > Self.stackLimit { stack.removeFirst() }
      }
    case (UInt8(ascii: "<"), UInt8(ascii: "u")):
      let count = max((fields.first ?? 1) ?? 1, 1)
      editFlags { $0.removeLast(min(count, $0.count)) }
    case (UInt8(ascii: "="), UInt8(ascii: "u")):
      let flags = KeyboardFlags(rawValue: (fields.first ?? 0) ?? 0)
      let mode = fields.count > 1 ? fields[1] ?? 1 : 1
      editFlags { stack in
        let current = stack.popLast() ?? []
        stack.append(
          mode == 2
            ? current.union(flags) : mode == 3 ? current.subtracting(flags) : flags)
      }
    default:
      break
    }
    return nil
  }

  private mutating func editFlags(_ change: (inout [KeyboardFlags]) -> Void) {
    if isAlternateScreen { change(&alternateFlags) } else { change(&mainFlags) }
  }
}
