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

  /// The time `250ms` or `2s` spells, or `nil`.
  static func duration(_ token: String) -> Duration? {
    if token.hasSuffix("ms"), let count = whole(token.dropLast(2)) {
      return .milliseconds(count)
    }
    if token.hasSuffix("s"), let count = whole(token.dropLast(1)) {
      return .seconds(count)
    }
    return nil
  }

  /// A time in whole milliseconds, which is what the trace keeps.
  static func milliseconds(_ time: Duration) -> Int {
    let parts = time.components
    return Int(parts.seconds) * 1_000 + Int(parts.attoseconds / 1_000_000_000_000_000)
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
