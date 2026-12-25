import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Layout

/// Where a toggle draws its label, its hint and its control at a width: the one layout the
/// sizing, the drawing and the pointer share.
struct TogglePlan {
  enum Control: Equatable {
    /// The box that shows the state.
    case box
    /// The chosen side of a segment alone, its cells: what a row that does not hold both
    /// sides draws.
    case chosenSide(Int)
    /// The dash of a mixed segment alone: what a row that does not hold it between both
    /// sides draws.
    case dash
    /// The two sides of a segment, each its cells: a word and a cell on each side of it.
    /// Between them the cells of the dash, none unless the toggle is mixed.
    case sides(off: Int, dash: Int, on: Int)
    /// The `true`, `false` or `mixed` of a toggle in a field.
    case word(String)

    var columns: Int {
      switch self {
      case .chosenSide(let columns): columns
      case .box, .dash: boxColumns
      case .sides(let off, let dash, let on): off + dash + on
      case .word(let word): word.count
      }
    }
  }

  /// The cells of the box: a cap or a bracket, the sign's cell, and another.
  static let boxColumns = 3

  /// The cells between a label and a control after it.
  private static let gap = 2

  /// The narrowest row a segment draws a side in: both of the default sides. In a narrower
  /// one it draws the box.
  private static let sideFloor = 9

  private(set) var control: Control
  private(set) var controlColumn = 0
  private(set) var controlRow = 0
  /// The first column of the label and the line under it.
  private(set) var textColumn = 0
  /// The cells the label and the line under it wrap in; zero when neither draws.
  private(set) var textWidth = 0
  private(set) var labelRows = 0
  /// The cells the label takes in one row; zero when it is empty.
  private var labelColumns = 0
  private(set) var note: ControlNote?
  /// The first row of the line: under the label, or under the control of a toggle with
  /// none.
  private(set) var noteRow = 0
  private(set) var noteRows = 0
  /// The columns a press acts on, in the rows above the line.
  private(set) var pressColumns = 0..<Int.max
  /// Whether the control and the line end at the right edge: the value column of a `row`
  /// field, which a toggle with no label stands in.
  private(set) var isTrailing = false
  private(set) var size = TerminalSize(columns: 0, rows: 1)

  /// Whether the label draws a cell: there is one, it is not empty, and it has room.
  var showsLabel: Bool {
    labelRows > 0 && labelColumns > 0
  }

