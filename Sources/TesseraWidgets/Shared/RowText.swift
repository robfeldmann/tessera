import TesseraCore
import TesseraTerminalBuffer

/// The terminal cells `text` takes.
func cellWidth(of text: String) -> Int {
  if text.utf8.allSatisfy({ (0x20..<0x7F).contains($0) }) {
    return text.utf8.count
  }
  return text.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
}

extension StyleRoles {
  /// The fill under the current row of a list, a table or a tree: the selection's while
  /// the kind has focus, the inactive selection's otherwise.
  func currentRowFill(isFocused: Bool) -> Style {
    self[isFocused ? .selectionFill : .selectionInactive]
  }

  /// `style`, which a row or a title draws in, with the pointer over it: on the `hover`
  /// fill, or, where no fill can stand apart from the ground, underlined when it is the
  /// label's.
  func hovered(_ style: Style, isLabel: Bool = false) -> Style {
    let hover = self[.hover]
    return isLabel || hover.background != .default ? style.merging(hover) : style
  }

  /// The style of the bar in front of the current row: the accent while the kind has focus,
  /// the secondary role otherwise.
  func currentRowBar(isFocused: Bool) -> Style {
    self[isFocused ? .accent : .secondary]
  }
}
