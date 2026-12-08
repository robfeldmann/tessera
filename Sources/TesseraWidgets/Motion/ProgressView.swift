import TesseraCore

/// A horizontal bar with an optional label after it (`progress`).
///
/// With a value the fill shows that fraction; without one the bar is indeterminate, a short
/// fill sliding across the track.
@_spi(Kinds) public struct ProgressView: KindView {
  package static var role: String { "progressView" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("label", \.label),
    ]
  }

  /// The fraction done, from 0 to 1; `nil` is indeterminate.
  public var value: Double?
  /// The text after the bar.
  public var label: Spans?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A bar `value` of the way full, followed by `label`.
  public init(_ value: Double? = nil, label: (any SpansConvertible)? = nil) {
    self.value = value
    self.label = label?.spans
  }
}