  /// The plan of `configuration` drawn as `look` in `width` cells, or in its natural width
  /// when `width` is `nil`.
  /// A toggle with no label draws its line only where `height` offers a row for it.
  init(
    _ look: BuiltInToggleStyle.Look, _ configuration: ToggleStyleConfiguration,
    width: Int?,
    height: Int? = nil, environment: EnvironmentValues
  ) {
    control = Self.control(
      for: look, configuration, width: width, environment: environment)
    let controlWidth = control.columns
    let line = configuration.note
    guard let label = configuration.label else {
      // The box, the word or the sides, and the line under them from their first column.
      // Only the control's own cells act on a press.
      let under = (height ?? 2) > 1 ? line : nil
      var natural = controlWidth
      if let under {
        natural = max(
          natural,
          Self.size(of: under.text, width: nil, environment: environment).columns)
      }
      let columns = min(natural, width ?? natural)
      isTrailing = environment.isInRowField
      controlColumn = isTrailing ? max(columns - controlWidth, 0) : 0
      pressColumns = controlColumn..<controlColumn + controlWidth
      if let under, columns > 0 {
        note = under
        textWidth = columns
        noteRow = 1
        noteRows = Self.rows(of: under.text, width: textWidth, environment: environment)
      }
      size = TerminalSize(columns: columns, rows: 1 + noteRows)
      return
    }
    let naturalLabel = Self.size(of: label, width: nil, environment: environment)
    labelColumns = naturalLabel.columns
    note = line
    switch control {
    case .chosenSide, .dash, .sides:
      placeSides(
        beside: label, naturalColumns: naturalLabel.columns, width: width,
        environment: environment)
      return
    case .box, .word:
      break
    }
    var naturalText = naturalLabel.columns
    if let note {
      naturalText = max(
        naturalText,
        Self.size(of: note.text, width: nil, environment: environment).columns)
    }
    var columns: Int
    if look.leadsWithBox {
      // The box, a blank cell, and the words.
      let boxAndGap = controlWidth + 1
      let natural = boxAndGap + naturalText
      columns = min(natural, width ?? natural)
      textColumn = boxAndGap
      textWidth = max(columns - boxAndGap, 0)
    } else {
      columns = width ?? naturalText + Self.gap + controlWidth
      textWidth = max(columns - Self.gap - controlWidth, 0)
      controlColumn = max(columns - controlWidth, 0)
    }
    guard textWidth > 0 else {
      // No room for a word beside the box: the box alone.
      controlColumn = 0
      if look == .checkbox {
        columns = min(columns, controlWidth)
      }
      size = TerminalSize(columns: columns, rows: 1)
      return
    }
    if look.leadsWithBox {
      // A longer line widens the toggle past its label, and those cells are plain.
      pressColumns = 0..<textColumn + min(naturalLabel.columns, textWidth)
    }
    labelRows = Self.rows(of: label, width: textWidth, environment: environment)
    noteRow = labelRows
    if let note {
      noteRows = Self.rows(of: note.text, width: textWidth, environment: environment)
    }
    size = TerminalSize(columns: columns, rows: max(labelRows + noteRows, 1))
  }

  /// The control `look` draws: its sides where they fit, else the chosen one or the dash,
  /// the word of a field, or the box.
  private static func control(
    for look: BuiltInToggleStyle.Look, _ configuration: ToggleStyleConfiguration,
    width: Int?, environment: EnvironmentValues
  ) -> Control {
    if look == .segmented {
      let words = configuration.sideWords
      let off = SegmentSide.columns(for: words.off)
      let on = SegmentSide.columns(for: words.on)
      let dash = configuration.isMixed ? boxColumns : 0
      guard let width, off + dash + on > width else {
        return .sides(off: off, dash: dash, on: on)
      }
      if width >= sideFloor {
        return configuration.isMixed
          ? .dash : .chosenSide(min(configuration.isOn ? on : off, width))
      }
    } else if look == .automatic, configuration.label == nil, environment.isInField {
      return .word(
        configuration.isMixed ? "mixed" : configuration.isOn ? "true" : "false")
    }
    return .box
  }

  static func size(
    of text: String, width: Int?, environment: EnvironmentValues
  ) -> TerminalSize {
    var state: Void = ()
    return TesseraCore.Text(text).sizeThatFits(
      ProposedSize(width: width, height: nil), state: &state, environment: environment)
  }

  /// The rows `text` takes in a column of `width` cells. Where a character is wider than
  /// the column the text takes one row, so the cut mark draws once and not once a row.
  private static func rows(
    of text: String, width: Int, environment: EnvironmentValues
  ) -> Int {
    // No character is wider than two cells.
    if width < 2, text.contains(where: { cellWidth(of: String($0)) > width }) {
      return 1
    }
    return size(of: text, width: width, environment: environment).rows
  }

  /// Whether `position`, in a toggle of `frame`, is on the line or on the blank cells
  /// beside a control or a label that the line outgrows: cells no press acts on. A position
  /// outside the frame, or on the first cell, is that of a press handed to the toggle from
  /// a label.
  func isPlain(_ position: TerminalPosition, in frame: TerminalSize) -> Bool {
    guard noteRows > 0, (0..<frame.columns).contains(position.column),
      (0..<frame.rows).contains(position.row)
    else {
      return false
    }
    return position != TerminalPosition(column: 0, row: 0)
      && (position.row >= noteRow || !pressColumns.contains(position.column))
  }

