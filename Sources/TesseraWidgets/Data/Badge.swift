import TesseraCore

/// A small rounded pill with plain text, tinted by its tone (`badge`).
@_spi(Kinds) public struct Badge: KindView {
  package static var role: String { "badge" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text)
    ]
  }

  /// The pill's text, plain.
  public var text: String

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A badge reading `text`.
  public init(_ text: String) {
    self.text = text
  }
}
