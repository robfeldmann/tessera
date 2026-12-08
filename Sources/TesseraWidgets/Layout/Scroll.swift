import TesseraCore

/// A box that scrolls its children inside its bound instead of cutting them (`scroll`).
package struct Scroll<Content: View>: KindView {
  package static var role: String { "scroll" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("stick", \.stick),
      KindProp("pinned", \.isPinned),
      KindProp("bar", \.bar),
      KindProp("gap", \.spacing),
      KindProp("noun", \.noun),
    ]
  }

  /// The scroll box's look.
  package var variant: ScrollVariant?
  /// The end kept in view while the content grows.
  package var stick: ScrollStick?
  /// Whether a stuck view follows its end; `nil` leaves it to the surface.
  package var isPinned: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// When the bar shows.
  package var bar: ScrollBar?
  /// The space between the children.
  package var spacing: Spacing?
  /// What the counts are called.
  package var noun: ScrollNoun?

  private let content: Content

  package var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A scroll box of `content`, the surface's own gap apart.
  package init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// A scroll box of `content`, `spacing` apart.
  package init(spacing: Spacing, @ViewBuilder content: () -> Content) {
    self.init(content: content)
    self.spacing = spacing
  }

  /// This scroll box's look.
  package func variant(_ variant: ScrollVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This scroll box keeping `stick` in view while its content grows.
  package func stick(_ stick: ScrollStick) -> Self {
    setting(\.stick, stick)
  }

  /// Whether a stuck view follows its end.
  package func pinned(_ pinned: Bool) -> Self {
    setting(\.isPinned, pinned)
  }

  /// When the bar shows.
  package func bar(_ bar: ScrollBar) -> Self {
    setting(\.bar, bar)
  }

  /// The counts named `singular`, made plural with an `s`.
  package func noun(_ singular: String) -> Self {
    setting(\.noun, .regular(singular))
  }

  /// The counts named `singular` for one and `plural` for more.
  package func noun(_ singular: String, plural: String) -> Self {
    setting(\.noun, .irregular(singular: singular, plural: plural))
  }
}
