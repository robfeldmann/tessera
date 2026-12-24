import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a slider draws, once its state is settled.
struct SliderDrawing: Equatable {
  var label: String?
  /// The value shown: the held one while a thumb is held, else the program's.
  var value: SliderValue
  var scale: SliderScale
  var text: SliderText
  var ticks: SliderTicks?
  var isAccent: Bool
  var isDisabled: Bool
  var isFocused: Bool
  /// The thumb the keys move.
  var active: SliderThumb
  /// The thumb under a held press: `nil` without a press, and while two thumbs on one cell
  /// wait to be told apart, which ``isHeld`` tells from the first.
  var heldThumb: SliderThumb?
  var isHeld: Bool
  /// The thumb a press where the pointer rests would move; `nil` off the track and while a
  /// thumb is held.
  var hoveredThumb: SliderThumb?
  /// The reason the slider is disabled.
  var note: ControlNote?
}

/// Where each part of a slider stands at one width.
struct SliderPlan: Equatable {
  /// A text and the cell it starts at.
  struct Piece: Equatable {
    var text: String
    var column: Int
    var row: Int
  }

  /// The cells a thumb moves over. The cell on each side of them is the slider's too: it
  /// holds a bar while the slider has focus, and is blank otherwise.
  struct Track: Equatable {
    var row: Int
    var column: Int
    var width: Int

    /// The track's cells and the two beside them, which a press or the pointer finds the
    /// track by.
    var reach: Range<Int> { (column - 1)..<(column + width + 1) }
  }

  /// The narrowest track that shares its row with the label and the value.
  static let inlineTrack = 16
  /// The narrowest slider that draws a track.
  static let narrowest = 10
  /// The least cells of the label's column, and of the value's.
  static let labelColumn = 12
  static let valueColumn = 7

  var width: Int
  var rows: Int
  var label: Piece?
  var value: Piece
  /// The lowest and highest value, under an `accent` track.
  var ends: [Piece] = []
  var track: Track?
  /// The cells of the track that hold a tick.
  var ticks: [Int] = []
  /// The rows of the reason: under the label, or under the rest of a slider without one.
  var note: Range<Int>?

  /// The plan of `drawing` at `width` cells, or at the narrowest width that keeps a track on
  /// the label's row.
  init(
    _ drawing: SliderDrawing, width: Int?, charset: Charset,
    environment: EnvironmentValues
  ) {
    let scale = drawing.scale
    let text = drawing.text
    let dash = charset == .ascii ? "-" : "–"
    let value: String
    var longest = text.longestWidth(on: scale, shown: drawing.value)
    switch drawing.value {
    case .single(let number):
      value = text(number)
    case .range(let range):
      value = "\(text(range.lowerBound)) \(dash) \(text(range.upperBound))"
      longest = 2 * longest + 3
    }
    let valueColumn = max(Self.valueColumn, longest)
    let labelWidth = drawing.label.map { cellWidth(of: $0) }
    let lead = labelWidth.map { max(Self.labelColumn, $0) + 2 } ?? 0
    func noteSize(_ note: ControlNote, width: Int?) -> TerminalSize {
      var state: Void = ()
      return TesseraCore.Text(note.text).sizeThatFits(
        ProposedSize(width: width, height: nil), state: &state, environment: environment)
    }
    // A label's blanks leave a cell before the track; without a label the track gives up
    // that cell.
    let inset = drawing.label == nil ? 1 : 0
    let natural = lead + inset + Self.inlineTrack + 2 + valueColumn
    let noteWidth =
      width == nil ? drawing.note.map { noteSize($0, width: nil).columns } : nil
    let width = max(width ?? max(natural, noteWidth ?? 0), 0)
    self.width = width
    let noteRows = drawing.note.map { noteSize($0, width: width).rows } ?? 0

    let mark = charset.cutMark
    let shown = CellText.cut(value, to: width, mark: mark)
    let shownWidth = cellWidth(of: shown)
    let cutLabel = drawing.label.map { CellText.cut($0, to: width, mark: mark) }
    label = cutLabel.map { Piece(text: $0, column: 0, row: 0) }
    let inline = width - lead - inset - 2 - valueColumn
    if !drawing.isAccent, inline >= Self.inlineTrack {
      self.value = Piece(text: shown, column: width - shownWidth, row: 0)
      track = Track(row: 0, column: lead + inset, width: inline)
      rows = 1
    } else {
      // The label and the value share the first row while they fit it.
      let shares = cutLabel.map { cellWidth(of: $0) + 1 + shownWidth <= width } ?? true
      let valueRow = shares ? 0 : 1
      self.value = Piece(text: shown, column: width - shownWidth, row: valueRow)
      rows = valueRow + 1
      // The reason stands under the label, above the track.
      if noteRows > 0, cutLabel != nil {
        note = rows..<(rows + noteRows)
        rows += noteRows
      }
      if width >= Self.narrowest {
        track = Track(row: rows, column: 1, width: width - 2)
        rows += 1
      }
    }
    if let track {
      ticks = scale.tickCells(
        drawing.ticks, marksSteps: drawing.isAccent, width: track.width)
      if drawing.isAccent {
        func end(_ bound: Double) -> String {
          var text = text
          text.decimals = scale.endDecimals(of: bound)
          return text(bound)
        }
        let low = CellText.cut(end(scale.lowerBound), to: width, mark: mark)
        let high = end(scale.upperBound)
        // Under the ends of the track, unless the two numbers would then touch.
        let margin = cellWidth(of: low) + cellWidth(of: high) + 3 <= width ? 1 : 0
        ends = [Piece(text: low, column: margin, row: rows)]
        let column = width - margin - cellWidth(of: high)
        if column > margin + cellWidth(of: low) {
          ends.append(Piece(text: high, column: column, row: rows))
        }
        rows += 1
      }
    }
    if noteRows > 0, note == nil {
      note = rows..<(rows + noteRows)
      rows += noteRows
    }
  }
}

