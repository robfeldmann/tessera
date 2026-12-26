import TesseraTerminalInput

/// The keys that are down, as far as the terminal says, and who was given each, so
/// that the release of a key goes where its press went.
///
/// A terminal that reports no releases leaves every key here, as it does one let go while the
/// terminal reported nothing to the program, so only the latest are kept, and a new press of
/// a key forgets the earlier one.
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

  /// The oldest first.
  private var held: [Held] = []

  /// The key of the keyboard `code` comes from, as far as the code says: the same for a
  /// letter in either case, and for the two characters of a key on a US layout.
  private static func physical(_ code: KeyCode) -> KeyCode {
    guard case .character(let character) = code else {
      return code
    }
    return .character(
      unshifted[character] ?? character.lowercased().first ?? character)
  }

  /// Every key `key` may be, by each code the terminal reports of it.
  private static func places(of key: Key) -> [KeyCode] {
    [key.code, key.standard.code, key.shiftedCode, key.baseLayoutCode].compactMap {
      $0.map(physical)
    }
  }

  mutating func forgetAll() {
    held.removeAll(keepingCapacity: true)
  }

  /// Notes a press or a repeat of `key`, which went to `owner`. A key the graph took once
  /// stays its own until it is pressed anew.
  mutating func note(_ key: Key, owner: Owner) {
    var owner = owner
    if let index = index(of: key) {
      let earlier = held.remove(at: index)
      if key.kind == .repeat, earlier.owner == .graph {
        owner = .graph
      }
    }
    if held.count == Self.limit {
      held.removeFirst()
    }
    held.append(Held(key: key, owner: owner))
  }

  /// Forgets the key `release` lets go of, and answers who was given it, or `nil` when
  /// no press of it is known.
  mutating func release(_ release: Key) -> Owner? {
    index(of: release).map { held.remove(at: $0).owner }
  }

  /// Where the held key that `key` is of lies: the one with its own code, or else one that shares
  /// any code with it, since a release names a key otherwise than its press did once a
  /// modifier is let go, or when the press was plain text.
  private func index(of key: Key) -> Int? {
    let code = Self.physical(key.code)
    if let index = held.lastIndex(where: { Self.physical($0.key.code) == code }) {
      return index
    }
    let places = Self.places(of: key)
    return held.lastIndex { Self.places(of: $0.key).contains(where: places.contains) }
  }
}
