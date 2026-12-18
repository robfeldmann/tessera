import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A run of text in one style.
struct RowRun: Equatable, Sendable {
  var text: String
  var style: Style
}

/// One cell's grapheme and the style it draws in; a grapheme that takes two cells is
/// followed by no entry of its own, its width says so.
struct RowCell: Equatable, Sendable {
  var character: Character
  var style: Style

  var width: Int {
    max(Cell(character: character).width, 0)
  }
}

/// How a cell's text is cut when it is wider than its room.
enum RowCut: Equatable, Sendable {
  case end
  case middle
  case start
}

/// A row of a data kind: runs of text left to right, each in a style.
struct RowLine: Equatable, Sendable {
  var runs: [RowRun] = []

  /// The row's graphemes, each with its style.
  var cells: [RowCell] {
    runs.flatMap { run in run.text.map { RowCell(character: $0, style: run.style) } }
  }

  /// The cells the row takes.
  var width: Int {
    runs.reduce(0) { $0 + dataCellWidth(of: $1.text) }
  }

  init(_ runs: [RowRun] = []) {
    self.runs = runs.filter { !$0.text.isEmpty }
  }

  init(cells: [RowCell]) {
    var runs: [RowRun] = []
    for cell in cells {
      if let last = runs.last, last.style == cell.style {
        runs[runs.count - 1].text.append(cell.character)
      } else {
        runs.append(RowRun(text: String(cell.character), style: cell.style))
      }
    }
    self.runs = runs
  }

  private static func prefix(of cells: [RowCell], fitting room: Int) -> [RowCell] {
    var kept: [RowCell] = []
    var used = 0
    for cell in cells {
      guard used + cell.width <= room else {
        break
      }
      kept.append(cell)
      used += cell.width
    }
    return kept
  }

  private static func suffix(of cells: [RowCell], fitting room: Int) -> [RowCell] {
    var kept: [RowCell] = []
    var used = 0
    for cell in cells.reversed() {
      guard used + cell.width <= room else {
        break
      }
      kept.append(cell)
      used += cell.width
    }
    return kept.reversed()
  }

  mutating func append(_ text: String, _ style: Style = Style()) {
    guard !text.isEmpty else {
      return
    }
    if let last = runs.last, last.style == style {
      runs[runs.count - 1].text += text
    } else {
      runs.append(RowRun(text: text, style: style))
    }
  }

  mutating func append(_ line: Self) {
    for run in line.runs {
      append(run.text, run.style)
    }
  }

  /// This row with blanks after it up to `width` cells.
  func padded(to width: Int, style: Style = Style()) -> Self {
    var line = self
    line.append(String(repeating: " ", count: max(width - self.width, 0)), style)
    return line
  }

  /// This row cut to its first `width` cells, a grapheme that would straddle the edge
  /// replaced by a blank.
  func cropped(to width: Int) -> Self {
    guard self.width > width else {
      return self
    }
    var kept: [RowCell] = []
    var used = 0
    for cell in cells {
      guard used + cell.width <= width else {
        break
      }
      kept.append(cell)
      used += cell.width
    }
    return Self(cells: kept).padded(to: width)
  }

  /// This row cut to `width` cells with `mark` standing where the text was cut.
  func truncated(to width: Int, mark: String, cut: RowCut = .end) -> Self {
    guard self.width > width else {
      return self
    }
    guard width > 0 else {
      return Self()
    }
    let markWidth = dataCellWidth(of: mark)
    let room = width - markWidth
    guard room >= 0 else {
      return cropped(to: width)
    }
    let cells = self.cells
    let style = cells.first?.style ?? Style()
    let markCells = mark.map { RowCell(character: $0, style: style) }
    switch cut {
    case .end:
      return Self(cells: Self.prefix(of: cells, fitting: room) + markCells)
        .padded(to: width)
    case .start:
      return Self(cells: markCells + Self.suffix(of: cells, fitting: room)).padded(
        to: width)
    case .middle:
      let head = Self.prefix(of: cells, fitting: (room + 1) / 2)
      let tail = Self.suffix(of: cells, fitting: room / 2)
      return Self(cells: head + markCells + tail).padded(to: width)
    }
  }

