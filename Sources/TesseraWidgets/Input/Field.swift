import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

// swiftlint:disable sorted_enum_cases
// The default stands first.

/// Where a ``Field``'s error or warning draws.
@_spi(Looks) public enum FieldMessageLook: KindLook {
  /// Under the control, where the hint stands, as the design page draws.
  case under
  /// After the control on its first row, where the control still has 16 cells.
  case afterValue
}

/// Whether a ``Field``'s hint stays under its error or warning.
@_spi(Looks) public enum FieldHintLook: KindLook {
  /// The message takes the hint's place, as the design page draws.
  case replaced
  /// The hint stands under the message.
  case kept
}

/// Which side of its column a `grid` ``Field``'s label stands on.
@_spi(Looks) public enum FieldLabelSideLook: KindLook {
  /// Right-aligned, next to its control, as the design page draws.
  case right
  /// Left-aligned.
  case left
}

/// How wide the control of a `grid` ``Field`` is offered.
@_spi(Looks) public enum FieldWellLook: KindLook {
  /// The rest of the width, as the design page draws.
  case rest
  /// 24 cells, as in a `row` field.
  case cells
}

// swiftlint:enable sorted_enum_cases

/// A labelled place in a form (`field`): the label, the controls, then help or what is wrong
/// with the value.
///
/// `stacked`, the look without a variant, is the label over the control over the note.
/// `row` is the label at the left and the control at the right of one row, with a hairline
/// between two rows that follow each other in a column with no space between them. `grid`
/// right-aligns the labels in a column of ``labelWidth(_:)`` cells, so the controls of one
/// form line up. A `row` narrower than 34 cells and a `grid` whose control would have fewer
/// than 20 stack.
///
/// An error takes the place of a warning, and either takes the place of the hint. The label
/// shows focus while the focused view is in the field, names the one control of the field
/// for accessibility, and a press on its words or on the note's acts on the first control.
/// A field that is not enabled draws its own words disabled.
@_spi(Kinds)
public struct Field<Content: View>: ButtonHosting, KindView, _FocusWithinView,
  _RevealsWhole
{
  package static var role: String { "field" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("label", \.label),
      KindProp("hint", \.hint),
      KindProp("error", \.errorNote),
      KindProp("warning", \.warningNote),
      KindProp("required", \.isRequired),
      KindProp("labelWidth", \.labelWidth),
      KindProp("variant", \.variant),
    ]
  }

  /// The field's name.
  public var label: Spans?
  /// The help line, hidden while an error or a warning shows.
  public var hint: Spans?
  /// The error: a note and a ring on the control, or the ring alone.
  public var errorNote: FieldNote?
  /// The warning: a note and a ring on the control, or the ring alone; ignored while an
  /// error is set.
  public var warningNote: FieldNote?
  /// Whether the label carries a required mark.
  public var isRequired = false
  /// The width of the label column in the row and grid looks.
  public var labelWidth: Extent?
  /// The field's look.
  public var variant: FieldVariant?

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      let looks = environment.kindLooks
      let text = FieldWords(self, environment)
      FieldLayout(
        variant: variant ?? .stacked,
        labelWidth: labelWidth,
        looks: looks,
        hasMessage: text.hasMessage,
        isRuled: environment.isFieldRuled && variant == .row
      ) {
        FieldText(paragraphs: text.label)
        FieldText(paragraphs: text.label, alignsRight: true)
        FieldControlsLayout { Slot(FieldControls(content: content, name: label)) }
          .environment(\.isInField, true)
          .environment(\.isFieldInvalid, errorNote != nil)
          .environment(\.isFieldRuled, false)
          .environment(\.kindStackContext, nil)
        FieldText(paragraphs: text.note)
        FieldRule()
      }
    }
  }

  /// A field around `content`, named `label`, drawn as `variant`.
  public init(
    _ label: (any SpansConvertible)? = nil,
    variant: FieldVariant? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.label = label?.spans
    self.variant = variant
    self.content = content()
  }

  /// This field with `hint` as its help line, hidden while an error or a warning shows.
  public func hint(_ hint: some SpansConvertible) -> Self {
    setting(\.hint, hint.spans)
  }

  /// This field with `message` as an error note and a ring on its control. It wins over a
  /// warning.
  public func error(_ message: some SpansConvertible) -> Self {
    setting(\.errorNote, .message(message.spans))
  }

  /// This field in the error state when `isError` is true, with no note.
  public func error(_ isError: Bool = true) -> Self {
    setting(\.errorNote, isError ? .flag : nil)
  }

  /// This field with `message` as a warning note and a ring on its control. Ignored while
  /// an error is set.
  public func warning(_ message: some SpansConvertible) -> Self {
    setting(\.warningNote, .message(message.spans))
  }

  /// This field in the warning state when `isWarning` is true, with no note.
  public func warning(_ isWarning: Bool = true) -> Self {
    setting(\.warningNote, isWarning ? .flag : nil)
  }

  /// This field with a required mark on its label.
  public func required(_ required: Bool = true) -> Self {
    setting(\.isRequired, required)
  }

  /// This field with a label column `width` wide in the row and grid looks.
  public func labelWidth(_ width: Extent) -> Self {
    setting(\.labelWidth, width)
  }

  package func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(content, visit)
  }
}

