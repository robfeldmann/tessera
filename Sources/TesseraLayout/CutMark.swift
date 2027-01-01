import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The mark of a cut column, drawn over what the column drew: the ellipsis (`~` in the
/// ASCII charset) right after the text of the last row that has text, as `Text` marks a
/// cut. When that text fills the row, the mark replaces its last grapheme, and a wide
/// grapheme at the cut gives up both its cells to it. A grapheme that stands alone there,
/// such as a count of one digit, says more than the mark and stays. Text that ends in the
/// mark, because it is cut itself, gets no second one. The mark takes the style of the cell
/// it follows and is never drawn alone in a gap row. It reads the cells of the
/// column's bounds as they stand, so glyphs drawn behind the column count as its text, and a
/// cut column inside another cut column draws a mark of its own beside the outer one's.
///
/// A column in a row holds it after its children and lays it over them, so its frame overlaps
/// theirs by contract; the harness's `siblings-disjoint` check lists it as an overlay. A host
/// that lays the column out marks its own cuts, so the mark is not described.
package struct _CutMark: Equatable, _LayoutMark {
  package typealias Body = Never

  package init() {}

  /// Whether the text that ends at `column` has a grapheme before its last.
  private static func isWord(
    endingAt column: Int, row: Int, in region: borrowing RenderRegion
  ) -> Bool {
    var before = column - 1
    while before >= 0,
      let cell = region.cell(at: TerminalPosition(column: before, row: row))
    {
      if case .continuation = cell.content {
        before -= 1
        continue
      }
      return isText(cell)
    }
    return false
  }

  private static func isText(_ cell: Cell) -> Bool {
    switch cell.content {
    case .grapheme(let grapheme):
      return grapheme.contains { !$0.isWhitespace }
    case .blank, .continuation, .raw:
      return false
    }
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let mark = environment.charset == .ascii ? "~" : "…"
    for row in stride(from: size.rows - 1, through: 0, by: -1) {
      guard
        let column = (0..<size.columns).last(where: {
          region.cell(at: TerminalPosition(column: $0, row: row)).map(Self.isText)
            ?? false
        })
      else {
        continue
      }
      let last = region.cell(at: TerminalPosition(column: column, row: row))
      if case .grapheme(let grapheme)? = last?.content, String(grapheme) == mark {
        return
      }
      let after = column + (last?.width ?? 1)
      guard after < size.columns || Self.isWord(endingAt: column, row: row, in: region)
      else {
        return
      }
      var style = last?.style ?? Style()
      // The mark is text: it ends no fill.
      style.fillEnd = nil
      region.write(
        mark,
        at: TerminalPosition(column: after < size.columns ? after : column, row: row),
        style: style
      )
      return
    }
  }
}
