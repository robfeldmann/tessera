import TesseraCore
import TesseraTerminalInput

/// The keys a kind declares for the arrows, Home and End, with their letters.
///
/// Each of ↑, ↓, ←, →, Home and End has a second key, `k`, `j`, `h`, `l`, `g` and `G`,
/// that sends the same event and that the key legend leaves out, since the arrow stands
/// for it. A kind where letters are not typed and do not pick a row declares these keys
/// through ``declarations(_:label:event:priority:isListed:)``, so one table says which
/// letter stands for which key.
package enum RowKeys {
  /// The letter that moves as `code` does, or `nil` for a key that has none.
  package static func alias(of code: KeyCode) -> KeyPattern? {
    switch code {
    case .up: KeyPattern(.character("k"))
    case .down: KeyPattern(.character("j"))
    case .left: KeyPattern(.character("h"))
    case .right: KeyPattern(.character("l"))
    case .home: KeyPattern(.character("g"))
    case .end: KeyPattern(.character("G"))
    default: nil
    }
  }

  /// The declaration of `code` and, when `code` has one, of its letter: both send `event`
  /// and carry `label` and `priority`, and the letter is never listed.
  package static func declarations(
    _ code: KeyCode, label: String, event: DescribedEvent, priority: KeyLegendPriority,
    isListed: Bool = true
  ) -> [KeyDeclaration] {
    var keys = [
      KeyDeclaration(
        KeyPattern(code), label: label, event: event, priority: priority,
        isListed: isListed)
    ]
    if let alias = alias(of: code) {
      keys.append(
        KeyDeclaration(
          alias, label: label, event: event, priority: priority, isListed: false))
    }
    return keys
  }
}