  /// The state a press at `position` asks for: that of the side it is on, and off the sides
  /// and on the dash between them the other one than `isOn`.
  func state(pressedAt position: TerminalPosition, from isOn: Bool) -> Bool {
    guard case .sides(let off, let dash, _) = control, position.row == controlRow else {
      return !isOn
    }
    let column = position.column - controlColumn
    if (0..<off).contains(column) {
      return false
    }
    return (off + dash..<control.columns).contains(column) ? true : !isOn
  }

  /// `rows` rows of the text column from `row` down.
  func textRect(row: Int, rows: Int) -> Rect {
    Rect(
      origin: TerminalPosition(column: textColumn, row: row),
      size: TerminalSize(columns: textWidth, rows: rows))
  }

  /// The label beside the sides where the row holds both and two blank cells, and else the
  /// sides at the right edge of the row under the label. The line draws under a label
  /// beside the sides, and under the sides that stand below their label.
  private mutating func placeSides(
    beside label: String, naturalColumns: Int, width: Int?,
    environment: EnvironmentValues
  ) {
    let sidesWidth = control.columns
    var naturalText = naturalColumns
    if let note {
      naturalText = max(
        naturalText,
        Self.size(of: note.text, width: nil, environment: environment).columns)
    }
    let columns = width ?? naturalText + Self.gap + sidesWidth
    let isStacked = naturalColumns + Self.gap + sidesWidth > columns
    textWidth = isStacked ? columns : columns - Self.gap - sidesWidth
    labelRows = Self.rows(of: label, width: textWidth, environment: environment)
    controlColumn = max(columns - sidesWidth, 0)
    controlRow = isStacked ? labelRows : 0
    noteRow = isStacked ? controlRow + 1 : labelRows
    if let note, textWidth > 0 {
      noteRows = Self.rows(of: note.text, width: textWidth, environment: environment)
    }
    size = TerminalSize(columns: columns, rows: max(controlRow + 1, noteRow + noteRows))
  }
}

// MARK: - Drawing

/// The cells of a toggle in a built-in style.
struct ToggleLeaf: Equatable, LeafView {
  let look: BuiltInToggleStyle.Look
  let configuration: ToggleStyleConfiguration

  /// Whether the box is filled: the toggle is on or mixed.
  private var isFilled: Bool {
    configuration.isOn || configuration.isMixed
  }

  /// The role of the word a toggle in a field draws.
  private var wordRole: StyleRole {
    configuration.isMixed ? .accent : configuration.isOn ? .success : .secondary
  }