// MARK: - Controls

/// The controls of a field, where the only control takes the field's label as its
/// accessible name.
private struct FieldControls<Content: View>: View, _ViewList {
  let content: Content
  let name: Spans?

  /// Whether `view` is a control or may hold one: text, and any other view a person cannot
  /// drive, is none, and a view the field cannot look into may be.
  private static func mayHoldControl(_ view: any View) -> Bool {
    if let described = view as? any DescribedView, described.isControl {
      return true
    }
    var holds = false
    let visit: (any View) -> Void = { holds = holds || mayHoldControl($0) }
    if let host = view as? any ButtonHosting {
      host._visitHostedChildren(visit)
    } else if let structural = view as? any _StructuralView {
      structural._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
        visit($0.view)
      }
    } else {
      return !(view is any DescribedView) && !(view is any LeafView)
    }
    return holds
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var controls = 0
    if name != nil {
      visitHosted(content) { controls += Self.mayHoldControl($0) ? 1 : 0 }
    }
    let name = controls == 1 ? name?.labelText : nil
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      guard let name, Self.mayHoldControl(child.view) else {
        visit(child)
        return
      }
      var child = child
      var props = child.environment.commonProps
      props.accessibilityLabel = name
      child.environment.nodeProps = props
      child.environmentOverrides.append(EnvironmentValues.nodePropsOverride)
      visit(child)
    }
  }
}

// MARK: - Rows

/// The children of a column, where a `row` field that follows a `row` field with no space
/// between them is told to draw the hairline that parts them. A hidden field parts nothing.
///
/// Every column holds one, so what stands above a `row` field is looked into only when
/// there is such a field to part from it.
///
/// A column puts this inside its `Slot`, which has to stay a view of its own for the node
/// tree to find the children in it.
struct FieldRows<Content: View>: View, _ViewList {
  private let content: Content
  /// Whether the column leaves no space between its children.
  private let isTight: Bool
  /// What stands right above the first child.
  private let above: RowAbove

  init(_ content: Content, spacing: Spacing?) {
    self.init(content, isTight: (spacing ?? Spacing.none).cells(along: .vertical) == 0)
  }

  private init(_ content: Content, isTight: Bool, above: RowAbove = .nothing) {
    self.content = content
    self.isTight = isTight
    self.above = above
  }

  /// `child`, which holds `list`, with the rows of that list parted as the column's are.
  private static func parting<List: _ViewList>(
    _ list: List, in child: _ViewChild, above: RowAbove
  ) -> _ViewChild {
    _ViewChild(
      slot: child.slot,
      view: FieldRows<List>(list, isTight: true, above: above),
      environment: child.environment,
      environmentOverrides: child.environmentOverrides)
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var above = above
    // The last type found to hold no field, as the text of a long list is: the views of it
    // that follow need no questions.
    var plain: Any.Type?
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      guard isTight else {
        visit(child)
        return
      }
      let type: Any.Type = Swift.type(of: child.view)
      if type == plain {
        above = .nothing
        visit(child)
        return
      }
      // Only a structural view holds others or is hidden.
      let isRow: Bool
      if let structural = child.view as? any _StructuralView {
        guard child.view.modifierProps.hidden != true else {
          visit(child)
          return
        }
        // The children of a `ForEach` or a condition stand in the column like any other.
        if let list = structural as? any _ViewList, !(child.view is any _SlotMarker) {
          if (list as? any FixedBlock)?.isInert == true {
            plain = type
            above = .nothing
            visit(child)
            return
          }
          visit(Self.parting(list, in: child, above: above))
          above = .list(list, child.environment, after: above)
          return
        }
        isRow = holdsLoneRowField(structural)
      } else if let field = child.view as? any FieldRow {
        isRow = field.isRow
      } else {
        plain = type
        isRow = false
      }
      var child = child
      if isRow, above.isRowField {
        child.environment.isFieldRuled = true
        child.environmentOverrides.append(.keyPath(\EnvironmentValues.isFieldRuled))
      }
      above = .view(child.view)
      visit(child)
    }
  }
}

