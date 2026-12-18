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
/// own; outside a list the row is not selected and is no focus stop, and a click on it
/// reports to the action of ``onSelect(_:)``.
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

  public var body: some View {
    EnvironmentReader { environment in
      let leaf = ItemRowLeaf(
        row: ItemRow(
          label: label, detail: detail, value: value, icon: icon, hint: hint,
          isDisabled: isDisabled))
      if let selectAction, !isDisabled, environment.listRow == nil {
        ItemClick(action: selectAction) { leaf }
      } else {
        leaf
      }
    }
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

/// The part of an item outside a list that takes a click. An item in a list has none: the
/// list takes the click and selects the row.
private struct ItemClick<Content: View>: DescribedView {
  let action: () -> Void
  let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "item.click")
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var body: some View {
    content
  }

  init(action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
    self.action = action
    self.content = content()
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    pointer.kind == .press(.left) ? DescribedEvent(name: "select") : nil
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select" else {
      return .ignored
    }
    action()
    return .handled
  }
}

/// The row drawn by ``ItemRow``.
private struct ItemRowLeaf: Equatable, LeafView {
  var row: ItemRow

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? row.idealWidth(in: environment), rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    row.draw(in: &region, context: environment.listRow, environment: environment)
  }
}
