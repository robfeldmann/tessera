import TesseraTerminalInput

/// A key a view declares it handles: a code and the modifiers held with it.
///
/// A pattern matches a press or a repeat of the key, never its release. Caps Lock and Num
/// Lock never take part in a match. A key the terminal reports as its base character with
/// Shift held and the character Shift gives, as the kitty keyboard protocol does, matches
/// as that shifted character.
///
/// For a letter, Shift held and the capital are one thing, whichever the terminal reports:
/// `Alt-A` is Alt and Shift with `a` under every encoding, and `Ctrl-z` is not
/// `Ctrl-Shift-z`. In a chord a letter is named by its base character, since a layout's
/// capital can belong to another letter. A small letter with no modifier but the locks is
/// the exception to Shift counting: it matches the small letter the terminal reports even
/// with Shift held. For a character with no case, Shift takes no part, since the
/// keyboard's layout decides what it gives.
///
/// A pattern keeps one spelling of a capital, so two spellings of one key are equal: with
/// Ctrl, Alt, Super, Meta or Hyper, the small letter with Shift, as a terminal reports the
/// chord; otherwise the capital, as it types.
package struct KeyPattern: Equatable, Sendable {
  /// The modifiers that make a letter a chord rather than a letter typed.
  private static let chording: Modifiers = [.alt, .control, .hyper, .meta, .super]

  /// The key's code.
  package let code: KeyCode

  /// The modifiers held with the key.
  package let modifiers: Modifiers

  /// The key `code`, with `modifiers` held.
  package init(_ code: KeyCode, modifiers: Modifiers = []) {
    var code = code
    var modifiers = modifiers
    if case .character(let character) = code, let letter = Self.cases(of: character),
      character == letter.capital || modifiers.contains(.shift)
    {
      if modifiers.isDisjoint(with: Self.chording) {
        code = .character(letter.capital)
        modifiers.remove(.shift)
      } else {
        code = .character(letter.small)
        modifiers.insert(.shift)
      }
    }
    self.code = code
    self.modifiers = modifiers
  }

  /// The two cases of the letter `character`, or `nil` when it has no case: the small
  /// letter and the capital must each be one character, so `ß` has none.
  private static func cases(
    of character: Character
  ) -> (small: Character, capital: Character)? {
    let small = character.lowercased()
    let capital = small.uppercased()
    guard small != capital, small.count == 1, capital.count == 1,
      let smallLetter = small.first, let capitalLetter = capital.first,
      character == smallLetter || character == capitalLetter
    else {
      return nil
    }
    return (smallLetter, capitalLetter)
  }

  /// Whether `key` is a press or a repeat of this key with these modifiers.
  package func matches(_ key: Key) -> Bool {
    guard key.kind != .release else {
      return false
    }
    var held = key.modifiers.subtracting([.capsLock, .numLock])
    var wanted = modifiers.subtracting([.capsLock, .numLock])
    let isChord = !wanted.isDisjoint(with: Self.chording)
    var pressed = key.code
    if held.contains(.shift), case .character(let shifted)? = key.shiftedCode {
      // A chord names a letter by its own key, since a layout's capital can be another
      // letter's too.
      if isChord, case .character(let base) = key.code, Self.cases(of: base) != nil,
        Self.cases(of: shifted) != nil
      {
        pressed = key.code
      } else {
        pressed = .character(shifted)
      }
    }
    if case .character(let character) = pressed {
      if let letter = Self.cases(of: character) {
        if isChord {
          if character == letter.capital {
            held.insert(.shift)
          }
          pressed = .character(letter.small)
        } else if case .character(let named) = code, named == letter.capital,
          character == letter.capital || held.contains(.shift)
        {
          held.remove(.shift)
          pressed = code
        } else {
          held.remove(.shift)
        }
      } else {
        held.remove(.shift)
        wanted.remove(.shift)
      }
    }
    return pressed == code && held == wanted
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
  /// What the key legend says of a key while what it did still shows.
  package struct Confirmation: Equatable, Sendable {
    /// The word, in place of ``KeyDeclaration/label``.
    package var label: String

    /// The instant it ends at. A view out of sight is not ticked, so whoever draws the word
    /// compares this with the time.
    package var until: Duration

    package init(label: String, until: Duration) {
      self.label = label
      self.until = until
    }
  }

  /// The key.
  package var key: KeyPattern

  /// What the key does, as the key legend shows it: `select`, `open`, `delete`.
  ///
  /// The library's own keys take it from ``Wording/legend``. A key that is not ``isListed``
  /// keeps an English label, since nothing draws it and only a tool that asks the graph for
  /// its keys reads it.
  package var label: String

  /// The described event the key sends to the view that declares it.
  package var event: DescribedEvent

  /// How long the key legend keeps the key as its row narrows: the larger value is kept
  /// longer, and keys of equal priority drop together. A key of priority `spare` is
  /// listed only in the room the others leave.
  package var priority: KeyLegendPriority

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

  /// Whether the key is the view's only as a last resort, while the view has focus: every
  /// other view that declares it and every `keyBinding` is offered it first. The program's
  /// `apply` still gets only what no view took. The key legend lists it only when nothing
  /// else declares the key.
  package var isFallback: Bool

  /// Whether the key legend lists the key, if it lists it at all, among the keys the
  /// program declares: where a `keyBinding` has the same key, and before them all where none
  /// has. The keys of a closed menu's rows are such keys: they work wherever focus is, as a
  /// binding's do, and the menu does not show them.
  package var isListedWithProgram = false
  /// Whether a press of the key acts once: while the key is held, its repeats reach no view,
  /// whatever has the focus by then, and a key held since before the view had it does not
  /// press it. What the view acts on may be gone after the press, and the next repeat would
  /// act on what took its place.
  package var actsOnce = false

  /// Whether a press of the key must follow a pause: from a terminal that reports no key
  /// releases, a press that comes soon after the last press of the key does nothing, and
  /// starts the pause again. A question that the key may have opened waits for this, so that
  /// the key, held, does not answer it.
  package var waitsForPause = false

  /// What the key has just done, or `nil` when it has nothing to say.
  package var confirmation: Confirmation?

  /// A declaration that `key` sends `event`, shown in the key legend as `label`.
  package init(
    _ key: KeyPattern, label: String, event: DescribedEvent,
    priority: KeyLegendPriority = .standard,
    isDrawn: Bool = false, isListed: Bool = true, isFallback: Bool = false,
    confirmation: Confirmation? = nil, actsOnce: Bool = false, waitsForPause: Bool = false
  ) {
    self.key = key
    self.label = label
    self.event = event
    self.priority = priority
    self.isDrawn = isDrawn
    self.isListed = isListed
    self.isFallback = isFallback
    self.confirmation = confirmation
    self.actsOnce = actsOnce
    self.waitsForPause = waitsForPause
  }
}