/// A block of a view builder, whose type fixes the views it holds.
private protocol FixedBlock: _ViewList {}

extension TupleView: FixedBlock {}

extension FixedBlock {
  /// Whether the block has views and each of them holds no other and is no field, so that
  /// nothing in it is to be parted.
  var isInert: Bool {
    var count = 0
    var isPlain = true
    _visitChildren(in: EnvironmentValues(), environmentOverrides: []) { child in
      count += 1
      if child.view is any _StructuralView || child.view is any FieldRow {
        isPlain = false
      }
    }
    return count > 0 && isPlain
  }
}

/// What stands right above a place in a column.
private enum RowAbove {
  /// The views of a list, or, when it shows none, what stands above the list.
  indirect case list(any _ViewList, EnvironmentValues, after: Self)
  case nothing
  case view(any View)

  /// Whether the last shown view above is a `row` field.
  var isRowField: Bool {
    switch self {
    case .list(let list, let environment, let earlier):
      var above = earlier
      list._visitChildren(in: environment, environmentOverrides: []) { child in
        guard child.view.modifierProps.hidden != true else {
          return
        }
        if let list = child.view as? any _ViewList, !(child.view is any _SlotMarker) {
          above = .list(list, child.environment, after: above)
        } else {
          above = .view(child.view)
        }
      }
      return above.isRowField
    case .nothing:
      return false
    case .view(let view):
      return isLoneRowField(view)
    }
  }
}

/// Whether `view` is a `row` field, under any modifiers that hold it alone.
private func isLoneRowField(_ view: any View) -> Bool {
  if let structural = view as? any _StructuralView {
    return holdsLoneRowField(structural)
  }
  return (view as? any FieldRow)?.isRow == true
}

/// Whether `modifier` holds a `row` field and nothing else, and arranges no views itself.
private func holdsLoneRowField(_ modifier: any _StructuralView) -> Bool {
  guard !(modifier is any _ViewList),
    (modifier as? any _LayoutView)?._modifiesEachSubview != false
  else {
    return false
  }
  var held: [any View] = []
  modifier._visitChildren(in: EnvironmentValues(), environmentOverrides: []) {
    held.append($0.view)
  }
  return held.count == 1 && isLoneRowField(held[0])
}

/// A view a column may part from its neighbour with a hairline: a field.
private protocol FieldRow {
  var isRow: Bool { get }
}

extension Field: FieldRow {
  fileprivate var isRow: Bool { variant == .row }
}

// MARK: - Words

/// Text of a field with its mark: the label, the message or the hint.
private struct FieldParagraph: Equatable {
  /// The mark the text's rows start after, with the blank that follows it.
  var mark: TextSpan?
  var spans: [TextSpan]
}

/// What a field writes, styled for the states it is in.
private struct FieldWords {
  var label: [FieldParagraph] = []
  var note: [FieldParagraph] = []
  /// Whether the note opens with an error or a warning.
  var hasMessage = false

  init<Content: View>(_ field: Field<Content>, _ environment: EnvironmentValues) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let isDisabled = !environment.isEnabled
    let isFocused = environment.isFocusWithin
    let disabled = isDisabled ? roles[.disabled] : nil

    func styled(_ spans: Spans, in role: StyleRole, over: Style?) -> [TextSpan] {
      spans.runs.drawnAsText(in: charset).map { span in
        var drawn = span
        drawn.style = roles[role].merging(span.resolvedStyle(in: roles))
        if let over = disabled ?? over {
          drawn.style = drawn.style.merging(over)
        }
        drawn.look = nil
        return drawn
      }
    }
    /// The mark of an error or a warning, and the role it and its words draw in.
    func state(isError: Bool) -> (glyph: Glyph, role: StyleRole) {
      let icon: IconName = isError ? .x : .warn
      return (icon.glyph(in: charset), isError ? .error : .warning)
    }

