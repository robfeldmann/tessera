import TesseraCore

/// A JSON value drawn as an interactive tree, the way a browser's developer tools show an
/// object (`json`).
@_spi(Kinds) public struct JSON: KindView {
  package static var role: String { "json" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("open", \.open),
    ]
  }

  /// The value the tree shows.
  public var value: JSONValue
  /// How many levels of containers start expanded.
  public var open: Int?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A tree of `value` with the first `open` levels of containers expanded.
  public init(_ value: JSONValue, open: Int? = nil) {
    self.value = value
    self.open = open
  }
}
