import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// A gauge's shape, the mark of the level it has reached and its texts, in the width there
/// is: its children are the shape, then the mark and the text it has.
///
/// The three stand in one row while the shape keeps its size and each line of the text
/// fits. Where they do not, the mark and the text go under the shape, the text wrapping
/// and ending in an ellipsis; beside a ring, which is one cell, the text wraps where it
/// stands while there are a few columns for it. With no second row the text is cut off with
/// an ellipsis first, then the shape shrinks, and the mark is the last to go.
struct GaugeLayout: Layout, Equatable {
  /// Where one child goes, from the top left, and the size it is offered.
  private struct Frame {
    var column = 0
    var row = 0
    var proposal: ProposedSize
  }

  let shape: BarShape
  let hasMark: Bool
  let hasText: Bool

  /// The shape's own width, `nil` for a bar, which takes what the others leave.
  private var width: Int? {
    switch shape {
    case .bar: nil
    case .grid(let grid): grid.width
    case .ring: 1
    }
  }

  /// The fewest cells the shape keeps before the text beside it is cut.
  private var least: Int {
    switch shape {
    case .bar(let bar): bar.minimum
    case .grid(let grid): min(grid.width, grid.steps ? BarLeaf.fewestCells : 7)
    case .ring: 1
    }
  }

  private var rows: Int {
    switch shape {
    case .bar(let bar): bar.rows
    case .grid(let grid): grid.rows
    case .ring: 1
    }
  }

  /// The rows of `height` the shape takes in `columns`: one where it is cut so far that
  /// it draws as a ring.
  private func shapeRows(columns: Int, height: Int) -> Int {
    switch shape {
    case .bar(let bar):
      return bar.content != .unknown && columns < BarLeaf.fewestCells ? 1 : height
    case .grid(let grid):
      let fitted = grid.fitted(columns: columns, rows: height)
      let isRing =
        fitted != grid && fitted.columns * fitted.rows < BarLeaf.fewestCells
      return isRing ? 1 : height
    case .ring:
      return 1
    }
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    var columns = 0
    var rows = 0
    for (frame, subview) in zip(frames(proposal, subviews), subviews) {
      guard let frame else {
        continue
      }
      let taken = subview.sizeThatFits(frame.proposal)
      columns = max(columns, frame.column + taken.columns)
      rows = max(rows, frame.row + taken.rows)
    }
    return TerminalSize(columns: columns, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let offered = ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    for (frame, subview) in zip(frames(offered, subviews), subviews) {
      // A child without a frame is offered nothing, so that it draws nothing.
      let frame = frame ?? Frame(proposal: ProposedSize(width: 0, height: 0))
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + frame.column,
          row: bounds.origin.row + frame.row),
        proposal: frame.proposal)
    }
  }

  /// A frame for each child, `nil` for one there is no room for.
  private func frames(_ proposal: ProposedSize, _ subviews: Subviews) -> [Frame?] {
    let mark = hasMark ? subviews[1].sizeThatFits(.unspecified).columns : 0
    let textWidth =
      hasText ? subviews[subviews.count - 1].sizeThatFits(.unspecified).columns : 0
    // Each with the blank before it.
    let markSpace = hasMark ? mark + 1 : 0
    let textSpace = hasText ? textWidth + 1 : 0
    let natural = width ?? least
    // A width of 0 asks how narrow the gauge goes before its parts give way: the shape
    // at its fewest cells, the mark and the text's ellipsis.
    let available =
      switch proposal.width {
      case nil: natural + markSpace + textSpace
      case 0: least + markSpace + (hasText ? 2 : 0)
      case let width?: width
      }
    let shownRows = max(min(rows, proposal.height ?? rows), 1)

    func shapeFrame(_ columns: Int, rows: Int) -> Frame {
      Frame(proposal: ProposedSize(width: columns, height: rows))
    }
    func markFrame(column: Int, row: Int) -> Frame {
      Frame(
        column: column, row: row, proposal: ProposedSize(width: mark, height: 1))
    }
    func textFrame(column: Int, row: Int, width: Int, height: Int?) -> Frame {
      Frame(
        column: column, row: row,
        proposal: ProposedSize(width: width, height: height))
    }
    /// The row of the shape, the mark and the text, each given its width; a width of 0
    /// leaves one out.
    func row(shape columns: Int, text: Int, textRows: Int? = 1) -> [Frame?] {
      var frames: [Frame?] = [
        columns > 0
          ? shapeFrame(columns, rows: shapeRows(columns: columns, height: shownRows))
          : nil
      ]
      var column = columns > 0 ? columns + 1 : 0
      if hasMark {
        frames.append(markFrame(column: column, row: 0))
        column += markSpace
      }
      if hasText {
        frames.append(
          text > 0
            ? textFrame(column: column, row: 0, width: text, height: textRows)
            : nil)
      }
      return frames
    }

    if natural + markSpace + textSpace <= available {
      // Rows to spare hold the later lines of a text that has them.
      return row(
        shape: width ?? available - markSpace - textSpace, text: textWidth,
        textRows: proposal.height)
    }
    guard hasText else {
      let columns = min(natural, available - markSpace)
      return row(shape: max(width == nil ? available - markSpace : columns, 0), text: 0)
    }
    if proposal.height.map({ $0 >= 2 }) ?? true {
      // A ring is narrow enough to keep the text beside it.
      let besideRing = 2 + markSpace
      if case .ring = shape, available - besideRing >= BarLeaf.fewestCells {
        return row(
          shape: 1, text: available - besideRing, textRows: proposal.height)
      }
      // The text goes under the shape, which keeps a row less than there is.
      let columns = min(width ?? available, available)
      let under = shapeRows(
        columns: columns,
        height: proposal.height.map { min(rows, $0 - 1) } ?? rows)
      var frames: [Frame?] = [shapeFrame(columns, rows: under)]
      var textColumn = 0
      var textRow = under
      if hasMark {
        frames.append(markFrame(column: 0, row: under))
        if markSpace < available {
          textColumn = markSpace
        } else {
          textRow += 1
        }
      }
      let left = proposal.height.map { $0 - textRow }
      let fits = available > 0 && left.map { $0 > 0 } ?? true
      frames.append(
        fits
          ? textFrame(
            column: textColumn, row: textRow, width: available - textColumn,
            height: left) : nil)
      return frames
    }
    // One row. The text gives way first, down to its ellipsis, then the shape.
    let room = available - markSpace
    var columns = max(least, min(width ?? least, room - textSpace))
    var text = room - columns - 1
    if text < 1 {
      columns = room - 2
      text = 1
    }
    if columns < 1 {
      columns = max(room, 0)
      text = 0
    }
    return row(shape: columns, text: text)
  }
}