/// The cells of a slider.
struct SliderCells: Equatable, LeafView {
  typealias Body = Never

  let drawing: SliderDrawing

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let plan = plan(width: proposal.width, in: environment)
    return TerminalSize(columns: plan.width, rows: plan.rows)
  }

  private func plan(width: Int?, in environment: EnvironmentValues) -> SliderPlan {
    SliderPlan(
      drawing, width: width, charset: environment.charset, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = plan(width: region.bounds.size.columns, in: environment)
    let styles = SliderStyles(drawing, roles: environment.styleRoles)
    let base = environment.defaultStyle
    func write(_ text: String, column: Int, row: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: column, row: row), style: base.merging(style))
    }
    // A number is written word by word, so the blank before its unit takes no colour.
    func write(_ piece: SliderPlan.Piece, _ style: Style) {
      var column = piece.column
      for part in piece.text.split(separator: " ", omittingEmptySubsequences: false) {
        let word = String(part)
        if !word.isEmpty {
          write(word, column: column, row: piece.row, style)
        }
        column += cellWidth(of: word) + 1
      }
    }
    if let label = plan.label {
      write(label.text, column: label.column, row: label.row, styles.label)
    }
    // Where there is neither a label nor a track to show focus, the value does.
    if drawing.isFocused, plan.label == nil, plan.track == nil {
      write(plan.value, styles.label)
    } else {
      write(plan.value, styles.value)
    }
    for end in plan.ends {
      write(end, styles.value)
    }
    if let note = drawing.note, let rows = plan.note {
      let rect = Rect(
        origin: TerminalPosition(column: 0, row: rows.lowerBound),
        size: TerminalSize(columns: plan.width, rows: rows.count))
      let spans = note.spans(in: environment.styleRoles)
      region.with(rect) { region in
        var state: Void = ()
        TesseraCore.Text(spans).render(
          in: &region, state: &state, environment: environment)
      }
    }
    guard let track = plan.track else {
      return
    }
    for run in runs(of: track, plan: plan, styles: styles, in: environment) {
      write(run.text, column: run.column, row: track.row, run.style)
    }
    // A focused slider's track stands between the bars of a focused field.
    if drawing.isFocused, !drawing.isDisabled {
      var status = TextEntryStatus()
      status.isFocused = true
      let look = TextEntryLook(status, in: environment)
      let leading = track.column - 1
      let trailing = track.column + track.width
      write(look.edges.leading, column: leading, row: track.row, look.edge)
      write(look.edges.trailing, column: trailing, row: track.row, look.edge)
    }
  }

  /// The track's cells, neighbours of one style joined.
  private func runs(
    of track: SliderPlan.Track, plan: SliderPlan, styles: SliderStyles,
    in environment: EnvironmentValues
  ) -> [(text: String, column: Int, style: Style)] {
    let charset = environment.charset
    let filled = BarGlyph.fillSmall.glyph(in: charset).text
    let empty = BarGlyph.trackSmall.glyph(in: charset).text
    let low = drawing.scale.cell(of: drawing.value[.low], width: track.width)
    let high = drawing.scale.cell(of: drawing.value[.high], width: track.width)
    let isRange = if case .range = drawing.value { true } else { false }
    // Two thumbs on one cell draw as one: the held one, else the one the keys move.
    let shared = low == high ? drawing.heldThumb ?? drawing.active : nil

    var runs: [(text: String, column: Int, style: Style)] = []
    for cell in 0..<max(track.width, 0) {
      let isFill = isRange ? cell > low && cell < high : cell < low
      let glyph: String
      let style: Style
      if cell == low || (isRange && cell == high) {
        let thumb: SliderThumb = shared ?? (cell == low ? .low : .high)
        (glyph, style) = self.thumb(
          thumb, isShared: shared != nil, styles: styles, in: charset)
      } else if plan.ticks.contains(cell) {
        glyph = charset == .ascii ? "+" : isFill ? "╋" : "┼"
        style = isFill ? styles.fill : styles.rest
      } else {
        glyph = isFill ? filled : empty
        style = isFill ? styles.fill : styles.rest
      }
      if let last = runs.indices.last, runs[last].style == style {
        runs[last].text += glyph
      } else {
        runs.append((glyph, track.column + cell, style))
      }
    }
    return runs
  }

  private func thumb(
    _ thumb: SliderThumb, isShared: Bool, styles: SliderStyles, in charset: Charset
  ) -> (String, Style) {
    let solid = GlyphMark.selectionMember.glyph(in: charset).text
    if drawing.isHeld, isShared || thumb == drawing.heldThumb {
      return (charset == .ascii ? "@" : "◉", styles.activeThumb)
    }
    var glyph = solid
    var style = styles.thumb
    if drawing.isFocused {
      if thumb == drawing.active || drawing.value.isSingle {
        style = styles.activeThumb
      } else {
        glyph = GlyphMark.dotHollow.glyph(in: charset).text
      }
    }
    // One thumb stands for both on the cell they share.
    if let hovered = drawing.hoveredThumb, isShared || thumb == hovered {
      style.foreground = styles.hover.foreground
    }
    return (glyph, style)
  }
}

