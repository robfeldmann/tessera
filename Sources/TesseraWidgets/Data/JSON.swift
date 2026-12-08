import TesseraCore

/// A JSON value drawn as an interactive tree, the way a browser's developer tools show an
/// object (`json`).
@_spi(Kinds) public struct JSON: KindView {
  package static var role: String { "json" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("open", \.open)
    ]
  }

  /// How many levels of containers start expanded.
  public var open: Int?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A JSON tree with the first `open` levels of containers expanded.
  public init(open: Int? = nil) {
    self.open = open
  }
}
