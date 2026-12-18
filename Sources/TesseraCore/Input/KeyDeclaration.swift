import TesseraTerminalInput

/// A key a view declares it handles: a code and the modifiers held with it.
///
/// A pattern matches a press or a repeat of the key, never its release. Caps Lock and Num
/// Lock never take part in a match, and neither does Shift for a printed character, whose
/// case already says whether Shift was held: a key the terminal reports as its base
/// character with Shift held and the character Shift gives, as the kitty keyboard
/// protocol does, matches as that shifted character, so `Alt-A` matches Alt and Shift
/// with `a` under every encoding.
package struct KeyPattern: Equatable, Sendable {
  /// The key's code.
  package var code: KeyCode

  /// The modifiers held with the key.
  package var modifiers: Modifiers

  /// The key `code`, with `modifiers` held.
  package init(_ code: KeyCode, modifiers: Modifiers = []) {
    self.code = code
    self.modifiers = modifiers
  }

  /// Whether `key` is a press or a repeat of this key with these modifiers.
  package func matches(_ key: Key) -> Bool {
    var pressed = key.code
    if key.modifiers.contains(.shift), let shifted = key.shiftedCode,
      case .character = shifted
    {
      pressed = shifted
    }
    guard key.kind != .release, pressed == code else {
      return false
    }
    var ignored: Modifiers = [.capsLock, .numLock]
    if case .character = code {
      ignored.insert(.shift)
    }
    return key.modifiers.subtracting(ignored) == modifiers.subtracting(ignored)
  }
}

/// A key a view handles, the label the key legend shows for it, and the described event
/// the key sends to the view.
///
/// A declaration installs no behavior of its own: when the graph routes a matching key to
/// the view, it hands ``event`` to the view's ``DescribedView/receive(_:)``, the one place
/// the view changes state, so the key and the equivalent described event end in the same
/// model. A view builds its declarations from its current value, so a list can declare
/// that `↓` selects the row after the selected one.
package struct KeyDeclaration: Equatable, Sendable {
  /// The key.
  package var key: KeyPattern

  /// What the key does, as the key legend shows it: `select`, `open`, `delete`.
  package var label: String

  /// The described event the key sends to the view that declares it.
  package var event: DescribedEvent

  /// How long the key legend keeps the key as its row narrows: the larger value is kept
  /// longer, and keys of equal priority drop together.
  package var priority: Double

  /// Whether the declaring view draws the key itself, on screen, as a button draws its
  /// own. The key legend leaves out a key that is drawn, unless the focused view or a view
  /// that holds it declares the same key, which the key reaches first. A view that declares
  /// a key it does not draw, such as a button group for a child it dropped, leaves this
  /// `false`, and the legend lists the key.
  package var isDrawn: Bool

  /// Whether the key legend lists the key. A key another entry already stands for is left
  /// out of the legend and routes as any other: `j` is a second way to press what `↓` does,
  /// and Home and End go to the ends of the rows `↑` and `↓` move through.
  package var isListed: Bool

  /// A declaration that `key` sends `event`, shown in the key legend as `label`.
  package init(
    _ key: KeyPattern, label: String, event: DescribedEvent, priority: Double = 0,
    isDrawn: Bool = false, isListed: Bool = true
  ) {
    self.key = key
    self.label = label
    self.event = event
    self.priority = priority
    self.isDrawn = isDrawn
    self.isListed = isListed
  }
}
