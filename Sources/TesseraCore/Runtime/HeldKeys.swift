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
    /// Whether a repeat of the press has come.
    var hasRepeated = false
    /// When the press, or the last repeat of it, came, if the host said.
    var lastSeen: Duration?
    /// Whether the press, or a repeat of it, moved focus.
    var movedFocus = false
    let owner: Owner
    /// What took the press, or the first repeat of it that anything took.
    var taker: Taker?
  }

  /// Who a key went to.
  enum Owner {
    /// The graph or a view took it.
    case graph
    /// It was left to the program.
    case program
  }

  /// What took a key.
  enum Taker: Equatable {
    /// A button, by the key it declares.
    case button
    /// The view at the node with this identity, by its last resort for the key
    /// (``KeyDeclaration/isFallback``).
    case fallback(NodeIdentity)
    /// Nothing the graph knows of.
    case nobody
    /// A view, by a key that acts once a press (``KeyDeclaration/actsOnce``).
    case once
    /// A move of focus, or a layer that keeps the keys from the page.
    case other
    /// The scroll view at the node with this identity.
    case scrollView(NodeIdentity)
    /// Any other view, at the node with this identity.
    case view(NodeIdentity)
  }

  /// The longest a character sent as text may come after its press and be its first repeat:
  /// longer than keyboards usually wait before they repeat, and short enough that a letter
  /// whose release was lost is soon typed again.
  private static let longestGapBeforeRepeats = Duration.seconds(1)

  /// The longest a character sent as text may come after a repeat and be the next one.
  /// Keyboards usually repeat a key ten to thirty times a second, so this leaves room for one
  /// that comes late, and is shorter than the pause between most presses of one key.
  private static let longestGapBetweenRepeats = Duration.milliseconds(200)

  /// The longest a press may come after another of a key that acts once and be its repeat,
  /// from a terminal that sends repeats as presses: as far apart as a slow keyboard repeats,
  /// and closer than a person presses a key twice.
  private static let longestGapOfPresses = Duration.milliseconds(100)

  /// How long after a press of a key another must come to count, for a view that waits for a
  /// pause: longer than keyboards usually wait before they repeat.
  private static let pause = Duration.milliseconds(600)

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

  /// Whether the terminal has reported a release, so that a letter that comes again with
  /// none between is held, and not pressed anew.
  private var reportsReleases = false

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

  /// Whether `key` is a character that repeats a press that moved focus. One a terminal
  /// sends as text is taken for a new press while the terminal has reported no release.
  func repeatsFocusMove(_ key: Key) -> Bool {
    guard case .character = key.code, let index = index(of: key.code),
      held[index].movedFocus
    else {
      return false
    }
    return isRepeat(key, ofHeldAt: index)
  }

  /// What took the press that `key` repeats; `nil` when `key` is a new press. A character
  /// sent as text is told from a new press as ``repeatsFocusMove(_:)`` tells it, and is one
  /// where nothing took the press before; any other key that comes as a press is a new one.
  func taker(ofRepeated key: Key) -> Taker? {
    guard let index = index(of: key.code), let taker = held[index].taker,
      isRepeat(key, ofHeldAt: index)
    else {
      return key.kind == .repeat ? .nobody : nil
    }
    return taker
  }

  /// Whether `key` repeats the press of the held key at `index`.
  private func isRepeat(_ key: Key, ofHeldAt index: Int) -> Bool {
    if key.kind == .repeat {
      return true
    }
    guard case .character = key.code else {
      return false
    }
    return key.kind == .press && reportsReleases && !hasReleased
      && index == held.count - 1
  }

  /// Whether `key` is a press that came at `time`, too soon after the last one of the key to
  /// count for a view that waits for a pause (``KeyDeclaration/waitsForPause``). None is
  /// while the terminal has reported a release, as it then marks its repeats, and none is
  /// where either time is unknown. Ask before the press is noted.
  func followsWithoutPause(_ key: Key, at time: Duration?) -> Bool {
    guard key.kind == .press, !reportsReleases, let time, let index = index(of: key.code),
      let last = held[index].lastSeen
    else {
      return false
    }
    return time - last < Self.pause
  }

  /// Notes that `key` came at `time`, as ``see(_:at:)`` does, and answers whether it repeats
  /// a press that acts once.
  ///
  /// Where a terminal sends the repeats of the key as presses and tells of no release, the
  /// first repeat reads as another press, and those that follow it closely as repeats.
  mutating func seeRepeatOfOnce(_ key: Key, at time: Duration?) -> Bool {
    var isClose = false
    if key.kind == .press, !hasReleased, let time, let newest = held.last,
      newest.taker == .once, index(of: key.code) == held.count - 1,
      let last = newest.lastSeen
    {
      isClose = time - last <= Self.longestGapOfPresses
    }
    see(key, at: time)
    return isClose || taker(ofRepeated: key) == .once
  }

  /// Notes that `key`, which is not being let go, came at `time`. A character that moved
  /// focus or was taken is forgotten when it comes as text too late to be its repeat, so
  /// that it is a new press.
  mutating func see(_ key: Key, at time: Duration?) {
    guard let time, let index = index(of: key.code) else {
      return
    }
    if key.kind == .press, case .character = key.code,
      held[index].movedFocus || held[index].taker != nil,
      let last = held[index].lastSeen,
      time - last
        > (held[index].hasRepeated
          ? Self.longestGapBetweenRepeats : Self.longestGapBeforeRepeats)
    {
      held.remove(at: index)
    } else {
      held[index].hasRepeated = true
      held[index].lastSeen = time
    }
  }

  /// Notes that the held `key` moved focus, by its press or by a repeat.
  mutating func noteFocusMove(by key: Key) {
    if let index = index(of: key.code) {
      held[index].movedFocus = true
    }
  }

  /// Notes that `taker` took the held `key`, by its press or by a repeat, unless something
  /// took it before. A key that acts once took a new press, whatever took the one before,
  /// and what comes after it and is no repeat of it is a new press too.
  mutating func note(_ taker: Taker, of key: Key) {
    guard let index = index(of: key.code) else {
      return
    }
    if held[index].taker == nil || held[index].taker == .once || taker == .once {
      held[index].taker = taker
    }
  }

  /// Notes a press of `key` at `time`, which went to `owner`.
  mutating func press(_ key: Key, owner: Owner, at time: Duration?) {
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
    held.append(Held(key: key, lastSeen: time, owner: owner))
  }

  /// Forgets the key `release` lets go of, and answers who was given it, or `nil` when
  /// no press of it is known.
  mutating func release(_ release: Key) -> Owner? {
    reportsReleases = true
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
