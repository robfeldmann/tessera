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
}

/// Where each part of a slider stands at one width.
struct SliderPlan: Equatable {
  /// A text and the cell it starts at.
  struct Piece: Equatable {
    var text: String
    var column: Int
    var row: Int
  }

  struct Track: Equatable {
    var row: Int
    var column: Int
    var width: Int

    var columns: Range<Int> { column..<(column + width) }
  }

  /// The narrowest track that shares its row with the label and the value.
  static let inlineTrack = 16
  /// The narrowest slider that draws a track.
  static let narrowest = 10
  /// The least cells of the label's column, and of the value's.
  static let labelColumn = 12
  static let valueColumn = 7
  /// The cells of a step button, and what both take from a track with their gaps.
  static let button = 3
  static let buttons = 2 * (button + 1)

  var width: Int
  var rows: Int
  var label: Piece?
  var value: Piece
  /// The lowest and highest value, under an `accent` track.
  var ends: [Piece] = []
  var track: Track?
  /// The cells of the track that hold a tick.
  var ticks: [Int] = []
  /// The row of the ticks, where a look draws them under the track.
  var tickRow: Int?
  /// The columns the step buttons start at, on the track's row, where a look draws them.
  var lowerButton: Int?
  var raiseButton: Int?

  /// The plan of `drawing` at `width` cells, or at the narrowest width that keeps a track on
  /// the label's row.
  init(_ drawing: SliderDrawing, width: Int?, charset: Charset, looks: KindLooks) {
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
    let buttons = looks.sliderArrows == .shown ? Self.buttons : 0
    let width = max(width ?? lead + buttons + Self.inlineTrack + 2 + valueColumn, 0)
    self.width = width

    let mark = charset.cutMark
    let shown = CellText.cut(value, to: width, mark: mark)
    let shownWidth = cellWidth(of: shown)
    let cutLabel = drawing.label.map { CellText.cut($0, to: width, mark: mark) }
    label = cutLabel.map { Piece(text: $0, column: 0, row: 0) }
    let inline = width - lead - 2 - valueColumn - buttons
    if !drawing.isAccent, inline >= Self.inlineTrack {
      self.value = Piece(text: shown, column: width - shownWidth, row: 0)
      track = Track(row: 0, column: lead + buttons / 2, width: inline)
      rows = 1
    } else {
      // The label and the value share the first row while they fit it.
      let shares = cutLabel.map { cellWidth(of: $0) + 1 + shownWidth <= width } ?? true
      let valueRow = shares ? 0 : 1
      self.value = Piece(text: shown, column: width - shownWidth, row: valueRow)
      rows = valueRow + 1
      if width >= Self.narrowest {
        track = Track(row: rows, column: buttons / 2, width: width - buttons)
        rows += 1
      }
    }
    guard var track else {
      return
    }
    if looks.sliderArrows == .shown {
      // A stacked track narrower than its buttons drops them.
      if track.width > 0 {
        lowerButton = track.column - Self.button - 1
        raiseButton = track.columns.upperBound + 1
      } else {
        track.column = 0
        track.width = width
        self.track = track
      }
    }
    if looks.sliderTrack == .line {
      ticks = scale.tickCells(
        drawing.ticks, marksSteps: drawing.isAccent, width: track.width)
    }
    if looks.sliderTicks == .under, !ticks.isEmpty {
      tickRow = rows
      rows += 1
    }
    if drawing.isAccent {
      func end(_ bound: Double) -> String {
        var text = text
        text.decimals = scale.endDecimals(of: bound)
        return text(bound)
      }
      let low = CellText.cut(end(scale.lowerBound), to: width, mark: mark)
      let high = end(scale.upperBound)
      ends = [Piece(text: low, column: 0, row: rows)]
      let column = width - cellWidth(of: high)
      if column > cellWidth(of: low) {
        ends.append(Piece(text: high, column: column, row: rows))
      }
      rows += 1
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
      drawing, width: width, charset: environment.charset, looks: environment.kindLooks)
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
    func write(_ piece: SliderPlan.Piece) {
      var column = piece.column
      for part in piece.text.split(separator: " ", omittingEmptySubsequences: false) {
        let word = String(part)
        if !word.isEmpty {
          write(word, column: column, row: piece.row, styles.value)
        }
        column += cellWidth(of: word) + 1
      }
    }
    if let label = plan.label {
      write(label.text, column: label.column, row: label.row, styles.label)
    }
    write(plan.value)
    for end in plan.ends {
      write(end)
    }
    guard let track = plan.track else {
      return
    }
    let charset = environment.charset
    let isAscii = charset == .ascii
    if let lower = plan.lowerButton, let raise = plan.raiseButton {
      write(isAscii ? " < " : " ◂ ", column: lower, row: track.row, styles.value)
      write(isAscii ? " > " : " ▸ ", column: raise, row: track.row, styles.value)
    }
    if let row = plan.tickRow {
      for cell in plan.ticks {
        write(isAscii ? "'" : "╵", column: track.column + cell, row: row, styles.rest)
      }
    }
    for run in runs(of: track, plan: plan, styles: styles, in: environment) {
      write(run.text, column: run.column, row: track.row, run.style)
    }
  }

