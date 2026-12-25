/// What a picker keeps for itself: whether its menu shows, the option its cursor is on
/// and, of a searchable one, the query and its caret.
package struct PickerMenuState: Equatable, Sendable {
  package var isOpen = false
  /// The `open` the picker was last given, which wins when it changes.
  var openProp = false
  /// Whether the menu has shown while the picker was enabled, so disabling it closes it.
  var isShown = false
  var wasFocused = false
  /// The value of the option the cursor was put on; `nil` is the first that can be chosen.
  var highlighted: String?
  /// The option the cursor was last seen on while it could be chosen, and its place among
  /// those that can be.
  var placedCursor: String?
  var cursorPlace = 0
  /// The query the open menu shows.
  var shownQuery = ""
  /// The query a menu closed on without the program being told it is gone.
  var droppedQuery: String?
  /// The `active` the cursor was last moved to.
  var activeProp: String?
  /// The query while the program gives none.
  var query = ""
  /// The caret of the query.
  var entry = TextEntryState(TextEntry(""))
  /// Counts the keys that moved the cursor, each of which brings it into sight.
  var keyMoves = 0

  package init() {}

  /// Shows or hides the menu. It opens with the cursor on `value` and an empty query.
  mutating func setOpen(_ isOpen: Bool, cursorOn value: String?) {
    self.isOpen = isOpen
    isShown = false
    highlighted = isOpen ? value : nil
    placedCursor = nil
    cursorPlace = 0
    query = ""
    shownQuery = ""
    entry = TextEntryState(TextEntry(""))
  }
}
