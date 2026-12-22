import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Whether a ``Switch``'s mark is a box or a track with a thumb.
@_spi(Looks) public enum SwitchMarkLook: KindLook {
  /// `☑` while on and `☐` while off, in one cell, as the design page draws.
  case box
  /// A four-cell track whose thumb stands at the right while on and at the left while off.
  case track
}

/// Whether a disabled ``Switch`` draws the reason it is disabled.
@_spi(Looks) public enum SwitchReasonLook: KindLook {
  /// The reason is the switch's tooltip and draws nothing, as the design page draws.
  case hidden
  /// The reason draws where the hint stands while the switch is disabled.
  case inHintPlace
}

/// Which side of its label a ``Switch``'s mark stands on in the `default` look.
@_spi(Looks) public enum SwitchSideLook: KindLook {
  /// At the right edge of the row, as the design page draws.
  case after
  /// Before the label, as in the `compact` look.
  case before
}

/// Whether a ``Switch`` shows its state as a mark or as a word.
@_spi(Looks) public enum SwitchWordLook: KindLook {
  /// The mark, as the design page draws.
  case mark
  /// The word `on` or `off` in the mark's place.
  case word
}

/// A setting that is on or off and takes effect at once (`switch`): a settings row, a
/// compact mark with its label, or two named sides.
///
/// The `default` look fills its row, the label and its hint at the left and the mark, `☑`
/// or `☐`, at the right edge; the label wraps and the mark stays on its first row. The
/// `compact` look is the mark, a blank cell and the label, as wide as its content. The
/// `segment` look draws both sides, ``labels(off:on:)`` or `Off` and `On`, the chosen one
/// solid between caps; the sides take the row under a label they do not fit beside, and a
/// width that holds no sides draws the mark. It draws no hint. Without a label the mark or
/// the sides stand alone. Inside a field, a switch with no label and no variant of its own
/// draws the word `true` or `false`.
///
/// A switch takes focus, which its label shows, or its mark or word when it has no label.
/// Space and Enter ask for the other state, and in the `segment` look Left and Right ask
/// for the side they point to. A click, a press and its release on the switch, asks for the
/// other state, or, on a side, for that side. Asking goes to the action of
/// ``onChange(_:)``, and asking for the state the switch already draws asks nothing: the
/// switch draws what the program sets, so the program answers by setting `isOn`. A
/// disabled switch takes no focus, key or press.
@_spi(Kinds) public struct Switch: InteractiveKind {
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
  /// A muted line under the label.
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
      SwitchLeaf(
        face: face, isFocused: environment.isFocused && disabled == nil)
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

  /// This switch dimmed and inert, with `reason` as its tooltip.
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
      return Self.press
    case .release(.left), .release(nil):
      guard pointer.pressEvent == Self.press, pointer.isOnPressedView else {
        return nil
      }
      return sideChange(under: pointer) ?? Self.change(!isOn)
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