  /// The track's cells, neighbours of one style joined.
  private func runs(
    of track: SliderPlan.Track, plan: SliderPlan, styles: SliderStyles,
    in environment: EnvironmentValues
  ) -> [(text: String, column: Int, style: Style)] {
    let charset = environment.charset
    let looks = environment.kindLooks
    let isBar = looks.sliderTrack == .bar
    let filled = (isBar ? BarGlyph.fill : .fillSmall).glyph(in: charset).text
    let empty = (isBar ? BarGlyph.track : .trackSmall).glyph(in: charset).text
    let low = drawing.scale.cell(of: drawing.value[.low], width: track.width)
    let high = drawing.scale.cell(of: drawing.value[.high], width: track.width)
    let isRange = if case .range = drawing.value { true } else { false }
    let ticks = plan.tickRow == nil ? plan.ticks : []
    // A bar says how far by itself, so it shows a thumb only to the keys or the pointer.
    let showsThumbs = !isBar || drawing.isFocused || drawing.isHeld
    // Two thumbs on one cell draw as one: the held one, else the one the keys move.
    let shared = low == high ? drawing.heldThumb ?? drawing.active : nil

    var runs: [(text: String, column: Int, style: Style)] = []
    for cell in 0..<max(track.width, 0) {
      let isFill = isRange ? cell > low && cell < high : cell < low
      let glyph: String
      let style: Style
      if showsThumbs, cell == low || (isRange && cell == high) {
        let thumb: SliderThumb = shared ?? (cell == low ? .low : .high)
        (glyph, style) = self.thumb(
          thumb, isShared: shared != nil, styles: styles, in: charset)
      } else if ticks.contains(cell) {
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
    guard drawing.isFocused else {
      return (solid, styles.thumb)
    }
    if thumb == drawing.active || drawing.value.isSingle {
      return (solid, styles.activeThumb)
    }
    return (GlyphMark.dotHollow.glyph(in: charset).text, styles.thumb)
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

  init(_ drawing: SliderDrawing, roles: StyleRoles) {
    guard !drawing.isDisabled else {
      let dim = roles[.disabled]
      (label, value, fill, rest, thumb, activeThumb) = (dim, dim, dim, dim, dim, dim)
      return
    }
    // Without colour the two looks differ by their rows alone.
    let isMonochrome = roles.inputs.tier == .monochrome
    let isAccent = drawing.isAccent && !isMonochrome
    value = roles[.secondary]
    fill = roles[isAccent ? .accent : .secondary]
    rest = isMonochrome ? Style() : roles[.border]
    thumb = roles[isAccent ? .accent : .primary]
    activeThumb = roles[.focus]
    activeThumb.attributes.insert(.bold)
    if drawing.isFocused {
      label = activeThumb
      label.underlineStyle = .single
    } else {
      label = roles[.primary]
    }
  }
}

extension SliderValue {
  /// Whether this is one value rather than a range.
  var isSingle: Bool {
    if case .single = self { true } else { false }
  }
}
