import TesseraCore
import TesseraTerminalCore

/// A row of a list (`item`): a label, with a detail, a value, an icon and key hints.
///
/// The row is the one a ``List`` draws: a gutter, the icon where the charset has a glyph for
/// it, the label, the detail after it, and the value and the key hints at the right edge,
/// one cell in from it. The detail and the value are `secondary`, the hints are keycaps, and
/// a disabled row is drawn in `disabled` throughout. A `tone` colours the icon, or the
/// label when the icon has no glyph in the charset or there is no icon. In a list the list
/// marks the selected row and takes the keys and the clicks, and the row takes none of its
/// own but draws the pointer over it; outside a list the row is not selected and is no
/// focus stop, and a click on it reports to the action of ``onSelect(_:)``.
@_spi(Kinds) public struct Item: InteractiveKind {
  package static var role: String { "item" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("label", \.label),
      KindProp("detail", \.detail),
      KindProp("value", \.value),
      KindProp("icon", \.icon),
      KindProp("hint", \.hint),
      KindProp("disabled", \.isDisabled),
    ]
  }

  /// The row's text.
  public var label: Spans
  /// The text after its label.
  public var detail: Spans?
  /// The value at its end.
  public var value: Spans?
  /// The icon before its label.
  public var icon: IconName?
  /// The keys shown at its end, display only.
  public var hint: [String] = []
  /// Whether it is dimmed and cannot be chosen.
  public var isDisabled = false

  /// What a click on a row outside a list does.
  private var selectAction: (() -> Void)?

  /// The pointer over the row, and a press for an item with an action of its own: a list
  /// takes the presses on the items it holds.
  package var pointerEvents: PointerInterest {
    selectAction == nil ? .hover : [.hover, .presses]
  }

  /// A press does the same wherever it lands, so one on the label is one here.
  package var actsOnLabelPress: Bool {
    true
  }

  public var body: some View {
    ItemRowLeaf(
      row: ItemRow(
        label: label, detail: detail, value: value, icon: icon, hint: hint,
        isDisabled: isDisabled),
      isEnabled: !isDisabled)
  }

  /// A row reading `label`.
  public init(_ label: some SpansConvertible) {
    self.label = label.spans
  }

  /// This row with `detail` after its label.
  public func detail(_ detail: (any SpansConvertible)?) -> Self {
    setting(\.detail, detail?.spans)
  }

  /// This row with `value` at its end.
  public func value(_ value: (any SpansConvertible)?) -> Self {
    setting(\.value, value?.spans)
  }

  /// This row led by `icon`.
  public func icon(_ icon: IconName?) -> Self {
    setting(\.icon, icon)
  }

  /// This row showing the keys `first` and `more` at its end, display only.
  public func hint(_ first: String, _ more: String...) -> Self {
    setting(\.hint, [first] + more)
  }

  /// This row showing `keys` at its end, display only.
  public func hint(_ keys: [String]) -> Self {
    setting(\.hint, keys)
  }

  /// This row dimmed and not choosable when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.isDisabled, disabled)
  }

  /// This row doing `action` when it is clicked outside a list.
  public func onSelect(_ action: @escaping () -> Void) -> Self {
    var row = self
    row.selectAction = action
    return row
  }
}

/// The row drawn by ``ItemRow``.
private struct ItemRowLeaf: Equatable, LeafView {
  var row: ItemRow
  /// Whether the item asks for the pointer, so a part under it is this row and not one of a
  /// view around it.
  var isEnabled: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? row.idealWidth(in: environment), rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    row.draw(
      in: &region, context: environment.listRow,
      isHovered: isEnabled && environment.hoveredPart != nil, environment: environment)
  }
}

extension Item {
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    pointer.kind == .press(.left) ? DescribedEvent(name: "select") : nil
  }

  /// A row draws the pointer over it where a press on it acts: in an enabled row of a list
  /// that shows its rows' hover, and outside a list with an action of its own. The row and
  /// not the list asks, so a move from one row to another evaluates those two rows and no
  /// other.
  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    guard let row = environment.listRow else {
      return selectAction != nil
    }
    return row.isEnabled && environment.rowHover
  }

  /// The whole row is one part.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  /// Choosing the item acts for the app, as a menu item does.
  package func activates(by event: DescribedEvent) -> Bool {
    event.name == "select"
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", let selectAction else {
      return .ignored
    }
    selectAction()
    return .handled
  }

  /// This row as a list holds it: without the action of ``onSelect(_:)``, since the list
  /// takes the click and the key that select a row.
  package func listed() -> Item {
    var row = self
    row.selectAction = nil
    return row
  }
}

extension Item: _CopyableTextView {
  /// The label, the detail and the value, as the row reads. The icon and the key hints are
  /// no words of it.
  package var copyableText: String {
    [label, detail, value].compactMap { $0?.runs.labelText }.joined(separator: " ")
  }
}
