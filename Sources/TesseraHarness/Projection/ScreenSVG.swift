import TesseraTerminalSnapshotSupport

/// A screen drawn as an SVG picture, the same bytes every time for the same screen.
///
/// The picture holds nothing the host supplies: a cell is 10 by 20 units, there are no
/// timestamps or ids, and attributes come in a fixed order. Whatever fills its cell is
/// drawn as geometry on the cell grid, so a viewer's font cannot move it: a background is
/// a rectangle, and a box-drawing line, a block, a half-block cap, a scroll mark, a shade,
/// and an underline are rectangles whose edges are whole units of the cells they fill,
/// merged where neighbours touch so no seam shows between them (see ``CellGeometry``). A
/// rounded corner, a diagonal, and a Powerline separator are paths from cell edge to cell
/// edge. These shapes are the same in any converter.
///
/// A page often shows a picture smaller than it was drawn. Backgrounds and blocks, thin ones
/// too, are drawn with crisp edges, so that no seam shows between neighbours at any scale.
/// Crisp edges would round a thin rule to no pixels at all, so box-drawing lines and
/// underlines are drawn with anti-aliasing instead: they turn fainter as the picture
/// shrinks, and never vanish.
///
/// Every other glyph is text. Each word of ASCII, which is a stretch of glyphs with no
/// space between them, is a `<text>` element that starts on the column of its first glyph
/// and has the `textLength` of its cells, and so is each glyph outside ASCII: a viewer
/// that lacks one of them draws a box for it alone, and one that ignores `textLength`
/// drifts no further than a word. The font size makes the first fonts in the stack
/// advance one cell, so a viewer that has them draws each letter in its cell even if it
/// ignores `textLength` (`rsvg-convert` does). A wide glyph, an astral one, or a grapheme
/// of several scalars is a `<text>` of its own with a `textLength` of its cells. The
/// shapes of the letters, and of the glyphs outside the geometry, are those of whichever
/// font the viewer picks from the names in the stack.
///
/// A cell is drawn in the colours the terminal shows it in: RGB as it is, an indexed colour
/// through the theme's ``TerminalTheme/palette`` (the 16 ANSI colours) or xterm's 6×6×6 cube
/// and 24 greys, and the default colours as the theme's foreground and background. Under `theme=probe` that is the colour each role resolved to, so a person
/// can tell the roles apart in the picture. A dim cell and a shade are the foreground
/// mixed into the cell's background.
enum ScreenSVG {
  /// A glyph of a run and the column of its cell.
  private struct Glyph {
    var column: Int
    var character: Character
  }

  /// A run of cells in one row that share a style.
  private struct Run {
    var column: Int
    var columns: Int
    var glyphs: [Glyph]
    var cell: RenderedCell
    /// Whether the run is one glyph that is wide or is not a single UTF-16 unit.
    var isSingleGlyph: Bool
  }

  /// Rectangles of the same kind, by colour, merged where they touch when written.
  private struct Layer {
    private var colors: [String] = []
    private var rects: [String: [CellRect]] = [:]

    var isEmpty: Bool { colors.isEmpty }

    /// One `<rect>` element for each rectangle left after merging, a colour at a time, in
    /// the order the colours first appeared.
    var elements: [String] {
      colors.flatMap { color in
        Self.merged(rects[color] ?? []).map { rect in
          "<rect x=\"\(ScreenSVG.number(rect.minX))\" y=\"\(ScreenSVG.number(rect.minY))\" "
            + "width=\"\(ScreenSVG.number(rect.maxX - rect.minX))\" "
            + "height=\"\(ScreenSVG.number(rect.maxY - rect.minY))\" fill=\"\(color)\"/>"
        }
      }
    }

    /// `rects` with each pair that has the same top and bottom and touches or overlaps
    /// side to side made one, then each that has the same sides and touches above or
    /// below. A line of border cells becomes one rectangle, so the renderer has no
    /// edge between them to blend.
    private static func merged(_ rects: [CellRect]) -> [CellRect] {
      var across: [CellRect] = []
      for rect in rects.sorted(by: {
        ($0.minY, $0.maxY, $0.minX) < ($1.minY, $1.maxY, $1.minX)
      }) {
        if var last = across.last, last.minY == rect.minY, last.maxY == rect.maxY,
          rect.minX <= last.maxX
        {
          last.maxX = max(last.maxX, rect.maxX)
          across[across.count - 1] = last
        } else {
          across.append(rect)
        }
      }
      var down: [CellRect] = []
      for rect in across.sorted(by: {
        ($0.minX, $0.maxX, $0.minY) < ($1.minX, $1.maxX, $1.minY)
      }) {
        if var last = down.last, last.minX == rect.minX, last.maxX == rect.maxX,
          rect.minY <= last.maxY
        {
          last.maxY = max(last.maxY, rect.maxY)
          down[down.count - 1] = last
        } else {
          down.append(rect)
        }
      }
      return down.sorted { ($0.minY, $0.minX) < ($1.minY, $1.minX) }
    }