    let isError = field.errorNote != nil
    let wrong = field.errorNote ?? field.warningNote
    var spans: [TextSpan] = []
    if let label = field.label {
      var over: Style?
      if isError {
        over = roles[.error]
      } else if isFocused {
        over = roles[.focus]
      }
      if isFocused {
        over?.attributes.insert(.bold)
      }
      spans = styled(
        label, in: environment.commonProps.tone?.role ?? .primary, over: over)
    }
    func mark(_ text: String, in role: StyleRole) {
      // A mark stays with the label's last word, one blank after it.
      let gap = spans.isEmpty ? "" : "\u{A0}"
      spans.append(TextSpan(gap + text, style: disabled ?? roles[role]))
    }
    if field.isRequired {
      mark(GlyphMark.required.glyph(in: charset).text, in: .error)
    }
    switch wrong {
    case .flag:
      let state = state(isError: isError)
      mark(state.glyph.text, in: state.role)
    case .message(let message) where message.plainText.isEmpty:
      let state = state(isError: isError)
      mark(state.glyph.text, in: state.role)
    case .message(let message):
      let state = state(isError: isError)
      let style = disabled ?? roles[state.role]
      note.append(
        FieldParagraph(
          mark: TextSpan(state.glyph.beforeLabel, style: style),
          spans: styled(message, in: state.role, over: roles[state.role])))
      hasMessage = true
    case nil:
      break
    }
    if !spans.isEmpty {
      label = [FieldParagraph(spans: spans)]
    }
    let showsHint: Bool =
      switch wrong {
      case nil, .flag: true
      case .message: hasMessage && environment.kindLooks.fieldHint == .kept
      }
    if showsHint, let hint = field.hint, !hint.plainText.isEmpty {
      note.append(FieldParagraph(spans: styled(hint, in: .secondary, over: nil)))
    }
  }
}

// MARK: - Layout

/// Where a field's label, controls and note stand at a width.
private struct FieldLayout: Layout {
  /// The narrowest `row` that keeps its control beside the label.
  private static var narrowestRow: Int { 34 }
  /// The fewest cells a `grid` leaves its control beside the label.
  private static var narrowestGridControl: Int { 20 }
  /// The cells a `row` offers its control, and the fewest it offers.
  private static var rowControl: ClosedRange<Int> { 16...24 }
  /// The cells between a label column and its control.
  private static var gap: Int { 2 }

