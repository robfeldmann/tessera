import TesseraCore

/// A value picked from a menu of options (`select`), optionally narrowed by a search.
@_spi(Kinds) public struct Select: KindView {
  package static var role: String { "select" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("options", \.options),
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("placeholder", \.placeholder),
      KindProp("controlSize", \.controlSize),
      KindProp("disabled", \.disabledState),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
      KindProp("search", \.isSearchable),
      KindProp("query", \.query),
      KindProp("cursor", \.cursor),
      KindProp("total", \.total),
      KindProp("emptyText", \.emptyText),
    ]
  }

  /// The value of the current option; the trigger shows its placeholder without one.
  public var selection: String?
  /// The options, in order.
  public var options: [SelectOption]
  /// The select's look.
  public var variant: SelectVariant?
  /// A muted label before the value on the trigger.
  public var label: String?
  /// The trigger's text without a value, and the search line's without a query.
  public var placeholder: String?
  /// The select's size.
  public var controlSize: ControlSize?
  /// Whether the select is dimmed and inert, and why.
  public var disabledState: InputDisabled?
  /// Whether the menu shows.
  public var isOpen = false
  /// The value of the highlighted option.
  public var active: String?
  /// Whether the select is a combobox with a search line.
  public var isSearchable = false
  /// The text drawn in the search line.
  public var query: String?
  /// The search caret, in UTF-16 units into the query.
  public var cursor: Int?
  /// The size of the whole set the options are drawn from.
  public var total: Int?
  /// The menu's text when it has no options.
  public var emptyText: String?

  package var descriptionLabel: String? { label }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// A select of `options`, in order, whose current value is `selection`.
  public init(_ options: [SelectOption], selection: String? = nil) {
    self.options = options
    self.selection = selection
  }

  /// This select with `label` muted before its value on the trigger.
  public func label(_ label: String) -> Self {
    setting(\.label, label)
  }

  /// This select showing `placeholder` on its trigger without a value, and on its search
  /// line without a query.
  public func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This select's look.
  public func variant(_ variant: SelectVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This select's size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This select dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This select dimmed and inert, with `reason` as its trigger's tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }

  /// This select with its menu showing when `on` is true.
  public func open(_ on: Bool = true) -> Self {
    setting(\.isOpen, on)
  }

  /// This select with the option whose value is `value` highlighted.
  public func active(_ value: String?) -> Self {
    setting(\.active, value)
  }

  /// This select a combobox with a search line when `search` is true.
  public func search(_ search: Bool = true) -> Self {
    setting(\.isSearchable, search)
  }

  /// This select with `query` drawn in its search line.
  public func query(_ query: String) -> Self {
    setting(\.query, query)
  }

  /// This select with the search caret at `cursor` UTF-16 units into the query.
  public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This select counting `total` options in the whole set.
  public func total(_ total: Int) -> Self {
    setting(\.total, total)
  }

  /// This select showing `text` in its menu when it has no options.
  public func emptyText(_ text: String) -> Self {
    setting(\.emptyText, text)
  }
}
