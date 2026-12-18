import TesseraCore
import TesseraTerminalBuffer

/// The terminal cells `text` takes.
func cellWidth(of text: String) -> Int {
  text.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
}

extension StyleRoles {
  /// The fill under the current row of a list, a table or a tree: the selection's while
  /// the kind has focus, the inactive selection's otherwise.
  func currentRowFill(isFocused: Bool) -> Style {
    self[isFocused ? .selectionFill : .selectionInactive]
  }

  /// The style of the bar in front of the current row: the accent while the kind has focus,
  /// the secondary role otherwise.
  func currentRowBar(isFocused: Bool) -> Style {
    self[isFocused ? .accent : .secondary]
  }
}
