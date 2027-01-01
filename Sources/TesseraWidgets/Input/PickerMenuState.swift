/// An option the program names, as chosen or as highlighted in the menu: its value, and the
/// text it is known by.
///
/// The value is only compared, and only by the graph's passes, which run one at a time.
struct PickerMenuValue: Equatable, @unchecked Sendable {
  let value: AnyHashable
  /// The option's text; `nil` while no option has a value that is not a `String`.
  let text: String?
}

/// What a picker keeps for itself: whether its menu shows, the option its cursor is on
/// and, of a searchable one, the query and its caret.
package struct PickerMenuState: Equatable, Sendable {
  package var isOpen = false
  /// The `open` the picker was last given, which wins when it changes.
  var openProp = false
  /// Whether the menu has shown while the picker was enabled, so disabling it closes it.
  var isShown = false
  /// The radio button or segment last chosen.
  var pressed: RowCursor.PressedRow?
  var wasFocused = false
  /// The value of the option the cursor was put on; `nil` is the first that can be chosen.
  var highlighted: String?
  /// What each option that only its value tells apart was last called.
  var names: [ValueKey: PickerName] = [:]
  /// The option the cursor was last seen on while it could be chosen, and its place among
  /// those that can be.
  var placedCursor: String?
  var cursorPlace = 0
  /// The query the open menu shows, or last showed while it had a search.
  var shownQuery = ""
  /// The query a menu closed on without the program being told it is gone.
  var droppedQuery: String?
  /// The `active` the program last gave, which moves the cursor when it names another
  /// option. Its text is the last one known, so it outlives the option's absence.
  var activeProp: PickerMenuValue?
  /// The option the program names that the cursor was last put on, until something moves
  /// the cursor: it still goes to that option if it arrives later.
  var awaited: PickerMenuValue?
  /// The query while the program gives none.
  var query = ""
  /// The caret of the query.
  var entry = TextEntryState(TextEntry(""))
  /// Counts the keys that moved the cursor, each of which brings it into sight.
  var keyMoves = 0

  package init() {}

  /// Moves the cursor to the option `value`, or to the first that can be chosen for `nil`.
  mutating func highlight(_ value: String?) {
    highlighted = value
    awaited = nil
  }

  /// Takes the `active` the program gives, and answers whether it names another option than
  /// the last. A value that differs under the same text is the same option with other
  /// contents.
  mutating func namesAnother(active: PickerMenuValue?) -> Bool {
    let last = activeProp
    if last?.value == active?.value {
      if active?.text != nil {
        activeProp = active
      }
      return false
    }
    activeProp = active
    guard let text = active?.text, text == last?.text else {
      return true
    }
    if awaited?.value == last?.value {
      awaited = active
    }
    return false
  }

  /// Moves the cursor to the option of `named`, or to the first that can be chosen for
  /// `nil`. One that has not arrived yet is waited for, wherever the cursor was before.
  mutating func follow(_ named: PickerMenuValue?) {
    highlighted = named?.text
    awaited = named
    placedCursor = nil
  }

  /// Shows the menu with the cursor on `active`, or on `chosen` when the program highlights
  /// none, and an empty query.
  mutating func open(on active: PickerMenuValue?, or chosen: PickerMenuValue?) {
    setOpen(true)
    activeProp = active
    follow(active ?? chosen)
  }

  /// Hides the menu.
  mutating func close() {
    setOpen(false)
  }

  private mutating func setOpen(_ isOpen: Bool) {
    self.isOpen = isOpen
    isShown = false
    highlight(nil)
    placedCursor = nil
    cursorPlace = 0
    query = ""
    shownQuery = ""
    entry = TextEntryState(TextEntry(""))
  }
}
