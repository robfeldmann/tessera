import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A control for something with two states, applied as soon as it is flipped (`switch`).
/// It can be a line in a settings list, a small box next to its label, or a pair of named
/// choices.
///
/// The box is three cells, a filled cell between caps: `▐✓▌` on an `accent` fill while on,
/// and a blank cell on a grey fill while off. Without colour, in ASCII, and where the fill
/// paints nothing it stands between brackets, `[✓]` or `[x]` and `[ ]`. A width under three
/// cells draws the middle cell alone.
///
/// In the `default` look the switch spans the row: label and hint start at the first column,
/// and the box ends at the last. A long label wraps while the box stays level with its
/// first line. `compact` draws the box, a space and the label, and is no wider than the box
/// and the longer of the label and the line under it need. While the switch is disabled
/// with a reason, the reason draws in italic in the hint's place. The `segment`
/// look draws both sides, ``labels(off:on:)`` or `Off` and `On`, the chosen one solid
/// between caps; the sides take the row under a label they do not fit beside, and the hint
/// or the reason then draws under them. A width that does not hold both sides draws the
/// chosen one alone, its name cut where it is too wide, and a width below nine cells draws
/// the box.
/// Without a label the box or the sides stand alone. Inside a field, a switch with no label
/// and no variant of its own draws the word `true` or `false`. A box or a word with no
/// label draws the hint or the reason under it, from its first column, where a second row is
/// offered. In a `row` field a switch with no label and the line under it end at the right
/// edge instead.
///
/// A switch takes focus, which its label shows, or its box or word when it has no label.
/// Space and Enter ask for the other state, and in the `segment` look Left and Right ask
/// for the side they point to. Clicking, which means pressing and releasing, works on the
/// label and on the box, word or side: a side asks for itself, anything else for the
/// opposite state. The hint and the reason do not react. Asking goes to the action of
/// ``onChange(_:)``, and asking for the state the switch already draws asks nothing: the
/// switch draws what the program sets, so the program answers by setting `isOn`. A
/// disabled switch takes no focus, key or press.
@_spi(Kinds) public struct Switch: Disablable, InteractiveKind {
  package static var role: String { "switch" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("isOn", \.isOn),
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("hint", \.hint),
      KindProp("labels", \.labels),
      KindProp("disabled", \.disabled),
    ]
  }

  /// Whether the switch is on.
  public var isOn: Bool
  /// The switch's look.
  public var variant: SwitchVariant?
  /// The name of the setting; a labelled switch fills its row unless it is `compact`.
  public var label: String?
  /// A quiet explanation below the name of the setting.
  public var hint: String?
  /// The texts of the segment look, off first.
  public var labels: SwitchLabels?
  /// Whether the switch is dimmed and inert, and why.
  public var disabled: Disabling?

  private var changeAction: ((Bool) -> Void)?

  private var face: SwitchFace {
    SwitchFace(
      isOn: isOn, variant: variant, label: label, hint: hint, labels: labels,
      disabled: disabled)
  }

  package var takesFocus: Bool {
    true
  }

  package var pointerEvents: PointerInterest {
    .presses
  }

  /// A press does the same wherever it lands, so one on the label is one here.
  package var actsOnLabelPress: Bool {
    true
  }

  package var keyBindings: [KeyDeclaration] {
    var keys = [
      KeyDeclaration(
        KeyPattern(.character(" ")), label: "toggle", event: Self.change(!isOn)),
      KeyDeclaration(
        KeyPattern(.enter), label: "toggle", event: Self.change(!isOn), isListed: false),
    ]
    if variant == .segment {
      keys += [
        KeyDeclaration(KeyPattern(.left), label: "choose", event: Self.change(false)),
        KeyDeclaration(KeyPattern(.right), label: "choose", event: Self.change(true)),
      ]
    }
    return keys
  }

  public var body: some View {
    EnvironmentReader { environment in
      // A view that takes no focus passes on the focus around it, so a disabled switch in
      // a focused pane reads `true`.
      let drawn = disabled(in: environment)
      SwitchLeaf(
        face: drawn.face, isFocused: environment.isFocused && drawn.disabled == nil)
    }
  }

  /// A switch named `label` that is on when `isOn` is true.
  public init(_ label: String? = nil, isOn: Bool) {
    self.label = label
    self.isOn = isOn
  }

  /// This switch's look.
  public func variant(_ variant: SwitchVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This switch with `hint` as a muted line under its label.
  public func hint(_ hint: String) -> Self {
    setting(\.hint, hint)
  }

  /// This segment switch showing `off` and `on` as its two texts.
  public func labels(off: String, on: String) -> Self {
    setting(\.labels, SwitchLabels(off: off, on: on))
  }

  /// This switch dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This switch dimmed and inert, with `reason` in italic under its label, or under the
  /// box, the word or the sides of a switch with none.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This switch doing `action` with the state a key or a click asks for.
  public func onChange(_ action: @escaping (_ isOn: Bool) -> Void) -> Self {
    var copy = self
    copy.changeAction = action
    return copy
  }
}

