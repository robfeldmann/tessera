import TesseraCore

/// A notice in the window's toast layer, which the node itself draws nothing of
/// (`toast`).
///
/// It shows when first drawn and whenever its text, detail or time limit changes.
@_spi(Kinds) public struct Toast: KindView {
  package static var role: String { "toast" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("sub", \.sub),
      KindProp("ttl", \.ttl),
    ]
  }

  /// The message.
  public var text: String
  /// A mono detail after the message: its first line only, at most 120 characters.
  public var sub: String?
  /// How many milliseconds the toast stays at most.
  public var ttl: Int?

  package var descriptionLabel: String? { text }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// A notice saying `text`, with `sub` in mono after it.
  public init(_ text: String, sub: String? = nil) {
    self.text = text
    self.sub = sub
  }

  /// This toast taken down after `milliseconds`; it can only shorten the stay.
  public func ttl(_ milliseconds: Int?) -> Self {
    setting(\.ttl, milliseconds)
  }
}
