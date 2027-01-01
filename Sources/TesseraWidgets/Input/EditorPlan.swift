import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Everything an editor draws, with its caret, keys and buttons already in the glyphs and
/// widths of its environment, so its cells, its layout and its pointer handling divide its
/// rows alike.
struct EditorModel: Equatable {
  /// The program's text, what a person may do to it, and what Enter does.
  var entry: TextEntry
  /// The node's state, brought up to date with `entry`.
  var state: TextEntryState
  var surface: EditorSurface
  var status: TextEntryStatus
  var placeholder: [TextSpan] = []
  var prompt: [TextSpan] = []
  /// One entry a source line.
  var gutter: [Spans] = []
  /// The cells of the widest entry of `gutter`.
  var gutterColumns = 0
  /// Whether the gutter is the numbers of the lines, right-aligned.
  var numbersLines = false
  /// One entry a source line.
  var virtualText: [Spans] = []
  var mode: String?
  /// The layouts the node kept of this text.
  var rows = EditorRows()
  /// The characters left before the limit, or past it when negative.
  var remaining: Int?
  /// The cells of each button.
  var buttonWidths: [Int] = []
  var maxLines: Int?
  var topline: Int?
  var followsCursor = true
  var isNowrap = false
  /// Whether the buttons stand in the well's last rows and not under it.
  var buttonsInside = false
  /// Whether the mode chip stands at the end of the last row and not under the well.
  var modeAtEnd = false

  /// The mode's label while it has one.
  var chip: String? {
    mode.flatMap { $0.isEmpty ? nil : $0 }
  }

  /// The cells of what stands at the end of the rows under the text: the counter, then each
  /// button.
  var trailingWidths: [Int] {
    remaining.map { [Self.counter($0).utf8.count] + buttonWidths } ?? buttonWidths
  }

  /// The cells of an editor no width is proposed to.
  var idealColumns: Int {
    EditorPlan.narrowColumns + leadColumns(in: EditorPlan.narrowColumns)
  }

  /// The node's caret and selection as places in the drawn text.
  var drawnEdit: TextEditState {
    state.edit.mapped(surface.decorated.drawn)
  }

  /// What the counter says of `remaining`.
  static func counter(_ remaining: Int) -> String {
    remaining < 0 ? "+\(-remaining)" : "\(remaining)"
  }

  /// The number `line` in `digits` cells.
  static func lineNumber(_ line: Int, digits: Int) -> String {
    let number = "\(line)"
    return String(repeating: " ", count: max(digits - number.utf8.count, 0)) + number
  }

  /// The cells before the text in an editor `columns` wide: the gutter's, or the prompt's
  /// where there is no gutter, and none in a narrow one.
  func leadColumns(in columns: Int) -> Int {
    guard columns >= EditorPlan.narrowColumns else {
      return 0
    }
    return gutter.isEmpty && !numbersLines
      ? prompt.reduce(0) { $0 + cellWidth(of: $1.content) } : gutterColumns
  }
}

/// Where the mode chip, the counter and the buttons stand: in rows under the well, or with the
/// alternative looks in its last rows.
struct EditorControls: Equatable {
  /// The place of the mode chip under the well; `nil` when it has none there.
  private(set) var mode: TerminalPosition?
  /// The place of the counter and of each button, rows counted from the first row the
  /// controls take.
  private(set) var trailing: [TerminalPosition] = []
  /// The rows the chip and the buttons take under the well.
  private(set) var rowsUnder = 0
  /// The rows the counter and the buttons take inside the well.
  private(set) var rowsInside = 0

  /// Places the controls of `model` in an editor `columns` wide: right-aligned, one cell
  /// apart, whole ones to a row, and the chip at the start of the first.
  init(_ model: EditorModel, columns: Int) {
    let chip = model.modeAtEnd ? nil : model.chip
    if let chip, !chip.isEmpty {
      mode = TerminalPosition(column: 0, row: 0)
    }
    let inside = model.buttonsInside && columns > 3
    let end = inside ? columns - 1 : columns
    let room = inside ? columns - 2 : columns
    var free = room - (inside ? 0 : chip.map { 2 + cellWidth(of: $0) } ?? 0)
    var row: [Int] = []
    var line = 0
    func placeRow() {
      var column = end - row.reduce(-1) { $0 + $1 + 1 }
      for width in row {
        trailing.append(TerminalPosition(column: max(column, 0), row: line))
        column += width + 1
      }
    }
    let widths = model.trailingWidths
    for width in widths {
      let taken = row.reduce(0) { $0 + $1 + 1 }
      if taken + width > free, !row.isEmpty || free < room {
        placeRow()
        line += 1
        row = []
        free = room
      }
      row.append(width)
    }
    let count = widths.isEmpty ? 0 : line + 1
    placeRow()
    if inside {
      rowsInside = count
      rowsUnder = mode == nil ? 0 : 1
    } else {
      rowsUnder = max(count, mode == nil ? 0 : 1)
    }
  }
}

/// How an editor's well divides the width and the height it is given.
struct EditorPlan {
  /// The width under which the gutter and the prompt give their cells to the text.
  static let narrowColumns = 24

