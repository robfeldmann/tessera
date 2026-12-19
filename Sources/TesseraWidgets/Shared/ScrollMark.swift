import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The scroll mark of a collection that scrolls its rows, a list or a table: a thumb on a
/// track, one cell wide, beside the rows in view.
struct ScrollMark: Equatable, LeafView {
  var thumb: ScrollThumb

  /// The cell of the mark at `row` of its track, drawn in `charset`: the thumb `█` in
  /// `accent`, the track `│` in `border`, or `#` and `|` in ASCII.
  static func cell(_ row: Int, of thumb: ScrollThumb, in environment: EnvironmentValues)
    -> (text: String, style: Style)
  {
    let isASCII = environment.charset == .ascii
    let isThumb = (thumb.start..<(thumb.start + thumb.length)).contains(row)
    return (
      isThumb ? (isASCII ? "#" : "█") : (isASCII ? "|" : "│"),
      environment.styleRoles[isThumb ? .accent : .border]
    )
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: proposal.height ?? thumb.start + thumb.length)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    for row in 0..<region.bounds.size.rows {
      let cell = Self.cell(row, of: thumb, in: environment)
      region.write(
        cell.text, at: TerminalPosition(column: 0, row: row), style: cell.style)
    }
  }
}
