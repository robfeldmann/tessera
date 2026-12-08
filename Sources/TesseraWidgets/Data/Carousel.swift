import TesseraCore

/// Slides, one shown at a time: images, or any other view (`carousel`).
@_spi(Kinds) public struct Carousel<Content: View>: KindView {
  package static var role: String { "carousel" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("index", \.index),
      KindProp("loop", \.isLooping),
      KindProp("variant", \.variant),
      KindProp("slideHeight", \.slideHeight),
    ]
  }

  /// The slide shown, from 0.
  public var index: Int?
  /// Whether moving past either end wraps around.
  public var isLooping = false
  /// The carousel's look.
  public var variant: CarouselVariant?
  /// The height of every slide.
  public var slideHeight: CarouselHeight?

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A carousel of the slides `content`, showing the one at `index`: the position the
  /// user moved to is replaced when `index` changes.
  public init(index: Int? = nil, @ViewBuilder content: () -> Content) {
    self.index = index
    self.content = content()
  }

  /// This carousel's look.
  public func variant(_ variant: CarouselVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This carousel wrapping around past either end when `loop` is true; off, the ends
  /// stop.
  public func loop(_ loop: Bool = true) -> Self {
    setting(\.isLooping, loop)
  }

  /// This carousel's slides as tall as `height`: a picture covers it, any other slide sits
  /// inside it with a margin and is clipped.
  public func slideHeight(_ height: CarouselHeight) -> Self {
    setting(\.slideHeight, height)
  }
}
