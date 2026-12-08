import TesseraCore

/// A number that eases to each new value instead of jumping (`rate`), for throughput such
/// as tokens per second.
///
/// The first value shows at once. The view needs a stable identity to ease: a new one
/// starts over at its value.
@_spi(Kinds) public struct Rate: KindView {
  package static var role: String { "rate" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("unit", \.unit),
    ]
  }

  /// The value the display eases to.
  public var value: Double?
  /// The unit written after the value.
  public var unit: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A rate easing to `value`, followed by a space and `unit`.
  public init(_ value: Double? = nil, unit: String? = nil) {
    self.value = value
    self.unit = unit
  }
}
