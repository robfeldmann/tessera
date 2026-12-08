import TesseraCore

/// An inline activity indicator, optionally followed by a label (`spinner`).
///
/// It sizes to its content and never shrinks.
@_spi(Kinds) public struct Spinner: KindView {
  package static var role: String { "spinner" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("style", \.style),
      KindProp("label", \.label),
    ]
  }

  /// The indicator.
  public var style: SpinnerStyle?
  /// The text after the indicator.
  public var label: Spans?

  package var descriptionLabel: String? { label?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// A spinner drawn as `style`, followed by `label`.
  public init(_ label: (any SpansConvertible)? = nil, style: SpinnerStyle? = nil) {
    self.label = label?.spans
    self.style = style
  }
}
