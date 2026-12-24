import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A ``TextEntry`` in the room its kind gives the text: which characters show, where the
/// caret stands, and which character a cell holds.
///
/// A kind makes one to draw and makes the same one again to place a press, so the character
/// pressed is always the one drawn there.
package struct TextEntryDrawing {
  /// A range of the text and the style it draws in.
  package struct Decoration {
    /// The range, in UTF-16 offsets.
    package var range: Range<Int>
    /// The style, over the text's own.
    package var style: Style
    /// Whether the range draws. One that does not keeps its cells blank.
    package var isDrawn: Bool

    /// `range` drawn in `style`.
    package init(range: Range<Int>, style: Style, isDrawn: Bool = true) {
      self.range = range
      self.style = style
      self.isDrawn = isDrawn
    }
  }

  /// The styles of the text's parts, the fill they sit on included.
  package struct Styles {
    /// The text.
    package var value: Style
    /// A placeholder, a ghost and the mark of a cut text.
    package var secondary: Style
    /// What is selected.
    package var selection: Style
  }

  /// The text as laid out.
  package let layout: TextEditLayout
  /// The caret, the selection and the scroll drawn.
  package let edit: TextEditState
  /// The room for the text.
  package let size: TerminalSize
  /// The cell of the room the caret stands on; `nil` while the text is not focused.
  package let caret: TerminalPosition?

  private let isFocused: Bool
  private let ghost: String?

  /// `entry` in `size` cells, as its node's `state` has it.
  ///
  /// A kind that keeps the `layout` of its text from one drawing to the next gives it, so
  /// the text is not laid out again; it must be the layout of the entry's text.
  package init(
    _ entry: TextEntry, state: TextEntryState, size: TerminalSize, mask: Character = "•",
    layout: TextEditLayout? = nil
  ) {
    let isFocused = state.isFocused
    var state = state
    entry.reconcile(&state, isFocused: isFocused)
    let layout = layout ?? entry.layout(state, mask: mask)
    if isFocused {
      state.edit.revealCaret(in: layout, size: size)
    } else {
      state.edit.clampScroll(in: layout, size: size)
    }
    self.layout = layout
    self.size = size
    self.isFocused = isFocused
    edit = state.edit
    caret = isFocused ? state.edit.caret(in: layout, size: size) : nil
    ghost =
      isFocused && state.isAtEnd && entry.access == .edits
      ? entry.ghost.flatMap { $0.isEmpty ? nil : $0 } : nil
  }

  /// The place among the text's characters of the one drawn on `cell` of the room, or of the
  /// end of its row past it, and whether that is the end of a row that goes on, which is
  /// where the next row starts as well.
  package func character(
    at cell: TerminalPosition
  ) -> (place: Int, holdsRowEnd: Bool) {
    let place = layout.offset(
      at: TerminalPosition(
        column: edit.reveal.column + cell.column, row: edit.reveal.row + cell.row))
    return (
      TextEditState.characters(before: place.offset, in: layout.text), place.holdsRowEnd
    )
  }

  /// The runs of `row` of the room, each at its column; none for a row past the text.
  ///
  /// A text of one row that is not focused and too long for the room ends in `cutMark`; a
  /// focused one scrolls and has none. A `placeholder` shows while there is neither text nor
  /// ghost.
  package func runs(
    row: Int, styles: Styles, cutMark: String, placeholder: [TextSpan] = [],
    decorations: [Decoration] = []
  ) -> [(column: Int, text: String, style: Style)] {
    if layout.text.isEmpty, ghost == nil {
      return row == 0
        ? placeholderRuns(placeholder, style: styles.secondary, cutMark: cutMark) : []
    }
    guard (0..<layout.rowCount).contains(edit.reveal.row + row) else {
      return []
    }
    let isCut = !isFocused && layout.lines == .single && layout.width > size.columns
    let mark = isCut ? CellText.cut(cutMark, to: size.columns, mark: "") : ""
    let shown = layout.visible(
      row: edit.reveal.row + row, reveal: edit.reveal.column,
      columns: size.columns - cellWidth(of: mark))
    var runs = textRuns(shown, styles: styles, decorations: decorations)
    if !mark.isEmpty {
      runs.append((size.columns - cellWidth(of: mark), mark, styles.secondary))
    }
    if let ghost, let caret, caret.row == row {
      let cut = CellText.cut(ghost, to: size.columns - caret.column, mark: "")
      runs.append((caret.column, cut, styles.secondary))
    }
    return runs
  }

  private func placeholderRuns(_ spans: [TextSpan], style: Style, cutMark: String)
    -> [(column: Int, text: String, style: Style)]
  {
    let width = spans.reduce(0) { $0 + cellWidth(of: $1.content) }
    let mark =
      width > size.columns ? CellText.cut(cutMark, to: size.columns, mark: "") : ""
    var room = size.columns - cellWidth(of: mark)
    var column = 0
    var runs: [(column: Int, text: String, style: Style)] = []
    for span in spans where room > 0 {
      let text = CellText.cut(span.content, to: room, mark: "")
      runs.append((column, text, style.merging(span.style)))
      let taken = cellWidth(of: text)
      column += taken
      room -= cellWidth(of: span.content) > taken ? room : taken
    }
    if !mark.isEmpty {
      runs.append((column, mark, style))
    }
    return runs
  }

  /// The characters `shown`, split where the selection or a decoration starts or ends.
  private func textRuns(
    _ shown: TextEditLayout.VisibleRow, styles: Styles, decorations: [Decoration]
  ) -> [(column: Int, text: String, style: Style)] {
    let decorated = decorations.compactMap { decoration -> (Range<Int>, Decoration)? in
      let lower = byteOffset(ofUTF16: decoration.range.lowerBound)
      let upper = byteOffset(ofUTF16: decoration.range.upperBound)
      return lower < upper ? (lower..<upper, decoration) : nil
    }
    let selection = isFocused ? edit.selection : 0..<0
    guard !selection.isEmpty || !decorated.isEmpty else {
      return shown.content.isEmpty
        ? [] : [(shown.column, String(shown.content), styles.value)]
    }
    var cuts: Set<Int> = [shown.range.lowerBound, shown.range.upperBound]
    for range in decorated.map(\.0) + [selection] {
      cuts.formUnion([range.lowerBound, range.upperBound].filter(shown.range.contains))
    }
    let bounds = cuts.sorted()
    return zip(bounds, bounds.dropFirst()).compactMap { lower, upper in
      let part = layout.drawn(lower..<upper)
      let drawn = !decorated.contains { !$1.isDrawn && $0.contains(lower) }
      guard drawn, !part.text.isEmpty else {
        return nil
      }
      let style =
        selection.contains(lower)
        ? styles.selection
        : decorated.reduce(styles.value) {
          $1.0.contains(lower) ? $0.merging($1.1.style) : $0
        }
      return (part.column - edit.reveal.column, part.text, style)
    }
  }

  private func byteOffset(ofUTF16 offset: Int) -> Int {
    TextEntry.byteOffset(ofUTF16: offset, in: layout.text)
  }
}