  var variant: FieldVariant
  var labelWidth: Extent?
  var looks: KindLooks
  var hasMessage: Bool
  var isRuled: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    plan(width: proposal.width, subviews).size
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let plan = plan(width: bounds.size.columns, subviews)
    for index in subviews.indices {
      let frame = plan.frames[index]
      let origin = TerminalPosition(
        column: bounds.origin.column + (frame?.origin.column ?? 0),
        row: bounds.origin.row + (frame?.origin.row ?? 0))
      let size = frame?.size ?? TerminalSize(columns: 0, rows: 0)
      let proposal = ProposedSize(width: size.columns, height: size.rows)
      if frame == nil {
        subviews[index].place(
          at: origin, proposal: proposal, clip: Rect(origin: origin, size: size))
      } else {
        subviews[index].place(at: origin, proposal: proposal)
      }
    }
  }

  /// The field laid out `width` cells wide, or, with no width given, as wide as it measures
  /// at, so that placing it at the size it reports lays it out as it was measured.
  private func plan(width: Int?, _ subviews: Subviews) -> FieldPlan {
    let width = width ?? naturalWidth(subviews)
    var plan =
      switch variant {
      case .grid:
        grid(width: width, subviews)
      case .row:
        row(width: width, subviews)
      case .stacked:
        stacked(width: width, subviews)
      }
    if isRuled {
      plan.partFromAbove()
    }
    return plan
  }

  /// The width the field takes when none is given: what its parts take side by side, and
  /// no less than keeps the control of a `row` or a `grid` beside the label.
  private func naturalWidth(_ subviews: Subviews) -> Int {
    let label = subviews[0].sizeThatFits(.unspecified).columns
    switch variant {
    case .grid:
      let column = gridColumn(width: nil, subviews)
      let beside = controlAndNote(width: nil, subviews).columns
      return column + Self.gap + max(beside, Self.narrowestGridControl)
    case .row:
      let control = min(
        subviews[2].sizeThatFits(.unspecified).columns, Self.rowControl.upperBound)
      let note = subviews[3].sizeThatFits(.unspecified).columns
      // The label keeps the 16 cells a row holds back from its control.
      return max(
        max(label, 16) + Self.gap + control, note, Self.narrowestRow)
    case .stacked:
      return max(label, controlAndNote(width: nil, subviews).columns)
    }
  }

  /// The cells of a `grid` label column in a field `width` wide.
  private func gridColumn(width: Int?, _ subviews: Subviews) -> Int {
    guard let labelWidth else {
      return 12
    }
    return labelWidth.cells(of: width) ?? subviews[0].sizeThatFits(.unspecified).columns
  }

  private func stacked(width: Int, _ subviews: Subviews) -> FieldPlan {
    let label = subviews[0].sizeThatFits(ProposedSize(width: width, height: nil))
    var plan = FieldPlan()
    let beside = controlAndNote(width: width, subviews)
    plan.place(0, column: 0, row: 0, TerminalSize(columns: width, rows: label.rows))
    plan.place(beside, column: 0, row: label.rows, width: width)
    plan.size = TerminalSize(columns: width, rows: label.rows + beside.rows)
    return plan
  }

  private func row(width: Int, _ subviews: Subviews) -> FieldPlan {
    if width < Self.narrowestRow {
      return stacked(width: width, subviews)
    }
    let offered = min(
      max(width - 16 - Self.gap, Self.rowControl.lowerBound), Self.rowControl.upperBound)
    let drawn = subviews[2].sizeThatFits(ProposedSize(width: offered, height: nil))
    let control = TerminalSize(columns: min(drawn.columns, offered), rows: drawn.rows)
    let note = subviews[3].sizeThatFits(ProposedSize(width: width, height: nil))
    let labelColumn = max(width - control.columns - Self.gap, 0)
    let label = subviews[0].sizeThatFits(ProposedSize(width: labelColumn, height: nil))
    let top = max(label.rows, control.rows)
    var plan = FieldPlan()
    plan.place(0, column: 0, row: 0, TerminalSize(columns: labelColumn, rows: label.rows))
    plan.place(2, column: width - control.columns, row: 0, control)
    plan.place(3, column: 0, row: top, TerminalSize(columns: width, rows: note.rows))
    plan.size = TerminalSize(columns: width, rows: top + note.rows)
    return plan
  }

  private func grid(width: Int, _ subviews: Subviews) -> FieldPlan {
    let column = gridColumn(width: width, subviews)
    let rest = width - column - Self.gap
    if rest < Self.narrowestGridControl {
      return stacked(width: width, subviews)
    }
    let leading = looks.fieldLabelSide == .left
    let index = leading ? 0 : 1
    let label = subviews[index].sizeThatFits(ProposedSize(width: column, height: nil))
    let beside = controlAndNote(width: rest, subviews)
    var plan = FieldPlan()
    plan.place(index, column: 0, row: 0, TerminalSize(columns: column, rows: label.rows))
    plan.place(beside, column: column + Self.gap, row: 0, width: rest)
    plan.size = TerminalSize(columns: width, rows: max(label.rows, beside.rows))
    return plan
  }

  /// The controls and the note of a `stacked` or a `grid` field, in a column `width` wide:
  /// the note under the controls, or, where the look asks and the control keeps 16 cells, an
  /// error or a warning after them.
  private func controlAndNote(width: Int?, _ subviews: Subviews) -> ControlAndNote {
    var offered = width
    if variant == .grid, looks.fieldWell == .cells {
      offered = min(width ?? Self.rowControl.upperBound, Self.rowControl.upperBound)
    }
    if looks.fieldMessage == .afterValue, hasMessage {
      let note = subviews[3].sizeThatFits(.unspecified)
      let left = width.map { $0 - note.columns - 1 }
      if left.map({ $0 >= Self.rowControl.lowerBound }) ?? true {
        let proposal = [offered, left].compactMap(\.self).min()
        let control = subviews[2].sizeThatFits(ProposedSize(width: proposal, height: nil))
        return ControlAndNote(
          control: control,
          note: note,
          noteOrigin: TerminalPosition(column: control.columns + 1, row: 0))
      }
    }
    let control = subviews[2].sizeThatFits(ProposedSize(width: offered, height: nil))
    let note = subviews[3].sizeThatFits(ProposedSize(width: width, height: nil))
    return ControlAndNote(
      control: control,
      note: TerminalSize(columns: width ?? note.columns, rows: note.rows),
      noteOrigin: TerminalPosition(column: 0, row: control.rows))
  }
}

