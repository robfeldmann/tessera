import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The screen `app` shows in `rows` rows. Under them the app holds one row more, for a
/// field that takes the focus from a drawn view that is not to have it: unless the view
/// `isFocused`, Tab gives the focus to that field, and the screen leaves its row out.
@MainActor
func fenceScreen<App: Application>(
  of app: @escaping @MainActor () -> App, columns: Int, rows: Int, isFocused: Bool,
  profile: TerminalProfile
) async throws -> ScreenGrid {
  var screen = try await listScreen(
    of: app, columns: columns, rows: rows + 1, profile: profile,
    keys: isFocused ? [] : [.key(Key(code: .tab))])
  screen.rows.removeLast()
  return screen
}

/// A run of `text` in the styles of `tokens`.
func tokenSpan(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

extension ScreenGrid {
  /// Draws the terminal's cursor in reverse where it stands, over both columns of a wide
  /// character, as a page's grids draw it.
  mutating func drawCursor() {
    let next = cursor.column + 1
    rows[cursor.row][cursor.column].cell.drawCursor()
    if next < rows[cursor.row].count, rows[cursor.row][next].isContinuation {
      rows[cursor.row][next].cell.drawCursor()
    }
  }
}

extension RenderedCell {
  /// Covers the cell with the terminal's cursor, which paints over the cell's own style.
  fileprivate mutating func drawCursor() {
    self = Self(
      character: character, foreground: .default, background: .default, bold: false,
      dim: false, italic: false, reverse: true, strikethrough: false)
  }
}

extension Wireframe {
  /// The rows `range` of the wireframe, as one of their own.
  func slice(_ range: Range<Int>) -> Self {
    func rows(of all: [String]) -> [String] {
      range.map { all.indices.contains($0) ? all[$0] : "" }
    }
    var slice = self
    slice.rows = rows(of: self.rows)
    if let styled {
      slice.styled?.rows = rows(of: styled.rows)
    }
    if let monochrome {
      slice.monochrome?.rows = rows(of: monochrome.rows)
    }
    return slice
  }
}
