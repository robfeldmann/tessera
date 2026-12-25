import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a radio group shows.
struct RadioFace: Equatable {
  let label: String?
  let options: [PickerMenuOption]
  /// The place of the chosen option.
  let chosen: Int?
  /// The place of the option that shows the focus, while the group has it.
  let focused: Int?
  /// Whether the options stand side by side where they fit.
  let isRow: Bool
  let disabled: Disabling?

  /// The words under the option at `place`. In a disabled group they are dimmed, and the
  /// group's own reason stands once, under them all.
  func note(at place: Int) -> ControlNote? {
    let option = options[place]
    return ControlNote(
      hint: option.hint, disabled: option.disabled ?? disabled.map { _ in .yes })
  }
}

// MARK: - Layout

/// Where a radio group draws its label and its options at a width: the one layout the
/// sizing, the drawing and the pointer share. A width that holds no label beside a mark has
/// the marks alone.
struct RadioPlan {
  /// Where an option stands: its mark at `column` and `row`, its label beside the mark, and
  /// its note under the label.
  struct Place {
    var column = 0
    var row = 0
    /// The cells its label wraps in.
    var textWidth = 0
    /// The cells of the mark, the blank and the label a press acts on.
    var pressWidth = 0
    var labelRows = 1
    var noteRows = 0
  }

  enum Target: Equatable {
    /// The group's own label.
    case label
    /// The mark or the label of the option at this place.
    case option(Int)
  }

  /// The blank cells between two options in a row.
  private static let gap = 3

  /// The cells of a mark.
  let markWidth: Int

  private(set) var labelWidth = 0
  private(set) var labelRows = 0
  private(set) var places: [Place] = []
  private(set) var noteRow = 0
  private(set) var noteRows = 0
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  /// The first cell of an option's label, from its mark.
  var textColumn: Int { markWidth + 1 }

  /// The plan of `face` in `width` cells, or in its natural width when `width` is `nil`.
  init(_ face: RadioFace, width: Int?, environment: EnvironmentValues) {
    markWidth = GlyphMark.radioOn.glyph(in: environment.charset).text.count
    // A label needs a cell beside the mark and its blank.
    if let width, width < markWidth + 2 {
      let columns = min(width, markWidth)
      places = face.options.indices.map { Place(row: $0, pressWidth: columns) }
      size = TerminalSize(columns: columns, rows: places.count)
      return
    }

    func natural(_ text: String?) -> TerminalSize {
      text.map { Self.size(of: $0, width: nil, environment: environment) }
        ?? TerminalSize(columns: 0, rows: 0)
    }
    let titles = face.options.map { natural($0.title) }
    let notes = face.options.indices.map(face.note(at:))
    let groupNote = ControlNote(disabled: face.disabled)
    let label = natural(face.label)
    let around = max(label.columns, natural(groupNote?.text).columns)
    let room = width ?? Int.max

    let rowWidth = titles.reduce(-Self.gap) { $0 + textColumn + $1.columns + Self.gap }
    let isRow =
      face.isRow && !titles.isEmpty && rowWidth <= room
      && titles.allSatisfy { $0.rows <= 1 } && notes.allSatisfy { $0 == nil }
    let options =
      isRow
      ? rowWidth
      : zip(titles, notes).map { title, note in
        textColumn + max(title.columns, natural(note?.text).columns)
      }.max() ?? 0
    let columns = min(max(around, options), room)

    func rows(of text: String?, width: Int) -> Int {
      text.map { Self.rows(of: $0, width: width, environment: environment) } ?? 0
    }
    labelWidth = min(label.columns, columns)
    labelRows = rows(of: face.label, width: columns)
    var column = 0
    var row = labelRows
    for (index, title) in titles.enumerated() {
      let textWidth = isRow ? title.columns : columns - textColumn
      let place = Place(
        column: column, row: row, textWidth: textWidth,
        pressWidth: textColumn + min(title.columns, textWidth),
        labelRows: isRow ? 1 : rows(of: face.options[index].title, width: textWidth),
        noteRows: rows(of: notes[index]?.text, width: textWidth))
      places.append(place)
      if isRow {
        column += place.pressWidth + Self.gap
      } else {
        row += place.labelRows + place.noteRows
      }
    }
    noteRow = isRow ? row + 1 : row
    noteRows = rows(of: groupNote?.text, width: columns)
    size = TerminalSize(columns: columns, rows: noteRow + noteRows)
  }