/// The controls and the note of a field, against the column they share.
private struct ControlAndNote {
  var control: TerminalSize
  var note: TerminalSize
  var noteOrigin: TerminalPosition

  var columns: Int { max(control.columns, noteOrigin.column + note.columns) }
  var rows: Int { max(control.rows, noteOrigin.row + note.rows) }
}

/// A field's size and the frame of each of its five views: the label at the left, the label
/// at the right, the controls, the note and the hairline. A view without a frame draws
/// nothing.
private struct FieldPlan {
  var size = TerminalSize(columns: 0, rows: 0)
  var frames: [Rect?] = [nil, nil, nil, nil, nil]

  /// Puts the hairline on the field's first row, and everything else a row down.
  mutating func partFromAbove() {
    frames = frames.map { frame in
      frame.map {
        Rect(
          origin: TerminalPosition(column: $0.origin.column, row: $0.origin.row + 1),
          size: $0.size)
      }
    }
    place(4, column: 0, row: 0, TerminalSize(columns: size.columns, rows: 1))
    size = TerminalSize(columns: size.columns, rows: size.rows + 1)
  }

  mutating func place(_ index: Int, column: Int, row: Int, _ size: TerminalSize) {
    frames[index] = Rect(
      origin: TerminalPosition(column: column, row: row), size: size)
  }

  mutating func place(_ beside: ControlAndNote, column: Int, row: Int, width: Int) {
    place(
      2, column: column, row: row,
      TerminalSize(columns: beside.control.columns, rows: beside.control.rows))
    place(
      3, column: column + beside.noteOrigin.column, row: row + beside.noteOrigin.row,
      TerminalSize(
        columns: min(beside.note.columns, max(width - beside.noteOrigin.column, 0)),
        rows: beside.note.rows))
  }
}

/// The controls of one field: one takes the width offered; several stand side by side at
/// their own widths, one blank cell apart, and wrap as whole controls.
private struct FieldControlsLayout: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    if subviews.count == 1 {
      return subviews[0].sizeThatFits(ProposedSize(width: proposal.width, height: nil))
    }
    return flow(width: proposal.width, subviews) { _, _, _ in }
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    if subviews.count == 1 {
      subviews[0].place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
      return
    }
    _ = flow(width: bounds.size.columns, subviews) { index, position, size in
      subviews[index].place(
        at: TerminalPosition(
          column: bounds.origin.column + position.column,
          row: bounds.origin.row + position.row),
        proposal: ProposedSize(width: size.columns, height: size.rows))
    }
  }

  private func flow(
    width: Int?,
    _ subviews: Subviews,
    _ place: (Int, TerminalPosition, TerminalSize) -> Void
  ) -> TerminalSize {
    var column = 0
    var row = 0
    var rowHeight = 0
    var widest = 0
    for index in subviews.indices {
      var size = subviews[index].sizeThatFits(.unspecified)
      if let width, size.columns > width {
        let narrowed = subviews[index].sizeThatFits(
          ProposedSize(width: width, height: nil))
        size = TerminalSize(columns: min(narrowed.columns, width), rows: narrowed.rows)
      }
      guard size.columns > 0, size.rows > 0 else {
        place(index, TerminalPosition(column: column, row: row), size)
        continue
      }
      var start = column == 0 ? 0 : column + 1
      if let width, column > 0, start + size.columns > width {
        row += rowHeight
        rowHeight = 0
        start = 0
      }
      place(index, TerminalPosition(column: start, row: row), size)
      column = start + size.columns
      rowHeight = max(rowHeight, size.rows)
      widest = max(widest, column)
    }
    return TerminalSize(columns: widest, rows: row + rowHeight)
  }
}

