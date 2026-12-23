/// Finds the Ctrl-`\` that a terminal with the Kitty keyboard protocol sends as a key.
///
/// In its legacy encoding a terminal sends the byte `0x1C`, which the terminal device turns
/// into `SIGQUIT` itself. Encoded as `CSI 92 ; 5 u` the key is bytes like any other, so
/// whoever reads them has to find it. This reads the sequences as ``InputParser`` does, so it
/// finds the key exactly where the parser reports it: never within a bracketed paste, and
/// across any split between reads. It only skips from one ESC to the next, so that a long
/// paste costs next to nothing.
package struct QuitKeyScanner: Sendable {
  private enum State {
    case ground
    case escape
    case controlSequence
    /// Within a bracketed paste, with this many bytes of its end marker read.
    case paste(matched: Int)
  }

  private static let pasteStart: [UInt8] = Array("\u{1B}[200~".utf8)
  private static let pasteEnd: [UInt8] = Array("\u{1B}[201~".utf8)
  /// Longer than any way to write the key: a longer control sequence is not collected.
  private static let sequenceCap = 64

  private var state = State.ground
  /// The bytes of the control sequence under way.
  private var sequence: [UInt8] = []

  package init() {}

  /// Whether `sequence` is Ctrl-`\` going down: by its own code or, on a layout that has
  /// another character there, by the code of the key in that place on a US layout.
  private static func isQuitKey(_ sequence: [UInt8]) -> Bool {
    var parser = InputParser()
    guard case .key(let key)? = parser.feed(contentsOf: sequence).first else {
      return false
    }
    let backslash = KeyCode.character("\\")
    return (key.code == backslash || key.baseLayoutCode == backslash)
      && key.modifiers.subtracting([.capsLock, .numLock]) == .control
      && key.kind != .release
  }

  /// Whether `chunk`, the next bytes read, completes a press or a repeat of Ctrl-`\`. An
  /// empty chunk says that the input has been idle.
  package mutating func scan(_ chunk: [UInt8]) -> Bool {
    if chunk.isEmpty {
      // The parser takes an ESC that nothing followed for the Escape key.
      if case .escape = state {
        state = .ground
      }
      return false
    }

    var found = false
    var index = 0
    while index < chunk.count {
      switch state {
      case .ground:
        guard let escape = chunk[index...].firstIndex(of: 0x1B) else {
          return found
        }
        index = escape + 1
        state = .escape

      case .escape:
        switch chunk[index] {
        case 0x5B:
          sequence.removeAll(keepingCapacity: true)
          sequence.append(0x1B)
          sequence.append(0x5B)
          state = .controlSequence
        case 0x1B:
          break
        default:
          state = .ground
        }
        index += 1

      case .controlSequence:
        let byte = chunk[index]
        index += 1
        switch byte {
        case 0x20...0x3F where sequence.count < Self.sequenceCap:
          sequence.append(byte)
        case 0x40...0x7E:
          sequence.append(byte)
          if sequence == Self.pasteStart {
            state = .paste(matched: 0)
          } else {
            state = .ground
            if byte == UInt8(ascii: "u"), Self.isQuitKey(sequence) {
              found = true
            }
          }
        case 0x1B:
          state = .escape
        default:
          state = .ground
        }

      case .paste(matched: 0):
        guard let escape = chunk[index...].firstIndex(of: 0x1B) else {
          return found
        }
        index = escape + 1
        state = .paste(matched: 1)

      case .paste(let matched):
        let byte = chunk[index]
        index += 1
        if byte != Self.pasteEnd[matched] {
          state = .paste(matched: byte == 0x1B ? 1 : 0)
        } else if matched + 1 == Self.pasteEnd.count {
          state = .ground
        } else {
          state = .paste(matched: matched + 1)
        }
      }
    }
    return found
  }

}
