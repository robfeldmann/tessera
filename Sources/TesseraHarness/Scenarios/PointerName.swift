import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The words the scenario grammar and the trace use for pointer input: buttons, wheel
/// directions, cells, modifiers, and times.
enum PointerName {
  static let buttons: [String: MouseButton] = [
    "left": .left, "middle": .middle, "right": .right,
  ]

  /// The tracking names `expect mouse-tracking` accepts, the graph's own.
  static let tracking: [String: PointerTracking] = [
    "none": .none, "buttons": .buttons, "motion": .motion,
  ]

  static let directions: [String: MouseScrollDirection] = [
    "up": .up, "down": .down, "left": .left, "right": .right,
  ]

  /// The longest time a scenario can write, a day, so that a time never overflows the
  /// nanoseconds the trace keeps.
  static let longestTime: Duration = .seconds(86_400)

  /// The words that name a button, for a usage message.
  static var buttonWords: String {
    "left, middle, right"
  }

  static func name(of button: MouseButton) -> String {
    switch button {
    case .left: "left"
    case .middle: "middle"
    case .right: "right"
    }
  }

  static func name(of direction: MouseScrollDirection) -> String {
    switch direction {
    case .up: "up"
    case .down: "down"
    case .left: "left"
    case .right: "right"
    }
  }

  /// The cell `X,Y` spells (column, then row), or `nil` when `token` is not two
  /// non-negative integers joined by a comma.
  static func cell(_ token: String) -> TerminalPosition? {
    let parts = token.split(separator: ",", omittingEmptySubsequences: false)
    guard parts.count == 2, let column = whole(parts[0]), let row = whole(parts[1]) else {
      return nil
    }
    return TerminalPosition(column: column, row: row)
  }

  /// The time `250ms` or `2s` spells, or `nil` when `token` is not a time or is longer than
  /// ``longestTime``.
  static func duration(_ token: String) -> Duration? {
    let time: Duration
    if token.hasSuffix("ms"), let count = whole(token.dropLast(2)) {
      time = .milliseconds(count)
    } else if token.hasSuffix("s"), let count = whole(token.dropLast(1)) {
      time = .seconds(count)
    } else {
      return nil
    }
    return time <= longestTime ? time : nil
  }

  /// Whether `token` is a whole number of milliseconds or seconds that ``duration`` refuses
  /// for being longer than ``longestTime``.
  static func isTooLong(_ token: String) -> Bool {
    let digits = token.hasSuffix("ms") ? token.dropLast(2) : token.dropLast(1)
    guard token.hasSuffix("s"), !digits.isEmpty, digits.allSatisfy(\.isASCII),
      digits.allSatisfy(\.isNumber)
    else {
      return false
    }
    return duration(token) == nil
  }

  /// A time in whole nanoseconds, which is what the trace keeps and the graph's click
  /// interval compares; a time beyond what an `Int` holds saturates.
  static func nanoseconds(_ time: Duration) -> Int {
    let parts = time.components
    let (scaled, overflow) = Int(parts.seconds).multipliedReportingOverflow(
      by: 1_000_000_000)
    guard !overflow else {
      return parts.seconds < 0 ? Int.min : Int.max
    }
    return scaled + Int(parts.attoseconds / 1_000_000_000)
  }

  /// The earliest time in whole nanoseconds that is not before `time`, which
  /// ``nanoseconds(_:)`` then keeps exactly.
  static func roundedUp(_ time: Duration) -> Duration {
    let rest = time.components.attoseconds % 1_000_000_000
    return rest > 0
      ? time + Duration(secondsComponent: 0, attosecondsComponent: 1_000_000_000 - rest)
      : time
  }

  /// The time `count` nanoseconds on the input clock.
  static func time(nanoseconds count: Int) -> Duration {
    .nanoseconds(count)
  }

  /// A recorded time as a failure reads it: `1500ms`, or `1500.5ms` when it holds a
  /// fraction of a millisecond.
  static func text(nanoseconds count: Int) -> String {
    let whole = count / 1_000_000
    let rest = abs(count % 1_000_000)
    guard rest != 0 else {
      return "\(whole)ms"
    }
    let padded = String(repeating: "0", count: 6 - String(rest).count) + String(rest)
    let fraction = padded.reversed().drop { $0 == "0" }.reversed()
    let sign = count < 0 && whole == 0 ? "-" : ""
    return "\(sign)\(whole).\(String(fraction))ms"
  }

  /// The modifiers and the name that `word` spells in front of a pointer step's target:
  /// `Shift+left`, `Ctrl+Alt+right`, a bare name such as `left`, or a bare modifier list such
  /// as `Shift`, whose name is `nil`; `nil` when `word` is none of them.
  static func lead<Name>(_ word: String, names: [String: Name])
    -> (modifiers: Modifiers, name: Name?)?
  {
    if let name = names[word] {
      return ([], name)
    }
    let parts = word.split(separator: "+", omittingEmptySubsequences: false)
    if parts.count > 1, let name = names[String(parts[parts.count - 1])],
      let held = parseModifiers(parts.dropLast().joined(separator: "+"))
    {
      return (held, name)
    }
    return parseModifiers(word).map { ($0, nil) }
  }

  /// The modifiers as a `key` statement spells them, joined with `+`, or `nil` when none
  /// are held. A modifier with no name is left out, so a caller that must keep every one
  /// checks the name parses back to `modifiers`.
  static func modifiers(_ modifiers: Modifiers) -> String? {
    let parts = [
      ("Ctrl", Modifiers.control), ("Alt", .alt), ("Meta", .meta), ("Shift", .shift),
      ("Super", .super),
    ].filter { modifiers.contains($0.1) }.map(\.0)
    return parts.isEmpty ? nil : parts.joined(separator: "+")
  }

  /// The modifiers `text` spells, or `nil` when a word is not a modifier.
  static func parseModifiers(_ text: String) -> Modifiers? {
    var result: Modifiers = []
    for word in text.split(separator: "+", omittingEmptySubsequences: false) {
      guard let flag = KeyName.modifiers[String(word)] else {
        return nil
      }
      result.insert(flag)
    }
    return result
  }

  private static func whole<S: StringProtocol>(_ text: S) -> Int? {
    guard !text.isEmpty, text.allSatisfy(\.isASCII), text.allSatisfy(\.isNumber) else {
      return nil
    }
    return Int(text)
  }
}
