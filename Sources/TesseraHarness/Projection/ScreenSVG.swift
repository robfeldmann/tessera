import TesseraTerminalSnapshotSupport

/// A screen drawn as an SVG picture, the same bytes every time for the same screen.
///
/// The picture holds nothing the host supplies: a cell is 10 by 20 units, each run of cells
/// that share a style is one `<text>` element whose `textLength` fixes its width, the font is
/// the generic `monospace`, there are no timestamps or ids, and attributes come in a fixed
/// order. A glyph lands in its own column whatever the font's metrics: a run of single-unit
/// glyphs that are not all ASCII lists the column of each, and a wide glyph, an astral one,
/// or a grapheme of several scalars is a run of its own, placed by its column. Only the
/// glyph shapes depend on the host's font.
///
/// A cell is drawn in the colours the terminal shows it in: RGB as it is, an indexed colour
/// through xterm's default palette (``TerminalTheme/palette`` for the 16 ANSI colours, then
/// the 6×6×6 cube and the 24 greys), and the default colours as the theme's foreground and
/// background. Under `theme=probe` that is the colour each role resolved to, so a person
/// can tell the roles apart in the picture.
enum ScreenSVG {
  /// A run of cells in one row that share a style.
  private struct Run {
    var column: Int
    var columns: Int
    var text: String
    var cell: RenderedCell
    /// The column of each glyph, for a run whose glyphs the font could misplace.
    var glyphColumns: [Int]
    /// Whether the run is one glyph that is wide or is not a single UTF-16 unit.
    var isSingleGlyph: Bool
  }

  /// The width of a cell, in SVG units.
  static let cellWidth = 10

  /// The height of a cell, in SVG units.
  static let cellHeight = 20

  /// The picture of `screen`, drawn on `theme`'s default colours.
  static func text(of screen: ScreenGrid, theme: TerminalTheme) -> String {
    let defaults = (foreground: theme.foreground, background: theme.background)
    let width = screen.columns * cellWidth
    let height = screen.rows.count * cellHeight
    var lines = [
      "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\" "
        + "viewBox=\"0 0 \(width) \(height)\" font-family=\"monospace\" font-size=\"16\">",
      "<rect width=\"\(width)\" height=\"\(height)\" fill=\"\(hex(defaults.background))\"/>",
    ]
    for (row, cells) in screen.rows.enumerated() {
      for run in runs(of: cells) {
        let style = colors(of: run.cell, defaults: defaults)
        let x = run.column * cellWidth
        let y = row * cellHeight
        if style.background != defaults.background {
          lines.append(
            "<rect x=\"\(x)\" y=\"\(y)\" width=\"\(run.columns * cellWidth)\" "
              + "height=\"\(cellHeight)\" fill=\"\(hex(style.background))\"/>")
        }
        guard run.text.contains(where: { $0 != " " }) || hasLine(run.cell) else {
          continue
        }
        lines.append(textElement(run, style: style, x: x, y: y + 15))
      }
    }
    lines.append("</svg>")
    return lines.joined(separator: "\n") + "\n"
  }

  /// The row's runs, breaking at a change of style and around each glyph that is wide or
  /// is not one UTF-16 unit.
  private static func runs(of cells: [ScreenGrid.GridCell]) -> [Run] {
    var runs: [Run] = []
    for (column, gridCell) in cells.enumerated() {
      let isWide = column + 1 < cells.count && cells[column + 1].isContinuation
      let isSingleGlyph = isWide || gridCell.cell.character.utf16.count != 1
      if var last = runs.last, sameStyle(last.cell, gridCell.cell),
        gridCell.isContinuation || (!last.isSingleGlyph && !isSingleGlyph)
      {
        last.columns += 1
        if !gridCell.isContinuation {
          last.text.append(gridCell.cell.character)
          last.glyphColumns.append(column)
        }
        runs[runs.count - 1] = last
      } else {
        runs.append(
          Run(
            column: column, columns: 1,
            text: gridCell.isContinuation ? "" : String(gridCell.cell.character),
            cell: gridCell.cell, glyphColumns: gridCell.isContinuation ? [] : [column],
            isSingleGlyph: isSingleGlyph))
      }
    }
    return runs
  }