  /// The change that asks for the side of a segment under the pointer; `nil` off the sides.
  private func sideChange(under pointer: PointerEvent) -> DescribedEvent? {
    let plan = SwitchPlan(
      face, width: pointer.size.columns, environment: pointer.environment)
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

// MARK: - The environment

private enum IsInFieldKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether a field holds this place and draws the label beside it, so a switch with no
  /// label of its own draws its word.
  package var isInField: Bool {
    get { self[IsInFieldKey.self] }
    set { self[IsInFieldKey.self] = newValue }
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
    /// The mark, or the `on` or `off` that stands in its place.
    case mark(Glyph)
    /// The two sides of a segment, each its cells: a word and a cell on each side of it.
    case sides(off: Int, on: Int)
    /// The `true` or `false` of a switch in a field.
    case word(String)

    var columns: Int {
      switch self {
      case .mark(let glyph): glyph.cells
      case .sides(let off, let on): off + on
      case .word(let word): word.count
      }
    }
  }

  /// The cells between a label and a control after it.
  private static let gap = 2

  private(set) var control: Control
  private(set) var controlColumn = 0
  private(set) var controlRow = 0
  /// The first column of the label and the hint.
  private(set) var textColumn = 0
  /// The cells the label and the hint wrap in; zero when neither draws.
  private(set) var textWidth = 0
  private(set) var labelRows = 0
  private(set) var hint: String?
  private(set) var hintRows = 0
  private(set) var size = TerminalSize(columns: 0, rows: 1)

  /// The plan of `face` in `width` cells, or in its natural width when `width` is `nil`.
  init(_ face: SwitchFace, width: Int?, environment: EnvironmentValues) {
    control = Self.control(for: face, width: width, environment: environment)
    let controlWidth = control.columns
    guard let label = face.label else {
      size = TerminalSize(columns: min(controlWidth, width ?? controlWidth), rows: 1)
      return
    }
    let naturalLabel = Self.size(of: label, width: nil, environment: environment)
    if case .sides = control {
      placeSides(
        beside: label, naturalColumns: naturalLabel.columns, width: width,
        environment: environment)
      return
    }
    // A segment draws no hint, with its sides or with the mark that stands in for them.
    if face.variant != .segment {
      hint = Self.hint(of: face, environment: environment)
    }
    var naturalText = naturalLabel.columns
    if let hint {
      naturalText = max(
        naturalText, Self.size(of: hint, width: nil, environment: environment).columns)
    }
    let isCompact = face.variant == .compact
    let columns: Int
    if isCompact || environment.kindLooks.switchSide == .before {
      var markColumns = controlWidth
      if case .mark(let glyph) = control {
        markColumns = cellWidth(of: glyph.beforeLabel)
      }
      let natural = markColumns + naturalText
      columns = isCompact ? min(natural, width ?? natural) : width ?? natural
      textColumn = markColumns
      textWidth = max(columns - markColumns, 0)
    } else {
      columns = width ?? naturalText + Self.gap + controlWidth
      textWidth = max(columns - Self.gap - controlWidth, 0)
      controlColumn = max(columns - controlWidth, 0)
    }
    guard textWidth > 0 else {
      // No room for a word beside the mark: the mark alone.
      controlColumn = 0
      size = TerminalSize(columns: columns, rows: 1)
      return
    }
    labelRows = Self.size(of: label, width: textWidth, environment: environment).rows
    if let hint {
      hintRows = Self.size(of: hint, width: textWidth, environment: environment).rows
    }
    size = TerminalSize(columns: columns, rows: max(labelRows + hintRows, 1))
  }

  /// The control `face` draws: its sides where they fit, the word of a field, or the mark.
  private static func control(
    for face: SwitchFace, width: Int?, environment: EnvironmentValues
  ) -> Control {
    if face.variant == .segment {
      let words = face.sideWords
      let off = cellWidth(of: words.off) + 2
      let on = cellWidth(of: words.on) + 2
      if off + on <= width ?? off + on {
        return .sides(off: off, on: on)
      }
    } else if face.variant == nil, face.label == nil, environment.isInField {
      return .word(face.isOn ? "true" : "false")
    }
    return .mark(mark(isOn: face.isOn, environment: environment))
  }

  private static func mark(isOn: Bool, environment: EnvironmentValues) -> Glyph {
    let charset = environment.charset
    let looks = environment.kindLooks
    if looks.switchWord == .word {
      return Glyph(isOn ? " on" : "off")
    }
    switch looks.switchMark {
    case .box:
      let row =
        isOn
        ? GlyphRow(nerdFont: "\u{F14A}", "☑", ascii: "[x]")
        : GlyphRow(nerdFont: "\u{F096}", "☐", ascii: "[ ]")
      return row.glyph(in: charset)
    case .track:
      let row =
        isOn
        ? GlyphRow("━━━●", ascii: "---*") : GlyphRow("○───", ascii: "o---")
      return row.glyph(in: charset)
    }
  }

  /// The line under the label: the hint, or, while the switch is disabled with a reason
  /// that draws in the row, the reason.
  private static func hint(of face: SwitchFace, environment: EnvironmentValues)
    -> String?
  {
    if environment.kindLooks.switchReason == .inHintPlace,
      case .reason(let reason)? = face.disabled
    {
      return reason
    }
    return face.hint
  }

  static func size(
    of text: String, width: Int?, environment: EnvironmentValues
  ) -> TerminalSize {
    var state: Void = ()
    return TesseraCore.Text(text).sizeThatFits(
      ProposedSize(width: width, height: nil), state: &state, environment: environment)
  }

  /// `rows` rows of the text column from `row` down.
  func textRect(row: Int, rows: Int) -> Rect {
    Rect(
      origin: TerminalPosition(column: textColumn, row: row),
      size: TerminalSize(columns: textWidth, rows: rows))
  }

  /// The label beside the sides where the row holds both and two blank cells, and else the
  /// sides at the right edge of the row under the label.
  private mutating func placeSides(
    beside label: String, naturalColumns: Int, width: Int?,
    environment: EnvironmentValues
  ) {
    let sidesWidth = control.columns
    let columns = width ?? naturalColumns + Self.gap + sidesWidth
    let isStacked = naturalColumns + Self.gap + sidesWidth > columns
    textWidth = isStacked ? columns : columns - Self.gap - sidesWidth
    labelRows = Self.size(of: label, width: textWidth, environment: environment).rows
    controlColumn = max(columns - sidesWidth, 0)
    controlRow = isStacked ? labelRows : 0
    size = TerminalSize(columns: columns, rows: max(controlRow + 1, labelRows))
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
    SwitchPlan(face, width: proposal.width, environment: environment).size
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
    if let hint = plan.hint, plan.textWidth > 0 {
      write(
        hint, style: style(.secondary, in: roles),
        in: plan.textRect(row: plan.labelRows, rows: plan.hintRows), region: &region,
        environment: environment)
    }
    let position = TerminalPosition(column: plan.controlColumn, row: plan.controlRow)
    // With no label of its own, the mark or the word is what shows the focus.
    let carriesFocus = isFocused && face.label == nil
    switch plan.control {
    case .mark(let glyph):
      var mark = style(face.isOn ? accent(in: roles) : .secondary, in: roles)
      if carriesFocus {
        mark = roles[.focus]
      }
      write(
        glyph.text, style: mark,
        in: Rect(origin: position, size: TerminalSize(columns: glyph.cells, rows: 1)),
        region: &region, environment: environment)
    case .word(let word):
      region.write(
        word, at: position,
        style: carriesFocus
          ? roles[.focus] : style(face.isOn ? .success : .secondary, in: roles))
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

  /// The role of an on mark and of the chosen side's caps: `accent`, and plain without
  /// colour, where the glyphs say the state and `accent` is bold.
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
    region.with(rect) { region in
      var state: Void = ()
      TesseraCore.Text(spans(text, style: style)).render(
        in: &region, state: &state, environment: environment)
    }
  }

  /// One side of a segment, `width` cells from `position`: solid between caps when chosen,
  /// and else on the well.
  private func drawSide(
    _ word: String, width: Int, isChosen: Bool, at position: TerminalPosition,
    in region: inout RenderRegion, environment: EnvironmentValues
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
    region.write(word, at: wordPosition, style: solid)
    region.write(
      capText(caps.leading, style: capStyle).content, at: position, style: capStyle)
    region.write(
      capText(caps.trailing, style: capStyle).content,
      at: TerminalPosition(column: position.column + width - 1, row: position.row),
      style: capStyle)
  }
}