  /// This row with `fill` under every cell from `column` on, and blanks in the fill up to
  /// `width` cells.
  func filled(_ fill: Style, from column: Int, to width: Int) -> Self {
    var before: [RowCell] = []
    var after: [RowCell] = []
    var used = 0
    for cell in cells {
      if used < column {
        before.append(cell)
      } else {
        after.append(RowCell(character: cell.character, style: fill.merging(cell.style)))
      }
      used += cell.width
    }
    var line = Self(cells: before)
    line.append(Self(cells: after))
    return line.padded(to: width, style: fill)
  }
}

/// The cells `text` takes.
func dataCellWidth(of text: String) -> Int {
  text.reduce(0) { $0 + max(Cell(character: $1).width, 0) }
}

/// What a leaf of rows draws: the rows it makes at a width, from the kind's props and the
/// state it is drawn in.
protocol RowsDrawing: Equatable, Sendable {
  /// The width the rows take when no width is offered.
  func naturalWidth(in environment: EnvironmentValues) -> Int

  /// The rows at `width` cells.
  func lines(width: Int, in environment: EnvironmentValues) -> [RowLine]
}

/// Rows of styled text drawn in the cells a data kind is given; it takes the width it is
/// offered and as many rows as its drawing makes.
struct RowsLeaf<Drawing: RowsDrawing>: Equatable, LeafView {
  typealias Body = Never

  let drawing: Drawing

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let width = proposal.width ?? drawing.naturalWidth(in: environment)
    return TerminalSize(
      columns: width, rows: drawing.lines(width: width, in: environment).count)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let lines = drawing.lines(width: size.columns, in: environment)
    for (row, line) in lines.enumerated() where row < size.rows {
      var column = 0
      for run in line.runs {
        region.write(
          run.text, at: TerminalPosition(column: column, row: row), style: run.style)
        column += dataCellWidth(of: run.text)
      }
    }
  }
}

// MARK: - Spans

extension TextSpan {
  private static func withoutPrivateUse(_ text: String, in charset: Charset) -> String {
    guard charset != .nerdFont,
      text.unicodeScalars.contains(where: { (0xE000...0xF8FF).contains($0.value) })
    else {
      return text
    }
    var scalars = String.UnicodeScalarView()
    scalars.append(
      contentsOf: text.unicodeScalars.filter { !(0xE000...0xF8FF).contains($0.value) })
    return String(scalars)
  }

  /// This span's text as a data kind draws it in `base`: a keycap spelled, padded unless the charset is ASCII,, an
  /// icon followed by its gap, and a private-use character that no icon draws gone.
  func rowRuns(base: Style, in environment: EnvironmentValues) -> [RowRun] {
    let roles = environment.styleRoles
    let style =
      look != nil
      ? Style().merging(resolvedStyle(in: roles)) : base.merging(self.style)
    let charset = environment.charset
    switch form {
    case .keycap:
      let label = content.contains(" ") ? content : keycapLabel(content, in: charset)
      return [
        RowRun(text: charset == .ascii ? label : Keycap.padded(label), style: style)
      ]
    case .icon:
      guard let scalar = content.unicodeScalars.first else {
        return []
      }
      var glyph = content
      if let name = IconName(nerdFont: scalar) {
        let named = name.glyph(in: charset)
        glyph = named.endsInGap ? String(named.text.dropLast()) : named.text
      } else if charset != .nerdFont {
        glyph = ""
      }
      return glyph.isEmpty ? [] : [RowRun(text: glyph + " ", style: style)]
    case .path, nil:
      let text = Self.withoutPrivateUse(content, in: charset)
      return text.isEmpty ? [] : [RowRun(text: text, style: style)]
    }
  }

  /// The keys of a chord spelled in `charset`: glyphs side by side, or in ASCII words in
  /// lower case joined by a hyphen.
  private func keycapLabel(_ content: String, in charset: Charset) -> String {
    let keys = content.split(separator: "+", omittingEmptySubsequences: false)
      .map { KeyGlyph.label(String($0), in: charset) }
    return charset == .ascii
      ? keys.map { $0.lowercased() }.joined(separator: "-") : keys.joined()
  }
}

extension Spans {
  /// These spans as a row drawn in `base` unless a span says otherwise.
  func rowLine(base: Style, in environment: EnvironmentValues) -> RowLine {
    var line = RowLine()
    for run in runs {
      for piece in run.rowRuns(base: base, in: environment) {
        line.append(piece.text, piece.style)
      }
    }
    return line
  }
}

extension Charset {
  /// The mark a cut text ends in: one cell either way.
  var truncationMark: String {
    self == .ascii ? "~" : "…"
  }
}