// MARK: - Interaction

extension Switch {
  /// The event a press on the switch sends, which its release on the switch follows with a
  /// ``change(_:)``: the switch takes the press and asks nothing.
  static let press = DescribedEvent(name: "press")

  /// The event that asks for the switch to be `isOn`.
  static func change(_ isOn: Bool) -> DescribedEvent {
    DescribedEvent(name: "change", value: .bool(isOn))
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      return plan(under: pointer).isPlain(pointer.position, in: pointer.size)
        ? nil : Self.press
    case .release(.left), .release(nil):
      guard pointer.pressEvent == Self.press, pointer.isOnPressedView else {
        return nil
      }
      let plan = plan(under: pointer)
      guard !plan.isPlain(pointer.position, in: pointer.size) else {
        return nil
      }
      return sideChange(under: pointer, in: plan) ?? Self.change(!isOn)
    default:
      return nil
    }
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard disabled == nil else {
      return .ignored
    }
    if event == Self.press {
      return .handled
    }
    guard event.name == "change", case .bool(let asked)? = event.value else {
      return .ignored
    }
    if asked != isOn {
      changeAction?(asked)
    }
    return .handled
  }

  private func plan(under pointer: PointerEvent) -> SwitchPlan {
    SwitchPlan(face, width: pointer.size.columns, environment: pointer.environment)
  }

  /// The change that asks for the side of a segment under the pointer; `nil` off the sides.
  private func sideChange(under pointer: PointerEvent, in plan: SwitchPlan)
    -> DescribedEvent?
  {
    guard case .sides(let off, let on) = plan.control,
      pointer.position.row == plan.controlRow
    else {
      return nil
    }
    let column = pointer.position.column - plan.controlColumn
    guard (0..<off + on).contains(column) else {
      return nil
    }
    return Self.change(column >= off)
  }
}

// MARK: - Layout

/// What a switch draws of its own values.
private struct SwitchFace: Equatable {
  var isOn: Bool
  var variant: SwitchVariant?
  var label: String?
  var hint: String?
  var labels: SwitchLabels?
  var disabled: Disabling?

  /// The words of the two sides, off first.
  var sideWords: (off: String, on: String) {
    (labels?.off ?? "Off", labels?.on ?? "On")
  }
}

/// Where a switch draws its label, its hint and its control at a width: the one layout the
/// sizing, the drawing and the pointer share.
private struct SwitchPlan {
  enum Control: Equatable {
    /// The chosen side of a segment alone, its cells: what a row that does not hold both
    /// sides draws.
    case chosenSide(Int)
    /// The box that shows the state.
    case box
    /// The two sides of a segment, each its cells: a word and a cell on each side of it.
    case sides(off: Int, on: Int)
    /// The `true` or `false` of a switch in a field.
    case word(String)

    var columns: Int {
      switch self {
      case .chosenSide(let columns): columns
      case .box: boxColumns
      case .sides(let off, let on): off + on
      case .word(let word): word.count
      }
    }
  }

