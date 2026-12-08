import TesseraCore

/// A button in Tern's own look (`button`): a label, an icon, keycaps for the keys that do
/// the same, a variant and a size.
@_spi(Kinds) public struct Button: KindView {
  package static var role: String { "button" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("title", \.title),
      KindProp("icon", \.icon),
      KindProp("keyboardShortcut", \.keys),
      KindProp("variant", \.variant),
      KindProp("controlSize", \.controlSize),
      KindProp("pressed", \.isPressed),
      KindProp("disabled", \.disabledState),
      KindProp("busy", \.isBusy),
    ]
  }

  /// The label.
  public var title: String?
  /// The icon before the label; alone, it makes an icon button.
  public var icon: IconName?
  /// The keys of a chord drawn as one keycap after the label.
  public var keys: [String] = []
  /// The button's look.
  public var variant: ButtonVariant?
  /// The button's size.
  public var controlSize: ControlSize?
  /// Whether the button is drawn pressed, as a toggle that is on.
  public var isPressed = false
  /// Whether the button is dimmed and inert, and why.
  public var disabledState: InputDisabled?
  /// Whether the button shows a spinner and refuses clicks.
  public var isBusy = false

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A button labelled `title` after `icon`.
  public init(_ title: String, icon: IconName? = nil) {
    self.title = title
    self.icon = icon
  }

  /// A button that shows only `icon`.
  public init(icon: IconName) {
    self.icon = icon
  }

  /// This button showing the key `key` as a keycap after its label.
  public func keyboardShortcut(_ key: String) -> Self {
    setting(\.keys, [key])
  }

  /// This button showing `keys` as one keycap for the chord after its label.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This button showing the chord `first`, `second` and `more` as one keycap after its
  /// label.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    setting(\.keys, [first, second] + more)
  }

  /// This button's look.
  public func variant(_ variant: ButtonVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This button's size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This button drawn pressed when `pressed` is true.
  public func pressed(_ pressed: Bool = true) -> Self {
    setting(\.isPressed, pressed)
  }

  /// This button dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This button dimmed and inert, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }

  /// This button showing a spinner and refusing clicks when `busy` is true.
  public func busy(_ busy: Bool = true) -> Self {
    setting(\.isBusy, busy)
  }
}
