import TesseraCore

/// A value, or a range, dragged along a track (`slider`).
@_spi(Kinds) public struct Slider: KindView {
  package static var role: String { "slider" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("bounds", \.bounds),
      KindProp("step", \.step),
      KindProp("label", \.label),
      KindProp("unit", \.unit),
      KindProp("format", \.format),
      KindProp("ticks", \.ticks),
      KindProp("variant", \.variant),
      KindProp("disabled", \.disabledState),
    ]
  }

  /// The value, or the two ends of a range.
  public var value: SliderValue
  /// The ends of the track; 0 to 100 without.
  public var bounds: SliderBounds?
  /// What the value moves by; a hundredth of the span's order of magnitude without.
  public var step: Double?
  /// The slider's name.
  public var label: String?
  /// The text after a number.
  public var unit: String?
  /// How the value reads.
  public var format: SliderFormat?
  /// The ticks under the track.
  public var ticks: SliderTicks?
  /// The slider's look.
  public var variant: SliderVariant?
  /// Whether the slider is dimmed and inert, and why.
  public var disabledState: InputDisabled?

  package var descriptionLabel: String? { label }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// A slider named `label` at `value`, between the ends of `bounds` and moving by `step`.
  public init(
    _ label: String? = nil, value: Double, in bounds: ClosedRange<Double>? = nil,
    step: Double? = nil
  ) {
    self.label = label
    self.value = .single(value)
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// A range slider named `label` with two thumbs at `values`, between the ends of `bounds`
  /// and moving by `step`.
  public init(
    _ label: String? = nil, values: ClosedRange<Double>,
    in bounds: ClosedRange<Double>? = nil, step: Double? = nil
  ) {
    self.label = label
    self.value = .range(values)
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// This slider writing its number after `unit`.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This slider reading its value as `format`.
  public func format(_ format: SliderFormat) -> Self {
    setting(\.format, format)
  }

  /// This slider with `ticks` under its track.
  public func ticks(_ ticks: SliderTicks) -> Self {
    setting(\.ticks, ticks)
  }

  /// This slider's look.
  public func variant(_ variant: SliderVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This slider dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This slider dimmed and inert, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }
}