  /// The cells of the well, its edges included.
  let columns: Int
  /// Whether the well has room for its edges.
  let hasEdges: Bool
  /// Whether the well draws a ring.
  let isRinged: Bool
  /// The first row of the text, under a ring's top.
  let textTop: Int
  /// The first column of the text.
  let textLeft: Int
  /// The cells before the text that the gutter or the prompt takes.
  let leadColumns: Int
  /// The text laid out in the cells it has.
  let layout: TextEditLayout
  /// The cells of one row of text, the caret's included.
  let textColumns: Int
  /// The rows of text shown.
  let textRows: Int
  /// Whether the text has more rows than are shown, which takes a column for the scroll
  /// indicator.
  let isOverflowing: Bool
  /// The rows of the well, a ring's and the buttons inside it included.
  let rows: Int

  var textSize: TerminalSize {
    TerminalSize(columns: textColumns, rows: textRows)
  }

  /// Divides a well `width` cells wide, or as wide as `model` wants when `nil`, into at
  /// most `height` rows, taking the text's rows from `cache`.
  init(_ model: EditorModel, width: Int?, height: Int?, cache: inout EditorRows) {
    let columns = max(width ?? model.idealColumns, 0)
    let controls = EditorControls(model, columns: columns)
    let hasEdges = columns > 3
    let ringRows = Self.ringRows(
      model, columns: columns, height: height, inside: controls.rowsInside)
    let inner = hasEdges ? columns - 2 : columns
    let lead = min(model.leadColumns(in: columns), max(inner - 1, 0))
    let area = inner - lead
    let chrome = 2 * ringRows + controls.rowsInside
    let limit = max(
      min(model.maxLines ?? .max, height.map { $0 - chrome } ?? .max), 1)

    func lay(_ cells: Int) -> TextEditLayout {
      cache.layout(
        of: model.surface.text,
        lines: model.isNowrap ? .multiple : .wrapped(columns: cells))
    }
    // A text with more lines than fit overflows however it wraps, so a long one is laid
    // out at the narrow width alone.
    let wide = model.surface.lineCount <= limit ? lay(area) : nil
    let fits = wide.map { $0.rowCount <= limit } ?? false
    let textColumns = fits ? area : max(area - 1, 0)
    let layout: TextEditLayout
    if let wide, fits {
      layout = wide
    } else {
      layout = lay(textColumns)
    }

    self.columns = columns
    self.hasEdges = hasEdges
    isRinged = ringRows > 0
    textTop = ringRows
    textLeft = (hasEdges ? 1 : 0) + lead
    leadColumns = lead
    self.layout = layout
    self.textColumns = textColumns
    textRows = min(layout.rowCount, limit)
    isOverflowing = !fits
    rows = textRows + chrome
  }

  /// The rows a ring takes above the text, and as many below it: none without the room
  /// for the ring whole, so that fewer rows show the text and not half a ring.
  static func ringRows(
    _ model: EditorModel, columns: Int, height: Int?, inside: Int
  ) -> Int {
    model.status.isRinged && columns > 3 && (height ?? .max) >= 3 + inside ? 1 : 0
  }

  /// Scrolls `edit`, a caret and selection in the drawn text, to where the editor shows
  /// it: to the program's `topline`; no further than the text reaches when the editor is
  /// not focused or the program does not follow the caret; and otherwise by the least that
  /// shows the caret.
  func reveal(_ edit: inout TextEditState, in model: EditorModel) {
    if let topline = model.topline {
      let line = model.surface.drawnLine(ofSource: topline)
      edit.scroll(toRow: layout.firstRow(ofLine: line), in: layout, size: textSize)
    } else if !model.followsCursor || !model.status.isFocused {
      edit.scroll(toRow: edit.reveal.row, in: layout, size: textSize)
    } else {
      edit.revealCaret(in: layout, size: textSize)
    }
  }
}

/// Places an editor's well, and the mode chip, the counter and the buttons under it or in it.
struct EditorLayout: Equatable, Layout {
  var model: EditorModel

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let columns = max(proposal.width ?? model.idealColumns, 0)
    let under = EditorControls(model, columns: columns).rowsUnder
    let well = subviews[0].sizeThatFits(
      ProposedSize(width: columns, height: proposal.height.map { max($0 - under, 0) }))
    return TerminalSize(columns: columns, rows: well.rows + under)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let columns = bounds.size.columns
    let controls = EditorControls(model, columns: columns)
    let proposed = ProposedSize(
      width: columns, height: max(bounds.size.rows - controls.rowsUnder, 0))
    let wellRows = subviews[0].sizeThatFits(proposed).rows
    subviews[0].place(at: bounds.origin, proposal: proposed)
    let ringRows = EditorPlan.ringRows(
      model, columns: columns, height: proposed.height, inside: controls.rowsInside)
    let trailingTop =
      controls.rowsInside > 0 ? wellRows - ringRows - controls.rowsInside : wellRows
    var places = controls.trailing.map { place in
      TerminalPosition(column: place.column, row: trailingTop + place.row)
    }
    if let mode = controls.mode {
      places.insert(
        TerminalPosition(column: mode.column, row: wellRows + mode.row), at: 0)
    }
    for (subview, place) in zip(subviews.dropFirst(), places) {
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + place.column, row: bounds.origin.row + place.row),
        proposal: ProposedSize(width: nil, height: 1))
    }
  }
}
