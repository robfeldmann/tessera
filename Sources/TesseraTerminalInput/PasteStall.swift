/// Says when a paste whose end has not come is given up, for ``InputParser`` and
/// ``QuitKeyScanner``, so that the two agree on where it ends.
///
/// A terminal sends a paste in one go, so one that sees ``idleLimit`` idle flushes in a row
/// has lost its end, perhaps. It is stalled from then on, and Ctrl-C gives it up: what
/// arrived between two idle flushes has to be that key and nothing else, so that the rest
/// of a slow paste does not end it over a Ctrl-C among other bytes. Any other input starts
/// the row over, but Ctrl-C does not, or pressing it again and again would keep the paste.
struct PasteStall: Sendable {
  /// The Ctrl-C that gives a paste up.
  struct Interrupt {
    /// The bytes of the key, the last the paste took in.
    var byteCount: Int
    var events: [InputEvent]
  }

  /// A second, with one idle flush every 25 ms of idle input.
  static let idleLimit = 40
  /// Longer than any way to write the key.
  private static let keyCap = 64

  private var isStalled = false
  /// The idle flushes in a row, up to ``idleLimit``.
  private var idleFlushes = 0
  /// The bytes of the paste since the last idle flush, one past ``keyCap`` at most.
  private var recent: [UInt8] = []

  /// Whether the last second was idle, but for Ctrl-C.
  var isQuiet: Bool { idleFlushes == Self.idleLimit }

  /// `bytes` as Ctrl-C and nothing else, its release included, if they are that.
  private static func controlC(_ bytes: [UInt8]) -> Interrupt? {
    if bytes.isEmpty {
      return Interrupt(byteCount: 0, events: [])
    }
    guard bytes.count <= keyCap else {
      return nil
    }
    var parser = InputParser()
    let events = parser.feed(contentsOf: bytes) + parser.flush()
    for event in events {
      guard case .key(let reported) = event else {
        return nil
      }
      let key = reported.standard
      guard key.code == .character("c"),
        key.modifiers.subtracting([.capsLock, .numLock]) == .control
      else {
        return nil
      }
    }
    return Interrupt(byteCount: bytes.count, events: events)
  }

  /// Takes note of a byte of the paste.
  mutating func receive(_ byte: UInt8) {
    if recent.isEmpty {
      recent.reserveCapacity(Self.keyCap + 1)
    }
    if recent.count <= Self.keyCap {
      recent.append(byte)
    }
  }

  /// Takes note of bytes of the paste.
  mutating func receive(contentsOf bytes: some Collection<UInt8>) {
    recent += bytes.prefix(Self.keyCap + 1 - recent.count)
  }

  /// Counts an idle flush, and returns the key that gives the paste up, if it came.
  mutating func idle() -> Interrupt? {
    defer { recent.removeAll(keepingCapacity: true) }
    let interrupt = Self.controlC(recent)
    if interrupt == nil {
      idleFlushes = 0
    }
    let wasStalled = isStalled
    idleFlushes = min(idleFlushes + 1, Self.idleLimit)
    isStalled = isStalled || isQuiet
    // A release alone is not the key going down.
    guard wasStalled, let interrupt,
      interrupt.events.contains(where: { event in
        guard case .key(let key) = event else {
          return false
        }
        return key.kind != .release
      })
    else {
      return nil
    }
    return interrupt
  }
}