  /// Compares every value of the two configurations: one left out would leave a toggle
  /// drawn as it was. The type a program sees is not `Equatable`, so that it can hold what
  /// is not.
  static func == (old: Self, new: Self) -> Bool {
    old.look == new.look
      && old.configuration.label == new.configuration.label
      && old.configuration.isOn == new.configuration.isOn
      && old.configuration.isMixed == new.configuration.isMixed
      && old.configuration.isFocused == new.configuration.isFocused
      && old.configuration.isEnabled == new.configuration.isEnabled
      && old.configuration.sideWords == new.configuration.sideWords
      && old.configuration.note == new.configuration.note
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TogglePlan(
      look, configuration, width: proposal.width, height: proposal.height,
      environment: environment
    ).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = TogglePlan(
      look, configuration, width: region.bounds.size.columns, environment: environment)
    let roles = environment.styleRoles
    if let label = configuration.label, plan.textWidth > 0 {
      var style = style(.primary, in: roles)
      if configuration.isFocused {
        style = roles[.focus]
        style.underlineStyle = .single
      }
      write(
        label, style: style, in: plan.textRect(row: 0, rows: plan.labelRows),
        region: &region, environment: environment)
    }
    if let note = plan.note, plan.textWidth > 0 {
      let rect = plan.textRect(row: plan.noteRow, rows: plan.noteRows)
      if plan.isTrailing {
        writeTrailing(note, in: rect, region: &region, environment: environment)
      } else {
        write(note.spans(in: roles), in: rect, region: &region, environment: environment)
      }
    }
    let position = TerminalPosition(column: plan.controlColumn, row: plan.controlRow)
    // Where no label draws, the box or the word is what shows the focus.
    let carriesFocus = configuration.isFocused && !plan.showsLabel
    switch plan.control {
    case .box where look == .checkbox:
      drawCheckbox(
        carriesFocus: carriesFocus, at: position, in: &region, environment: environment)
    case .box, .dash:
      drawBox(
        carriesFocus: carriesFocus, at: position, in: &region, environment: environment)
    case .word(let word):
      region.write(
        word, at: position,
        style: carriesFocus ? roles[.focus] : style(wordRole, in: roles))
    case .chosenSide(let columns):
      let words = configuration.sideWords
      // With no label and no other side, the name is what shows the focus.
      side(
        configuration.isOn ? words.on : words.off, isChosen: true,
        isUnderlined: carriesFocus
      )
      .draw(width: columns, at: position, in: &region, environment: environment)
    case .sides(let off, let dash, let on):
      let words = configuration.sideWords
      side(words.off, isChosen: !configuration.isOn && !configuration.isMixed)
        .draw(width: off, at: position, in: &region, environment: environment)
      if dash > 0 {
        drawBox(
          carriesFocus: carriesFocus,
          at: TerminalPosition(column: position.column + off, row: position.row),
          in: &region, environment: environment)
      }
      side(words.on, isChosen: configuration.isOn)
        .draw(
          width: on,
          at: TerminalPosition(column: position.column + off + dash, row: position.row),
          in: &region, environment: environment)
    }
  }

  private func side(_ word: String, isChosen: Bool, isUnderlined: Bool = false)
    -> SegmentSide
  {
    SegmentSide(
      word: word, isChosen: isChosen, isFocused: configuration.isFocused,
      isEnabled: configuration.isEnabled, isUnderlined: isUnderlined)
  }

  /// The style of `role`, or of `disabled` while the toggle is disabled.
  private func style(_ role: StyleRole, in roles: StyleRoles) -> Style {
    roles[configuration.isEnabled ? role : .disabled]
  }

  /// `text` as spans whose blank cells take no style, unless the style shows on a blank.
  private func spans(_ text: String, style: Style) -> [TextSpan] {
    guard case .none = style.underlineStyle else {
      return [TextSpan(text, style: style)]
    }
    let words = text.split(separator: " ", omittingEmptySubsequences: false)
    return words.enumerated().flatMap { index, word in
      let span = TextSpan(String(word), style: style)
      return index == 0 ? [span] : [TextSpan(" "), span]
    }
  }

  /// `text` wrapped in `rect`, its blank cells unstyled.
  private func write(
    _ text: String, style: Style, in rect: Rect, region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    write(spans(text, style: style), in: rect, region: &region, environment: environment)
  }

  /// `spans` wrapped in `rect`.
  private func write(
    _ spans: [TextSpan], in rect: Rect, region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    region.with(rect) { region in
      var state: Void = ()
      TesseraCore.Text(spans).render(in: &region, state: &state, environment: environment)
    }
  }

  /// `note` wrapped in `rect`, each row ending at its right edge.
  private func writeTrailing(
    _ note: ControlNote, in rect: Rect, region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let words = TesseraCore.Text(note.text)
    let rows = words.wrappedRows(in: rect.size.columns).prefix(rect.size.rows)
    for (line, range) in rows.enumerated() {
      var row = words.content[range]
      while row.last?.isWhitespace == true {
        row.removeLast()
      }
      let columns = min(cellWidth(of: String(row)), rect.size.columns)
      write(
        note.spans(of: row, in: environment.styleRoles),
        in: Rect(
          origin: TerminalPosition(
            column: rect.origin.column + rect.size.columns - columns,
            row: rect.origin.row + line),
          size: TerminalSize(columns: columns, rows: 1)),
        region: &region, environment: environment)
    }
  }

