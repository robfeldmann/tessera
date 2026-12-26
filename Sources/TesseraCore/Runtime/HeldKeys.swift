import TesseraTerminalInput

/// The keys that are down, as far as the terminal says, and who was given each, so
/// that the release of a key goes where its press went.
///
/// A terminal that reports no releases leaves every key here, as it does one let go while the
/// terminal reported nothing to the program, so only the latest are kept, and a new press of
/// a key forgets the earlier one.
///
/// A terminal sends the repeat of a key that types text as the text again, which reads as
/// another press. So a character pressed again while it is the newest held, with nothing that
/// may have been its release since, is the same press, whatever its case and modifiers. A
/// held digit or sign that Shift turns into another character reads as a new press.
struct HeldKeys {
  private struct Held {
    let key: Key
    let owner: Owner
  }

  /// Who a key went to.
  enum Owner {
    /// The graph or a view took it.
    case graph
    /// It was left to the program.
    case program
  }

  /// More keys than two hands hold down.
  private static let limit = 16

  /// What a US layout types with Shift, and the key it is typed on. A terminal reports the
  /// release of a key let go after Shift as that key.
  private static let unshifted: [Character: Character] = [
    "!": "1", "\"": "'", "#": "3", "$": "4", "%": "5", "&": "7", "(": "9", ")": "0",
    "*": "8", "+": "=", ":": ";", "<": ",", ">": ".", "?": "/", "@": "2", "^": "6",
    "_": "-", "{": "[", "|": "\\", "}": "]", "~": "`",
  ]

  /// Whether the newest of the held may have been let go since it was pressed.
  private var hasReleased = false

  /// The oldest first.
  private var held: [Held] = []

  /// `code`, with a letter in its small form.
  private static func folded(_ code: KeyCode) -> KeyCode {
    guard case .character(let character) = code else {
      return code
    }
    return .character(character.lowercased().first ?? character)
  }

  mutating func forgetAll() {
    held.removeAll(keepingCapacity: true)
  }

  /// Notes a press of `key`, which went to `owner`.
  mutating func press(_ key: Key, owner: Owner) {
    let index = index(of: key.code)
    if !hasReleased, case .character = key.code, index == held.count - 1 {
      return
    }
    hasReleased = false
    if let index {
      held.remove(at: index)
    }
    if held.count == Self.limit {
      held.removeFirst()
    }
    held.append(Held(key: key, owner: owner))
  }

  /// Forgets the key `release` lets go of, and answers who was given it, or `nil` when
  /// no press of it is known.
  mutating func release(_ release: Key) -> Owner? {
    let index = index(ofReleased: release)
    // One that matches nothing may be the newest under another name.
    if index == nil || index == held.count - 1 {
      hasReleased = true
    }
    return index.map { held.remove(at: $0).owner }
  }

  /// Where the held key with `code` lies.
  private func index(of code: KeyCode) -> Int? {
    let code = Self.folded(code)
    return held.lastIndex { Self.folded($0.key.code) == code }
  }

  /// Where the held key that `release` lets go of lies. A release names a key otherwise than
  /// its press did once a modifier is let go, or when the press was plain text, so the codes
  /// are tried in the order of what they prove: the key's own, then the others the terminal
  /// reports of it, and at last the key a US layout types the held character on.
  private func index(ofReleased release: Key) -> Int? {
    if let index = index(of: release.code) {
      return index
    }
    if let code = release.shiftedCode, let index = index(of: code) {
      return index
    }
    if let code = release.baseLayoutCode, let index = index(of: code) {
      return index
    }
    // A number pad key pressed as plain text.
    if case .keypad = release.code, let index = index(of: release.standard.code) {
      return index
    }
    let code = Self.folded(release.code)
    return held.lastIndex { held in
      guard case .character(let character) = held.key.code,
        let key = Self.unshifted[character]
      else {
        return false
      }
      return .character(key) == code
    }
  }
}
