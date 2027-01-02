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
  /// The marker that ends a bracketed paste.
  package static let pasteEnd: [UInt8] = Array("\u{1B}[201~".utf8)

  /// Longer than any way to write the key: a longer control sequence is not collected.
  private static let sequenceCap = 64

  /// Whether an unfinished paste needs further empty chunks to count as over.
  package var isCountingIdleChunks: Bool {
    if case .paste = state {
      return true
    }
    return false
  }

  private var state = State.ground

  /// Whether a paste started whose end marker has not been read, so the parser is still in
  /// it, even once the scanner has stopped waiting for the marker.
  private var isPasteOpen = false
  private var pasteStall = PasteStall()
  /// The bytes of the control sequence under way.
  private var sequence: [UInt8] = []

  package init() {}

  /// Whether `sequence` is Ctrl-`\` going down, or a key that stands for it as
  /// ``Key/standard`` says: on a layout with a letter of another script in that place.
  private static func isQuitKey(_ sequence: [UInt8]) -> Bool {
    var parser = InputParser()
    guard case .key(let reported)? = parser.feed(contentsOf: sequence).first else {
      return false
    }
    let key = reported.standard
    return key.code == .character("\\")
      && key.modifiers.subtracting([.capsLock, .numLock]) == .control
      && key.kind != .release
  }

  /// Ends the paste under way, for input whose end will not come. Returns whether one was,
  /// in which case the reader of these bytes needs ``pasteEnd`` to leave it too.
  package mutating func endPaste() -> Bool {
    defer {
      isPasteOpen = false
      if case .paste = state {
        state = .ground
      }
    }
    return isPasteOpen
  }

  /// Whether `chunk`, the next bytes read, completes a press or a repeat of Ctrl-`\`. An
  /// empty chunk says that the input has been idle.
  package mutating func scan(_ chunk: [UInt8]) -> Bool {
    if chunk.isEmpty {
      if !isPasteOpen {
        // The parser takes an ESC that nothing followed for the Escape key.
        if case .escape = state {
          state = .ground
        }
      } else if pasteStall.idle() != nil {
        // The parser gives the paste up here too.
        isPasteOpen = false
        state = .ground
      } else if pasteStall.isQuiet, case .paste(let matched) = state {
        // The key must work although the paste may never end.
        leavePaste(matched: matched)
      }
      return false
    }
    if isPasteOpen {
      pasteStall.receive(contentsOf: chunk)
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
            // Within a paste that stalled, the marker is part of it.
            if !isPasteOpen {
              pasteStall = PasteStall()
            }
            state = .paste(matched: 0)
            isPasteOpen = true
          } else {
            state = .ground
            if sequence == Self.pasteEnd {
              isPasteOpen = false
            }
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
          isPasteOpen = false
        } else {
          state = .paste(matched: matched + 1)
        }
      }
    }
    return found
  }

  /// Stops skipping to the end of the paste, keeping what was read of its end marker, so
  /// that the rest of the marker still ends it.
  private mutating func leavePaste(matched: Int) {
    switch matched {
    case 0:
      state = .ground
    case 1:
      state = .escape
    default:
      sequence = Array(Self.pasteEnd.prefix(matched))
      state = .controlSequence
    }
  }
}
