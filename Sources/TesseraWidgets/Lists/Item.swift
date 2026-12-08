import TesseraCore

/// A row of a list (`item`): a label, with a detail, a value, an icon and key hints.
@_spi(Kinds) public struct Item: KindView {
  package static var role: String { "item" }

  package static var cells: KindCells { .fallback }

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

  package var descriptionLabel: String? { label.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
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
}
