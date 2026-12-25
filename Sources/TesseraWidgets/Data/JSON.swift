import TesseraCore

/// A JSON value to explore (`json`): objects and arrays are branches a reader can open and
/// close, as in a web inspector.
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
  /// The depth down to which objects and arrays are already open when the tree appears.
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