  private static func sameStyle(_ left: RenderedCell, _ right: RenderedCell) -> Bool {
    left.foreground == right.foreground && left.background == right.background
      && left.bold == right.bold && left.dim == right.dim && left.italic == right.italic
      && left.reverse == right.reverse && left.strikethrough == right.strikethrough
      && left.underlineStyle == right.underlineStyle
  }

  private static func hasLine(_ cell: RenderedCell) -> Bool {
    cell.underlineStyle != .none || cell.strikethrough
  }

  /// The colours a cell is drawn in, with `reverse` applied.
  private static func colors(
    of cell: RenderedCell,
    defaults: (foreground: TerminalTheme.RGB, background: TerminalTheme.RGB)
  ) -> (foreground: TerminalTheme.RGB, background: TerminalTheme.RGB) {
    let foreground = resolve(cell.foreground) ?? defaults.foreground
    let background = resolve(cell.background) ?? defaults.background
    return cell.reverse ? (background, foreground) : (foreground, background)
  }

  /// The RGB of `color`, or `nil` for the theme's default.
  static func resolve(_ color: RenderedColor) -> TerminalTheme.RGB? {
    switch color {
    case .default:
      return nil
    case .rgb(let red, let green, let blue):
      return TerminalTheme.RGB(red, green, blue)
    case .indexed(let index) where index < 16:
      return TerminalTheme.palette[Int(index)]
    case .indexed(let index) where index < 232:
      let value = Int(index) - 16
      let levels = [0, 95, 135, 175, 215, 255].map(UInt8.init)
      return TerminalTheme.RGB(
        levels[value / 36], levels[value / 6 % 6], levels[value % 6])
    case .indexed(let index):
      let gray = UInt8(8 + 10 * (Int(index) - 232))
      return TerminalTheme.RGB(gray, gray, gray)
    }
  }

  private static func textElement(
    _ run: Run,
    style: (foreground: TerminalTheme.RGB, background: TerminalTheme.RGB),
    x: Int, y: Int
  ) -> String {
    let positions =
      run.isSingleGlyph || run.text.allSatisfy(\.isASCII)
      ? "\(x)" : run.glyphColumns.map { String($0 * cellWidth) }.joined(separator: " ")
    var element =
      "<text x=\"\(positions)\" y=\"\(y)\" textLength=\"\(run.columns * cellWidth)\" "
      + "lengthAdjust=\"spacing\" xml:space=\"preserve\" fill=\"\(hex(style.foreground))\""
    if run.cell.bold {
      element += " font-weight=\"bold\""
    }
    if run.cell.italic {
      element += " font-style=\"italic\""
    }
    if run.cell.dim {
      element += " opacity=\"0.6\""
    }
    var decorations: [String] = []
    if run.cell.underlineStyle != .none {
      decorations.append("underline")
    }
    if run.cell.strikethrough {
      decorations.append("line-through")
    }
    if !decorations.isEmpty {
      element += " text-decoration=\"\(decorations.joined(separator: " "))\""
    }
    return element + ">\(escaped(run.text))</text>"
  }

  private static func escaped(_ text: String) -> String {
    var result = ""
    for character in text {
      switch character {
      case "&": result += "&amp;"
      case "<": result += "&lt;"
      case ">": result += "&gt;"
      default: result.append(character)
      }
    }
    return result
  }

  private static func hex(_ color: TerminalTheme.RGB) -> String {
    "#" + [color.red, color.green, color.blue].map(hexByte).joined()
  }

  private static func hexByte(_ byte: UInt8) -> String {
    let digits = Array("0123456789abcdef")
    return String([digits[Int(byte >> 4)], digits[Int(byte & 15)]])
  }
}