// MARK: - Drawing

/// The hairline above a `row` field that follows another.
private struct FieldRule: Equatable, LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: min(1, proposal.height ?? 1))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let glyph = GlyphMark.hairline.glyph(in: environment.charset)
    region.write(
      String(repeating: glyph.text, count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0), style: environment.styleRoles[.border])
  }
}

/// Text of a field: paragraphs wrapped between words, each row after its mark's column. A
/// press on a mark or a word of an enabled field goes to the field's first control.
private struct FieldText: Equatable, LeafView, _PressLabelView {
  private struct Row {
    var mark: TextSpan?
    var indent: Int
    var spans: [TextSpan]
    var columns: Int
  }

  var paragraphs: [FieldParagraph]
  var alignsRight = false

  /// Writes `span` from `column` of `row` and moves `column` past it. A no-break space,
  /// which holds a mark to its word, draws as a space.
  private static func write(
    _ span: TextSpan, at column: inout Int, row: Int, region: inout RenderRegion
  ) {
    let text =
      span.content.contains("\u{A0}")
      ? span.content.replacing("\u{A0}", with: " ") : span.content
    region.write(text, at: TerminalPosition(column: column, row: row), style: span.style)
    column += cellWidth(of: text)
  }

  /// The rows `paragraph` wraps into in `width` cells, the first with its mark.
  private static func rows(_ paragraph: FieldParagraph, width: Int?) -> [Row] {
    let indent = paragraph.mark.map { cellWidth(of: $0.content) } ?? 0
    let room = width.map { max($0 - indent, 0) } ?? Int.max
    guard room > 0 else {
      return [Row(mark: paragraph.mark, indent: indent, spans: [], columns: 0)]
    }
    let text = TesseraCore.Text(paragraph.spans)
    return text.wrappedRows(in: room).enumerated().map { line, range in
      let lower = text.content.utf8.distance(
        from: text.content.startIndex, to: range.lowerBound)
      var upper =
        lower + text.content.utf8.distance(from: range.lowerBound, to: range.upperBound)
      upper -= text.content[range].reversed().prefix { $0 == " " }.count
      var spans: [TextSpan] = []
      var columns = 0
      var offset = 0
      for span in text.spans {
        let end = offset + span.content.utf8.count
        let from = max(lower, offset)
        let to = min(upper, end)
        if from < to {
          var piece = span
          piece.content = String(
            Substring(span.content.utf8.dropFirst(from - offset).prefix(to - from)))
          columns += cellWidth(of: piece.content)
          spans.append(piece)
        }
        offset = end
      }
      return Row(
        mark: line == 0 ? paragraph.mark : nil, indent: indent, spans: spans,
        columns: columns)
    }
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let rows = paragraphs.flatMap { Self.rows($0, width: proposal.width) }
    let widest = rows.reduce(0) { max($0, $1.indent + $1.columns) }
    // Words aligned right take the whole column, to stand at its end.
    return TerminalSize(
      columns: alignsRight
        ? proposal.width ?? widest : min(widest, proposal.width ?? widest),
      rows: min(rows.count, proposal.height ?? rows.count))
  }

  /// The column the words of `row` start at in a text `width` cells wide.
  private func start(of row: Row, width: Int) -> Int {
    alignsRight ? max(width - row.columns, 0) : row.indent
  }

  func labelsPress(
    at cell: TerminalPosition, size: TerminalSize, environment: EnvironmentValues
  ) -> Bool {
    let rows = paragraphs.flatMap { Self.rows($0, width: size.columns) }
    guard environment.isEnabled, rows.indices.contains(cell.row) else {
      return false
    }
    let row = rows[cell.row]
    let start = start(of: row, width: size.columns)
    let isMark = row.mark != nil && cell.column == 0
    return isMark || (start..<start + row.columns).contains(cell.column)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let width = region.bounds.size.columns
    var line = 0
    for row in paragraphs.flatMap({ Self.rows($0, width: width) }) {
      if let mark = row.mark {
        region.write(
          mark.content, at: TerminalPosition(column: 0, row: line), style: mark.style)
      }
      var column = start(of: row, width: width)
      for span in row.spans {
        Self.write(span, at: &column, row: line, region: &region)
      }
      line += 1
    }
  }
}
