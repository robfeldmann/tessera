import TesseraCore

/// An on/off setting (`switch`): a settings row, a compact switch, or an Off | On segment.
@_spi(Kinds) public struct Switch: KindView {
  package static var role: String { "switch" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("isOn", \.isOn),
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("hint", \.hint),
      KindProp("labels", \.labels),
      KindProp("disabled", \.disabledState),
    ]
  }

  /// Whether the switch is on.
  public var isOn: Bool
  /// The switch's look.
  public var variant: SwitchVariant?
  /// The name of the setting; a labelled switch fills its row.
  public var label: String?
  /// A muted line under the label.
  public var hint: String?
  /// The texts of the segment look, off first.
  public var labels: SwitchLabels?
  /// Whether the switch is dimmed and inert, and why.
  public var disabledState: InputDisabled?

  package var descriptionLabel: String? { label }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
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
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This switch dimmed and inert, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }
}