  /// The cells of the box: a cap, the tick's cell, and a cap.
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
  private(set) var note: ControlNote?
  /// The first row of the line: under the label, or under the control of a switch with
  /// none.
  private(set) var noteRow = 0
  private(set) var noteRows = 0
  /// The columns a press acts on, in the rows above the line.
  private(set) var pressColumns = 0..<Int.max
  /// Whether the control and the line end at the right edge: the value column of a `row`
  /// field, which a switch with no label stands in.
  private(set) var isTrailing = false
  private(set) var size = TerminalSize(columns: 0, rows: 1)

  /// The plan of `face` in `width` cells, or in its natural width when `width` is `nil`.
  /// A switch with no label draws its line only where `height` offers a row for it.
  init(
    _ face: SwitchFace, width: Int?, height: Int? = nil, environment: EnvironmentValues
  ) {
    control = Self.control(for: face, width: width, environment: environment)
    let controlWidth = control.columns
    let line = ControlNote(hint: face.hint, disabled: face.disabled)
    guard let label = face.label else {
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
    note = line
    switch control {
    case .chosenSide, .sides:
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
    let columns: Int
    if face.variant == .compact {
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
      size = TerminalSize(columns: columns, rows: 1)
      return
    }
    if face.variant == .compact {
      // A longer line widens the switch past its label, and those cells are plain.
      pressColumns = 0..<textColumn + min(naturalLabel.columns, textWidth)
    }
    labelRows = Self.rows(of: label, width: textWidth, environment: environment)
    noteRow = labelRows
    if let note {
      noteRows = Self.rows(of: note.text, width: textWidth, environment: environment)
    }
    size = TerminalSize(columns: columns, rows: max(labelRows + noteRows, 1))
  }

  /// The control `face` draws: its sides where they fit, else the chosen one, the word of
  /// a field, or the box.
  private static func control(
    for face: SwitchFace, width: Int?, environment: EnvironmentValues
  ) -> Control {
    if face.variant == .segment {
      let words = face.sideWords
      let off = cellWidth(of: words.off) + 2
      let on = cellWidth(of: words.on) + 2
      guard let width, off + on > width else {
        return .sides(off: off, on: on)
      }
      if width >= sideFloor {
        return .chosenSide(min(face.isOn ? on : off, width))
      }
    } else if face.variant == nil, face.label == nil, environment.isInField {
      return .word(face.isOn ? "true" : "false")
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

  /// Whether `position`, in a switch of `frame`, is on the line or on the blank cells
  /// beside a control or a label that the line outgrows: cells no press acts on. A position
  /// outside the frame, or on the first cell, is that of a press handed to the switch from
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

/// The cells drawn by ``Switch``.
private struct SwitchLeaf: Equatable, LeafView {
  var face: SwitchFace
  var isFocused: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    SwitchPlan(
      face, width: proposal.width, height: proposal.height, environment: environment
    ).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = SwitchPlan(
      face, width: region.bounds.size.columns, environment: environment)
    let roles = environment.styleRoles
    if let label = face.label, plan.textWidth > 0 {
      var style = style(.primary, in: roles)
      if isFocused {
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
    // With no label of its own, the box or the word is what shows the focus.
    let carriesFocus = isFocused && face.label == nil
    switch plan.control {
    case .box:
      drawBox(
        carriesFocus: carriesFocus, at: position, in: &region, environment: environment)
    case .word(let word):
      region.write(
        word, at: position,
        style: carriesFocus
          ? roles[.focus] : style(face.isOn ? .success : .secondary, in: roles))
    case .chosenSide(let columns):
      let words = face.sideWords
      // With no label and no other side, the name is what shows the focus.
      drawSide(
        face.isOn ? words.on : words.off, width: columns, isChosen: true,
        isUnderlined: carriesFocus, at: position, in: &region, environment: environment)
    case .sides(let off, let on):
      let words = face.sideWords
      drawSide(
        words.off, width: off, isChosen: !face.isOn, at: position, in: &region,
        environment: environment)
      drawSide(
        words.on, width: on, isChosen: face.isOn,
        at: TerminalPosition(column: position.column + off, row: position.row),
        in: &region, environment: environment)
    }
  }

  /// The style of `role`, or of `disabled` while the switch is disabled.
  private func style(_ role: StyleRole, in roles: StyleRoles) -> Style {
    roles[face.disabled == nil ? role : .disabled]
  }

  /// The role of a bracketed on box and of the chosen side's caps: `accent`, and plain
  /// without colour, where the glyphs say the state and `accent` is bold.
  private func accent(in roles: StyleRoles) -> StyleRole {
    roles.inputs.tier == .monochrome ? .primary : .accent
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

  /// The box: the tick's cell on its fill between caps, or, without colour, in ASCII, and
  /// where the fill paints nothing, between brackets. A row under three cells from
  /// `position` draws the middle cell alone, a hollow dot for an off box with no fill.
  private func drawBox(
    carriesFocus: Bool, at position: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let tick = face.isOn ? GlyphMark.boxTick.glyph(in: charset).text : " "
    let columns = min(SwitchPlan.boxColumns, region.bounds.size.columns - position.column)
    let isWhole = columns == SwitchPlan.boxColumns
    let row = Rect(origin: position, size: TerminalSize(columns: columns, rows: 1))
    let middle = TerminalPosition(
      column: position.column + (isWhole ? 1 : 0), row: position.row)

    var fill: Style?
    var ink = Style()
    if charset != .ascii, roles.inputs.tier != .monochrome {
      if face.disabled != nil {
        fill = roles[.surface]
        ink = roles[.disabled].merging(roles[.surface])
      } else {
        ink =
          carriesFocus
          ? roles.solid(.focus)
          : face.isOn ? roles.solid(.accent) : roles[.offFill]
        fill = ink
      }
    }
    guard let capStyle = fill?.chipCaps else {
      var mark = style(face.isOn ? accent(in: roles) : .secondary, in: roles)
      if carriesFocus {
        mark = roles[.focus]
        mark.underlineStyle = .single
      }
      // One or two cells hold no brackets, so an off box takes a mark of its own.
      let narrow = face.isOn ? tick : GlyphMark.dotHollow.glyph(in: charset).text
      write(
        isWhole ? "[\(tick)]" : narrow, style: mark, in: row, region: &region,
        environment: environment)
      return
    }
    region.write(tick, at: middle, style: ink)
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

  /// One side of a segment, `width` cells from `position`: solid between caps when chosen,
  /// and else on the well. A chosen name the side does not hold ends in the cut mark.
  private func drawSide(
    _ word: String, width: Int, isChosen: Bool, isUnderlined: Bool = false,
    at position: TerminalPosition, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isDisabled = face.disabled != nil
    let blank = String(repeating: " ", count: width)
    let wordPosition = TerminalPosition(column: position.column + 1, row: position.row)
    guard isChosen else {
      let well = style(isFocused ? .primary : .secondary, in: roles)
        .merging(roles[.surface])
      // The well's blank cells carry its colours and none of the word's weight.
      var margin = well
      margin.attributes = []
      region.write(blank, at: position, style: margin)
      region.write(word, at: wordPosition, style: well)
      return
    }
    var solid = RoleFill.solid(.accent).style(in: roles)
    if isDisabled {
      solid = roles[.disabled]
      solid.attributes.insert(.reverse)
    }
    let caps = CapShape.squared.caps(in: environment.charset)
    var capStyle = roles[accent(in: roles)]
    if isDisabled {
      capStyle = roles[.disabled]
    } else if caps.inFill {
      capStyle = solid.chipCaps ?? capStyle
    }
    region.write(blank, at: position, style: solid)
    var wordStyle = solid
    if isUnderlined {
      wordStyle.underlineStyle = .single
    }
    region.with(
      Rect(origin: wordPosition, size: TerminalSize(columns: width - 2, rows: 1))
    ) { region in
      var state: Void = ()
      TesseraCore.Text(word, style: wordStyle).render(
        in: &region, state: &state, environment: environment)
    }
    region.write(
      capText(caps.leading, style: capStyle).content, at: position,
      style: capStyle.ending(.openingBracket))
    region.write(
      capText(caps.trailing, style: capStyle).content,
      at: TerminalPosition(column: position.column + width - 1, row: position.row),
      style: capStyle.ending(.closingBracket))
  }
}
