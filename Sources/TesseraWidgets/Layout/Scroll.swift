import TesseraCore

/// A box that scrolls its children inside its bound instead of cutting them (`scroll`).
@_spi(Kinds) public struct Scroll<Content: View>: KindView {
  package static var role: String { "scroll" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("stick", \.stick),
      KindProp("pinned", \.isPinned),
      KindProp("bar", \.bar),
      KindProp("spacing", \.spacing),
      KindProp("noun", \.noun),
    ]
  }

  /// The scroll box's look.
  public var variant: ScrollVariant?
  /// The end kept in view while the content grows.
  public var stick: ScrollStick?
  /// Whether a stuck view follows its end; `nil` leaves it to the surface.
  public var isPinned: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// When the bar shows.
  public var bar: ScrollBar?
  /// The space between the children.
  public var spacing: Spacing?
  /// What the counts are called.
  public var noun: ScrollNoun?

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A scroll box of `content`, the surface's own gap apart.
  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// A scroll box of `content`, `spacing` apart.
  public init(spacing: Spacing, @ViewBuilder content: () -> Content) {
    self.init(content: content)
    self.spacing = spacing
  }

  /// This scroll box's look.
  public func variant(_ variant: ScrollVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This scroll box keeping `stick` in view while its content grows.
  public func stick(_ stick: ScrollStick) -> Self {
    setting(\.stick, stick)
  }

  /// Whether a stuck view follows its end.
  public func pinned(_ pinned: Bool) -> Self {
    setting(\.isPinned, pinned)
  }

  /// When the bar shows.
  public func bar(_ bar: ScrollBar) -> Self {
    setting(\.bar, bar)
  }

  /// The counts named `singular`, made plural with an `s`.
  public func noun(_ singular: String) -> Self {
    setting(\.noun, .regular(singular))
  }

  /// The counts named `singular` for one and `plural` for more.
  public func noun(_ singular: String, plural: String) -> Self {
    setting(\.noun, .irregular(singular: singular, plural: plural))
  }
}
