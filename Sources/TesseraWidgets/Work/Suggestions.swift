import TesseraCore

/// Prompts to ask next (`suggestions`): chips, numbered rows or small cards. It takes no
/// children.
@_spi(Kinds) public struct Suggestions: KindView {
  package static var role: String { "suggestions" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("items", \.items),
    ]
  }

  /// The suggestions' look.
  public var variant: SuggestionsVariant?
  /// The suggestions, in order.
  public var items: [SuggestionsItem]

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The suggestions `items` in order, in `variant`.
  public init(_ items: [SuggestionsItem], variant: SuggestionsVariant? = nil) {
    self.items = items
    self.variant = variant
  }
}