    mutating func add(_ rect: CellRect, color: String) {
      if rects[color] == nil {
        colors.append(color)
      }
      rects[color, default: []].append(rect)
    }
  }

  /// The width of a cell, in SVG units.
  static let cellWidth = 10

  /// The height of a cell, in SVG units.
  static let cellHeight = 20

  /// The fonts the picture asks for, in order: the monospace fonts that macOS, Windows,
  /// and common Linux distributions ship, then whatever the viewer calls monospace.
  /// Consolas, which advances 0.55 of its size, comes after the fonts that advance 0.6.
  static let fontFamily =
    "Menlo, 'DejaVu Sans Mono', 'Liberation Mono', 'Courier New', Consolas, monospace"

  /// The font size, in units, at which Menlo and DejaVu Sans Mono, which advance 0.602 of
  /// their size, advance one cell; Liberation Mono and Courier New, which advance 0.6, come
  /// within a hundredth of one.
  static let fontSize = "16.61"

  /// The picture of `screen`, drawn in `theme`'s colours.
  static func text(of screen: ScreenGrid, theme: TerminalTheme) -> String {
    let width = screen.columns * cellWidth
    let height = screen.rows.count * cellHeight
    var backgrounds = Layer()
    var inks = Layer()
    var rules = Layer()
    var curves: [String] = []
    var texts: [String] = []
    for (row, cells) in screen.rows.enumerated() {
      for run in runs(of: cells) {
        let style = colors(of: run.cell, theme: theme)
        let origin = CellRect(
          minX: run.column * CellGeometry.width, minY: row * CellGeometry.height,
          maxX: (run.column + run.columns) * CellGeometry.width,
          maxY: (row + 1) * CellGeometry.height)
        if style.background != theme.background {
          backgrounds.add(origin, color: hex(style.background))
        }
        let ink = { (coverage: Int) -> String in
          hex(
            mix(
              style.foreground, over: style.background,
              percent: coverage * (run.cell.dim ? 60 : 100) / 100))
        }
        for rect in lineRects(of: run.cell, in: origin) {
          rules.add(rect, color: ink(100))
        }
        var glyphs: [Glyph] = []
        for glyph in run.glyphs {
          let scalars = glyph.character.unicodeScalars
          if !run.isSingleGlyph, let scalar = scalars.first, scalars.count == 1,
            let drawing = CellGeometry.drawing(of: scalar)
          {
            let dx = glyph.column * CellGeometry.width
            let isRule = (0x2500...0x257F).contains(scalar.value)
            for piece in drawing.inks {
              let rect = piece.rect.offset(dx: dx, dy: origin.minY)
              if isRule {
                rules.add(rect, color: ink(piece.coverage))
              } else {
                inks.add(rect, color: ink(piece.coverage))
              }
            }
            for curve in drawing.curves {
              curves.append(
                curveElement(
                  curve, x: glyph.column * cellWidth, y: row * cellHeight, color: ink(100)
                ))
            }
          } else if glyph.character != " " {
            glyphs.append(glyph)
          }
        }
        if !glyphs.isEmpty {
          texts += textElements(
            glyphs, of: run, color: hex(style.foreground), y: row * cellHeight + 15)
        }
      }
    }
    var lines = [
      "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\" "
        + "viewBox=\"0 0 \(width) \(height)\" font-family=\"\(fontFamily)\" font-size=\"\(fontSize)\">",
      "<rect width=\"\(width)\" height=\"\(height)\" fill=\"\(hex(theme.background))\"/>",
    ]
    if !backgrounds.isEmpty || !inks.isEmpty {
      lines.append("<g shape-rendering=\"crispEdges\">")
      lines += backgrounds.elements
      lines += inks.elements
      lines.append("</g>")
    }
    lines += rules.elements
    lines += curves
    lines += texts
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
          last.glyphs.append(Glyph(column: column, character: gridCell.cell.character))
        }
        runs[runs.count - 1] = last
      } else {
        runs.append(
          Run(
            column: column, columns: 1,
            glyphs: gridCell.isContinuation
              ? [] : [Glyph(column: column, character: gridCell.cell.character)],
            cell: gridCell.cell, isSingleGlyph: isSingleGlyph))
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

  /// The rectangles of `cell`'s underline and strikethrough across `area`, which is the
  /// run's cells. They are on whole units of the cell grid, like every other shape that
  /// fills a cell: the underline is the 17th to 18th unit of the cell's 20, a double one
  /// the 16th and 18th, and the strikethrough the 10th, through the middle of the
  /// lowercase letters. A curly underline is drawn as a straight single one.
  private static func lineRects(of cell: RenderedCell, in area: CellRect) -> [CellRect] {
    var rects: [CellRect] = []
    func band(_ top: Int, _ bottom: Int) -> CellRect {
      CellRect(
        minX: area.minX, minY: area.minY + top, maxX: area.maxX, maxY: area.minY + bottom)
    }
    let columns = (area.maxX - area.minX) / CellGeometry.width
    switch cell.underlineStyle {
    case .none:
      break
    case .single, .curly:
      rects.append(band(1_700, 1_800))
    case .double:
      rects += [band(1_600, 1_700), band(1_800, 1_900)]
    case .dashed:
      let drawing = CellGeometry.dashes(horizontal: true, count: 2, thickness: 100)
      rects += (0..<columns).flatMap { column in
        drawing.inks.map {
          $0.rect.offset(dx: area.minX + column * CellGeometry.width, dy: area.minY + 800)
        }
      }
    case .dotted:
      rects += (0..<columns * 5).map { dot in
        CellRect(
          minX: area.minX + dot * 200, minY: area.minY + 1_700,
          maxX: area.minX + dot * 200 + 100, maxY: area.minY + 1_800)
      }
    }
    if cell.strikethrough {
      rects.append(band(1_000, 1_100))
    }
    return rects
  }

  /// `ink` mixed into `background`, `percent` of it.
  private static func mix(
    _ ink: TerminalTheme.RGB, over background: TerminalTheme.RGB, percent: Int
  ) -> TerminalTheme.RGB {
    func channel(_ ink: UInt8, _ background: UInt8) -> UInt8 {
      UInt8((Int(ink) * percent + Int(background) * (100 - percent) + 50) / 100)
    }
    return TerminalTheme.RGB(
      channel(ink.red, background.red), channel(ink.green, background.green),
      channel(ink.blue, background.blue))
  }

  /// The colours a cell is drawn in, with `reverse` applied.
  private static func colors(
    of cell: RenderedCell,
    theme: TerminalTheme
  ) -> (foreground: TerminalTheme.RGB, background: TerminalTheme.RGB) {
    let foreground = resolve(cell.foreground, theme: theme) ?? theme.foreground
    let background = resolve(cell.background, theme: theme) ?? theme.background
    return cell.reverse ? (background, foreground) : (foreground, background)
  }

  /// The RGB of `color`, or `nil` for the theme's default.
  static func resolve(
    _ color: RenderedColor, theme: TerminalTheme
  ) -> TerminalTheme.RGB? {
    switch color {
    case .default:
      return nil
    case .rgb(let red, let green, let blue):
      return TerminalTheme.RGB(red, green, blue)
    case .indexed(let index) where index < 16:
      return theme.palette[Int(index)]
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

  /// The `<text>` elements of `glyphs`, which are the text glyphs of `run`: one for each
  /// word of ASCII, one for each glyph outside it, and one for a wide or composed glyph.
  /// Each is placed by the column of its first glyph and, when it has more than one cell,
  /// given the `textLength` of its cells.
  private static func textElements(
    _ glyphs: [Glyph], of run: Run, color: String, y: Int
  ) -> [String] {
    var words: [[Glyph]] = []
    for glyph in glyphs {
      if !run.isSingleGlyph, glyph.character.isASCII,
        let last = words.last?.last, last.character.isASCII,
        glyph.column == last.column + 1
      {
        words[words.count - 1].append(glyph)
      } else {
        words.append([glyph])
      }
    }
    return words.map { word in
      let columns = run.isSingleGlyph ? run.columns : word.count
      var element = "<text x=\"\(word[0].column * cellWidth)\" y=\"\(y)\""
      if columns > 1 {
        element += " textLength=\"\(columns * cellWidth)\""
      }
      element += " fill=\"\(color)\""
      if run.cell.bold {
        element += " font-weight=\"bold\""
      }
      if run.cell.italic {
        element += " font-style=\"italic\""
      }
      if run.cell.dim {
        element += " opacity=\"0.6\""
      }
      return element + ">\(escaped(String(word.map(\.character))))</text>"
    }
  }

  /// The path that draws `curve` in the cell whose top-left corner is at `x`, `y`.
  private static func curveElement(
    _ curve: CellGeometry.Curve, x: Int, y: Int, color: String
  ) -> String {
    let right = x + cellWidth
    let bottom = y + cellHeight
    let middle = y + cellHeight / 2
    func stroke(_ path: String) -> String {
      "<path d=\"\(path)\" fill=\"none\" stroke=\"\(color)\"/>"
    }
    func fill(_ path: String) -> String {
      "<path d=\"\(path)\" fill=\"\(color)\"/>"
    }
    // The arcs run along the light strokes, which are the whole unit before the cell's
    // centre: the vertical one at 4.5 and the horizontal one at 9.5.
    let lineX = x * 100 + 450
    let lineY = y * 100 + 950
    let r = 450
    func n(_ hundredths: Int) -> String { number(hundredths) }
    // The straight parts of a corner are rectangles in the geometry, so the path is the
    // quarter circle alone, from the end of the vertical part to the start of the
    // horizontal one.
    func arc(vertical edge: Int, horizontal end: Int, sweep: Int) -> String {
      let turn = edge > lineY ? lineY + r : lineY - r
      let side = end > lineX ? lineX + r : lineX - r
      return stroke(
        "M\(n(lineX)) \(n(turn))A\(n(r)) \(n(r)) 0 0 \(sweep) \(n(side)) \(n(lineY))")
    }
    switch curve {
    case .arc(.downRight):
      return arc(vertical: bottom * 100, horizontal: right * 100, sweep: 1)
    case .arc(.downLeft):
      return arc(vertical: bottom * 100, horizontal: x * 100, sweep: 0)
    case .arc(.upLeft):
      return arc(vertical: y * 100, horizontal: x * 100, sweep: 1)
    case .arc(.upRight):
      return arc(vertical: y * 100, horizontal: right * 100, sweep: 0)
    case .diagonal(let rising):
      return stroke(
        rising ? "M\(x) \(bottom)L\(right) \(y)" : "M\(x) \(y)L\(right) \(bottom)")
    case .separator(.triangleRight):
      return fill("M\(x) \(y)L\(right) \(middle)L\(x) \(bottom)Z")
    case .separator(.triangleLeft):
      return fill("M\(right) \(y)L\(x) \(middle)L\(right) \(bottom)Z")
    case .separator(.roundRight):
      return fill("M\(x) \(y)A\(cellHeight / 2) \(cellHeight / 2) 0 0 1 \(x) \(bottom)Z")
    case .separator(.roundLeft):
      return fill(
        "M\(right) \(y)A\(cellHeight / 2) \(cellHeight / 2) 0 0 0 \(right) \(bottom)Z")
    case .separatorOutline(.triangleRight):
      return stroke("M\(x) \(y)L\(right) \(middle)L\(x) \(bottom)")
    case .separatorOutline(.triangleLeft):
      return stroke("M\(right) \(y)L\(x) \(middle)L\(right) \(bottom)")
    case .separatorOutline(.roundRight):
      return stroke("M\(x) \(y)A\(cellHeight / 2) \(cellHeight / 2) 0 0 1 \(x) \(bottom)")
    case .separatorOutline(.roundLeft):
      return stroke(
        "M\(right) \(y)A\(cellHeight / 2) \(cellHeight / 2) 0 0 0 \(right) \(bottom)")
    }
  }

  /// `hundredths` of a unit as a decimal with no trailing zeros: 1250 is `12.5`.
  static func number(_ hundredths: Int) -> String {
    let fraction = hundredths % 100
    if fraction == 0 {
      return String(hundredths / 100)
    }
    let digits =
      fraction.isMultiple(of: 10)
      ? "\(fraction / 10)" : (fraction < 10 ? "0\(fraction)" : "\(fraction)")
    return "\(hundredths / 100).\(digits)"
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
