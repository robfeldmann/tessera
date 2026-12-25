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
    terminalCellWidth(of: String(character))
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
    runs.reduce(0) { $0 + cellWidth(of: $1.text) }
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
    let markWidth = cellWidth(of: mark)
    let room = width - markWidth
    guard room >= 0 else {
      return cropped(to: width)
    }
    let cells = self.cells
    var style = cells.first?.style ?? Style()
    // The mark is text: it ends no fill.
    style.fillEnd = nil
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

  /// This row with `change` merged over the style of every cell from `column` on.
  func restyled(_ change: Style, from column: Int) -> Self {
    var used = 0
    return Self(
      cells: cells.map { cell in
        defer { used += cell.width }
        guard used >= column else {
          return cell
        }
        return RowCell(character: cell.character, style: cell.style.merging(change))
      })
  }

  /// This row, `width` cells of it, on the fill of the row under the pointer; where the
  /// fill does not draw, as it is, its label being underlined.
  func hovered(to width: Int, roles: StyleRoles) -> Self {
    let fill = roles.hovered(Style())
    return fill == Style() ? self : filled(fill, from: 0, to: width)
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

// MARK: - Spans

extension TextSpan {
  /// The keys of a chord spelled in `charset`: glyphs side by side, or in ASCII names
  /// and lower case letters joined by a hyphen.
  fileprivate static func keycapLabel(
    _ content: String, in charset: Charset, wording: Wording
  ) -> String {
    let keys = content.split(separator: "+", omittingEmptySubsequences: false)
      .map { key in
        let key = String(key)
        let label = KeyGlyph.label(key, in: charset, wording: wording)
        return charset != .ascii || KeyGlyph.isNamed(key.lowercased())
          ? label : label.lowercased()
      }
    return keys.joined(separator: charset == .ascii ? "-" : "")
  }

  /// This span's text as a data kind draws it in `base`.
  func rowRun(base: Style, in environment: EnvironmentValues) -> RowRun {
    let style =
      look != nil
      ? Style().merging(resolvedStyle(in: environment.styleRoles))
      : base.merging(self.style)
    return RowRun(text: content, style: style)
  }
}

extension Spans {
  /// These spans as a row drawn in `base` unless a span says otherwise: the spans as
  /// ``Array/drawnInRow(in:wording:)`` draws them, a keycap as one cap and padded unless the
  /// charset is ASCII.
  func rowLine(base: Style, in environment: EnvironmentValues) -> RowLine {
    var line = RowLine()
    for span in runs.drawnInRow(
      in: environment.charset, wording: environment.wording
    ) {
      let run = span.rowRun(base: base, in: environment)
      line.append(run.text, run.style)
    }
    return line
  }
}

extension Array where Element == TextSpan {
  /// The spans as a row of a data or list kind draws them in `charset`: a keycap as one
  /// cap, its keys spelled, and padded unless the charset is ASCII, and a blank for each
  /// line end, a row being one line.
  func drawnInRow(in charset: Charset, wording: Wording) -> [TextSpan] {
    var spans = drawn(in: charset) { content in
      let label =
        content.contains(" ")
        ? content : TextSpan.keycapLabel(content, in: charset, wording: wording)
      return charset == .ascii ? label : Keycap.padded(label)
    }
    for index in spans.indices {
      spans[index].content = spans[index].content.onOneRow
    }
    return spans
  }
}

extension Charset {
  /// The mark a cut text ends in: one cell either way.
  var truncationMark: String {
    self == .ascii ? "~" : "…"
  }
}