  /// The checkbox: a sign in bold between brackets, which take the error colour in a field
  /// that shows an error. A row under three cells from `position` draws the sign alone.
  private func drawCheckbox(
    carriesFocus: Bool, at position: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let mark: GlyphMark =
      configuration.isMixed
      ? .checkboxMixed : configuration.isOn ? .checkboxOn : .checkboxOff
    let glyph = mark.glyph(in: environment.charset).text
    let columns = min(TogglePlan.boxColumns, region.bounds.size.columns - position.column)
    let isWhole = columns == TogglePlan.boxColumns
    if carriesFocus {
      region.write(
        isWhole ? glyph : String(glyph.dropFirst().dropLast()), at: position,
        style: roles.solid(.focus))
      return
    }
    let bracket: Style
    if roles.inputs.tier == .monochrome, configuration.isEnabled {
      // The sign says the state, and the brackets stay plain.
      bracket = roles[.primary]
    } else {
      bracket = style(
        environment.isFieldInvalid ? .error : isFilled ? .accent : .secondary, in: roles)
    }
    var sign = bracket
    if configuration.isEnabled {
      sign.attributes.insert(.bold)
    }
    let signSpan = TextSpan(
      String(glyph.dropFirst().dropLast()), style: isFilled ? sign : Style())
    write(
      isWhole
        ? [
          TextSpan(String(glyph.prefix(1)), style: bracket), signSpan,
          TextSpan(String(glyph.suffix(1)), style: bracket),
        ] : [signSpan],
      in: Rect(origin: position, size: TerminalSize(columns: columns, rows: 1)),
      region: &region, environment: environment)
  }

  /// The filled box: the sign's cell on its fill between caps, or, without colour, in
  /// ASCII, and where the fill paints nothing, between brackets. A row under three cells from
  /// `position` draws the middle cell alone, a hollow dot for an off box with no fill.
  private func drawBox(
    carriesFocus: Bool, at position: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let mark = configuration.isMixed ? GlyphMark.boxMixed : .boxTick
    let sign = isFilled ? mark.glyph(in: charset).text : " "
    let columns = min(TogglePlan.boxColumns, region.bounds.size.columns - position.column)
    let isWhole = columns == TogglePlan.boxColumns
    let row = Rect(origin: position, size: TerminalSize(columns: columns, rows: 1))
    let middle = TerminalPosition(
      column: position.column + (isWhole ? 1 : 0), row: position.row)

    var fill: Style?
    var ink = Style()
    if charset != .ascii, roles.inputs.tier != .monochrome {
      if !configuration.isEnabled {
        fill = roles[.surface]
        ink = roles[.disabled].merging(roles[.surface])
      } else {
        ink =
          carriesFocus
          ? roles.solid(.focus)
          : isFilled ? roles.solid(.accent) : roles[.offFill]
        fill = ink
      }
    }
    guard let capStyle = fill?.chipCaps else {
      var style = style(isFilled ? roles.markAccent : .secondary, in: roles)
      if carriesFocus {
        style = roles[.focus]
        style.underlineStyle = .single
      }
      // One or two cells hold no brackets, so an off box takes a mark of its own.
      let narrow = isFilled ? sign : GlyphMark.dotHollow.glyph(in: charset).text
      write(
        isWhole ? "[\(sign)]" : narrow, style: style, in: row, region: &region,
        environment: environment)
      return
    }
    region.write(sign, at: middle, style: ink)
    guard isWhole else {
      return
    }
    let caps = CapShape.squared.caps(in: charset)
    // Without its fill an off box would be three blank cells: its ends turn to brackets.
    region.write(caps.leading, at: position, style: capStyle.ending(.openingBracket))
    region.write(
      caps.trailing,
      at: TerminalPosition(column: position.column + 2, row: position.row),
      style: capStyle.ending(.closingBracket))
  }
}
