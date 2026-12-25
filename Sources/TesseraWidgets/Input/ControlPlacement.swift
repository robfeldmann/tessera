import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a control on one row, its label and the line about it stand: what the box of a
/// toggle with no label and the segments of a toggle and of a picker have in common.
struct ControlPlacement {
  /// The blank cells between a label and a control after it.
  static let gap = 2

  private(set) var controlColumn = 0
  private(set) var controlRow = 0
  /// The cells the label and the line under it wrap in; zero when neither draws.
  private(set) var textWidth = 0
  private(set) var labelRows = 0
  private(set) var note: ControlNote?
  private(set) var noteRow = 0
  private(set) var noteRows = 0
  /// Whether the control and the line end at the right edge: the value column of a `row`
  /// field, which a control with no label stands in.
  private(set) var isTrailing = false
  private(set) var size: TerminalSize

  /// A control of `controlWidth` cells with no label, and `note` under it where `height`
  /// offers a row for it.
  init(
    controlWidth: Int, note: ControlNote?, width: Int?, height: Int?,
    environment: EnvironmentValues
  ) {
    let under = (height ?? 2) > 1 ? note : nil
    var natural = controlWidth
    if let under {
      natural = max(
        natural, WrappedText.columns(of: under.text, environment: environment))
    }
    let columns = min(natural, width ?? natural)
    isTrailing = environment.isInRowField
    controlColumn = isTrailing ? max(columns - controlWidth, 0) : 0
    if let under, columns > 0 {
      self.note = under
      textWidth = columns
      noteRow = 1
      noteRows = WrappedText.rows(
        of: under.text, width: columns, environment: environment)
    }
    size = TerminalSize(columns: columns, rows: 1 + noteRows)
  }

  /// `label` beside a control of `controlWidth` cells where the row holds both and two
  /// blank cells, and else the control at the right edge of the row under the label. The
  /// line draws under a label beside the control, and under a control that stands below
  /// its label. A control with no cells takes no room, so the label stands alone.
  init(
    controlWidth: Int, label: String, note: ControlNote?, width: Int?,
    environment: EnvironmentValues
  ) {
    let labelColumns = WrappedText.columns(of: label, environment: environment)
    var naturalText = labelColumns
    if let note {
      naturalText = max(
        naturalText, WrappedText.columns(of: note.text, environment: environment))
    }
    let taken = controlWidth > 0 ? Self.gap + controlWidth : 0
    let columns = width ?? naturalText + taken
    let isStacked = taken > 0 && labelColumns + taken > columns
    textWidth = isStacked ? columns : columns - taken
    labelRows = WrappedText.rows(of: label, width: textWidth, environment: environment)
    controlColumn = max(columns - controlWidth, 0)
    controlRow = isStacked ? labelRows : 0
    self.note = note
    noteRow = isStacked ? controlRow + 1 : labelRows
    if let note, textWidth > 0 {
      noteRows = WrappedText.rows(
        of: note.text, width: textWidth, environment: environment)
    }
    size = TerminalSize(columns: columns, rows: max(controlRow + 1, noteRow + noteRows))
  }
}

/// The cells a control's label or note takes.
enum WrappedText {
  static func size(
    of text: String, width: Int?, environment: EnvironmentValues
  ) -> TerminalSize {
    var state: Void = ()
    return TesseraCore.Text(text).sizeThatFits(
      ProposedSize(width: width, height: nil), state: &state, environment: environment)
  }

  /// The columns `text` takes where nothing wraps it.
  static func columns(of text: String, environment: EnvironmentValues) -> Int {
    size(of: text, width: nil, environment: environment).columns
  }

  /// The rows `text` takes in a column of `width` cells. Where a character is wider than
  /// the column the text takes one row, so the cut mark draws once and not once a row.
  static func rows(of text: String, width: Int, environment: EnvironmentValues) -> Int {
    // No character is wider than two cells.
    if width < 2, text.contains(where: { cellWidth(of: String($0)) > width }) {
      return 1
    }
    return size(of: text, width: width, environment: environment).rows
  }
}

extension RenderRegion {
  /// Writes `spans` wrapped in `rect`.
  mutating func write(
    _ spans: [TextSpan], in rect: Rect, environment: EnvironmentValues
  ) {
    with(rect) { region in
      var state: Void = ()
      TesseraCore.Text(spans).render(in: &region, state: &state, environment: environment)
    }
  }

  /// Writes `note` wrapped in `rect`, each row ending at its right edge when `isTrailing`
  /// is true.
  mutating func write(
    _ note: ControlNote, in rect: Rect, isTrailing: Bool = false,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    guard isTrailing else {
      write(note.spans(in: roles), in: rect, environment: environment)
      return
    }
    let words = TesseraCore.Text(note.text)
    let rows = words.wrappedRows(in: rect.size.columns).prefix(rect.size.rows)
    for (line, range) in rows.enumerated() {
      var row = words.content[range]
      while row.last?.isWhitespace == true {
        row.removeLast()
      }
      let columns = min(cellWidth(of: String(row)), rect.size.columns)
      write(
        note.spans(of: row, in: roles),
        in: Rect(
          column: rect.origin.column + rect.size.columns - columns,
          row: rect.origin.row + line, columns: columns, rows: 1),
        environment: environment)
    }
  }
}
