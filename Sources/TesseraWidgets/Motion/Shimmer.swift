import TesseraCore

/// A label with one band of light sweeping across it, left to right (`shimmer`): a
/// "working" message.
@_spi(Kinds) public struct Shimmer: KindView {
  package static var role: String { "shimmer" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("mode", \.mode),
      KindProp("palette", \.palette),
    ]
  }

  /// The text the band sweeps across.
  public var text: Spans
  /// How the band moves.
  public var mode: ShimmerMode?
  /// The colors of the sweep.
  public var palette: ShimmerPalette?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A shimmer over `text`.
  public init(_ text: some SpansConvertible) {
    self.text = text.spans
  }

  /// This shimmer with its band moving as `mode`.
  public func mode(_ mode: ShimmerMode) -> Self {
    setting(\.mode, mode)
  }

  /// This shimmer with the three colors of its sweep.
  public func palette(_ palette: ShimmerPalette) -> Self {
    setting(\.palette, palette)
  }
}
