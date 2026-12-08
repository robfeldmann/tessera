import TesseraCore

/// A button that opens a popover of rows (`menu`). Choosing a row runs its act.
@_spi(Kinds) public struct Menu: KindView {
  package static var role: String { "menu" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("text", \.text),
      KindProp("icon", \.icon),
      KindProp("trigger", \.trigger),
      KindProp("caret", \.hasCaret),
      KindProp("controlSize", \.controlSize),
      KindProp("variant", \.variant),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
      KindProp("align", \.align),
      KindProp("disabled", \.disabled),
    ]
  }

  /// The popover's rows.
  public var items: [MenuItem]
  /// The trigger's text.
  public var text: String?
  /// The icon in the trigger.
  public var icon: IconName?
  /// The trigger's look.
  public var trigger: ButtonVariant?
  /// Whether the trigger shows a caret.
  public var hasCaret = false
  /// The trigger's size.
  public var controlSize: ControlSize?
  /// The popover's look.
  public var variant: MenuVariant?
  /// Whether the popover is open.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The id of the highlighted row.
  public var active: String?
  /// The edge of the trigger the popover lines up with.
  public var align: MenuAlign?
  /// Whether, and why, the menu is dimmed and cannot open.
  public var disabled: Disabling?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A menu of `items`, whose trigger shows `text` and `icon`.
  public init(_ text: String? = nil, icon: IconName? = nil, items: [MenuItem]) {
    self.text = text
    self.icon = icon
    self.items = items
  }

  /// This menu's trigger look.
  public func trigger(_ variant: ButtonVariant) -> Self {
    setting(\.trigger, variant)
  }

  /// This menu's trigger size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This menu's popover look.
  public func variant(_ variant: MenuVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This menu's popover lined up with `alignment` of its trigger.
  public func align(_ alignment: MenuAlign) -> Self {
    setting(\.align, alignment)
  }

  /// This menu's trigger with a caret, when `caret` is true.
  public func caret(_ caret: Bool = true) -> Self {
    setting(\.hasCaret, caret)
  }

  /// This menu open when `open` is true, closed otherwise.
  public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This menu with the row whose id is `active` highlighted.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menu dimmed and unable to open when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? Disabling.yes : nil)
  }

  /// This menu dimmed and unable to open, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, Disabling.reason(reason))
  }
}