/// The styles a slider's parts draw in.
struct SliderStyles {
  var label: Style
  var value: Style
  var fill: Style
  var rest: Style
  var thumb: Style
  /// The thumb the keys move, or the pointer holds.
  var activeThumb: Style
  /// The style whose foreground the thumb under the pointer takes, which without colour is
  /// the terminal's own.
  var hover: Style

  init(_ drawing: SliderDrawing, roles: StyleRoles) {
    guard !drawing.isDisabled else {
      let dim = roles[.disabled]
      (label, value, fill, rest, thumb, activeThumb) = (dim, dim, dim, dim, dim, dim)
      hover = dim
      return
    }
    // Without colour the two looks differ by their rows alone.
    let isMonochrome = roles.inputs.tier == .monochrome
    let isAccent = drawing.isAccent && !isMonochrome
    value = roles[.secondary]
    // The plain fill stands over an empty track that is dim without colour, as a meter's.
    fill = roles[isAccent ? .accent : isMonochrome ? .primary : .secondary]
    rest = roles[.border]
    thumb = roles[isAccent ? .accent : .primary]
    activeThumb = roles[.focus]
    activeThumb.attributes.insert(.bold)
    hover = roles[.accent]
    guard drawing.isFocused else {
      label = roles[.primary]
      return
    }
    label = activeThumb
    label.underlineStyle = .single
    // The focused track is brighter: its fill in the focus ink, or a bold accent, and its
    // rest a step up. Where `secondary` looks as `border` does, the step up is plain ink.
    // Without colour the rest stays dim, so the fill stands over it.
    if isAccent {
      fill.attributes.insert(.bold)
    } else {
      fill = roles[.focus]
    }
    if !isMonochrome {
      rest = roles[roles[.secondary] == roles[.border] ? .primary : .secondary]
    }
  }
}

extension SliderValue {
  /// Whether this is one value rather than a range.
  var isSingle: Bool {
    if case .single = self { true } else { false }
  }
}