  private static func size(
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
    return max(size(of: text, width: width, environment: environment).rows, 1)
  }

  /// What a press at `position` acts on: nothing on a note or between two options.
  func target(at position: TerminalPosition) -> Target? {
    if (0..<labelRows).contains(position.row), (0..<labelWidth).contains(position.column)
    {
      return .label
    }
    return places.firstIndex { place in
      (place.row..<place.row + place.labelRows).contains(position.row)
        && (place.column..<place.column + place.pressWidth).contains(position.column)
    }.map(Target.option)
  }
}

// MARK: - Drawing

/// The cells of a radio group.
struct RadioLeaf: Equatable, LeafView {
  let face: RadioFace

  func sizeThatFits(
    _ proposal: ProposedSize, state _: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    RadioPlan(face, width: proposal.width, environment: environment).size
  }

  func render(
    in region: inout RenderRegion, state _: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let plan = RadioPlan(face, width: columns, environment: environment)
    let roles = environment.styleRoles
    if let label = face.label, plan.labelRows > 0 {
      let role: StyleRole =
        face.disabled != nil ? .disabled : face.focused != nil ? .focus : .primary
      write(
        TextSpan.words(label[...], style: roles[role]),
        in: Rect(column: 0, row: 0, columns: columns, rows: plan.labelRows),
        region: &region, environment: environment)
    }
    for (index, place) in plan.places.enumerated() {
      drawMark(
        at: index, place, isCut: columns < plan.markWidth, in: &region,
        environment: environment)
      guard place.textWidth > 0 else {
        continue
      }
      let column = place.column + plan.textColumn
      write(
        title(at: index, in: roles),
        in: Rect(
          column: column, row: place.row, columns: place.textWidth, rows: place.labelRows),
        region: &region, environment: environment)
      if let note = face.note(at: index) {
        write(
          note.spans(in: roles),
          in: Rect(
            column: column, row: place.row + place.labelRows, columns: place.textWidth,
            rows: place.noteRows),
          region: &region, environment: environment)
      }
    }
    if let note = ControlNote(disabled: face.disabled), plan.noteRows > 0 {
      write(
        note.spans(in: roles),
        in: Rect(column: 0, row: plan.noteRow, columns: columns, rows: plan.noteRows),
        region: &region, environment: environment)
    }
  }

  private func isDisabled(at index: Int) -> Bool {
    face.disabled != nil || face.options[index].isDisabled
  }

  private func title(at index: Int, in roles: StyleRoles) -> [TextSpan] {
    let title = face.options[index].title
    guard index == face.focused else {
      let style = roles[isDisabled(at: index) ? .disabled : .primary]
      return TextSpan.words(title[...], style: style)
    }
    var style = roles[.focus]
    style.underlineStyle = .single
    return [TextSpan(title, style: style)]
  }

  /// The mark of the option at `index`. The three cells of an ASCII one have their brackets
  /// quieter than the sign; where they are cut, a mark of one cell stands for them.
  private func drawMark(
    at index: Int, _ place: RadioPlan.Place, isCut: Bool, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isChosen = index == face.chosen
    // Without colour the dot says the choice: `accent` is bold there, `secondary` dim.
    let isMonochrome = roles.inputs.tier == .monochrome
    var edge = roles[isMonochrome ? .primary : isChosen ? .accent : .secondary]
    var sign = edge
    if isDisabled(at: index) {
      edge = roles[.disabled]
      sign = edge
    } else if environment.isFieldInvalid {
      edge = roles[.error]
      sign = edge
    } else if isChosen {
      sign.attributes.insert(.bold)
    }
    let mark: GlyphMark =
      switch (isChosen, isCut) {
      case (true, false): .radioOn
      case (true, true): .selectionMember
      case (false, false): .radioOff
      case (false, true): .dotHollow
      }
    let glyph = mark.glyph(in: environment.charset).text
    for (offset, character) in glyph.enumerated() where character != " " {
      region.write(
        String(character),
        at: TerminalPosition(column: place.column + offset, row: place.row),
        style: character == "(" || character == ")" ? edge : sign)
    }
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
}
