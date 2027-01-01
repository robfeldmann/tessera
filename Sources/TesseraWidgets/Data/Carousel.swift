@_spi(Kinds) import TesseraCore

/// Shows its children one at a time, each as a slide, which may be a picture or any other
/// view.
///
/// Give it a binding to the slide shown, counted from 0, and the arrows, the keys and a swipe
/// move it:
///
/// ```swift
/// @State private var shot = 0
///
/// Carousel(index: $shot) {
///   Image("overview.png", alt: "Overview")
///   Image("errors.png", alt: "Errors")
/// }
/// ```
///
/// The other form holds the slide itself, and reports a move to ``onChange(_:)``. Without
/// that action it is only read: it takes no focus, key or press and draws no arrows. A
/// `.constant` binding is read the same way, whatever actions it has.
///
/// Every slide is as tall as the others, 11 rows unless ``slideHeight(lines:)`` says another
/// number, so a move never shifts what is under it. A slide stands in a ring, but a picture
/// fills its slide and a card keeps its own. A slide is named by its `help`, else its title
/// or `alt`; the carousel reads those through a view that holds nothing else, such as a
/// frame, but not through a view of the app's own, which only `help` names. The row under the
/// slides says where the user is, and each ``CarouselStyle`` says it its own way.
///
/// A carousel that can move is one stop of the Tab order. ← and → move it one slide, Home and
/// End go to the first and the last, as do a press on an arrow, a dot, a tile or a slide that
/// peeks in, and one horizontal swipe moves it one slide. Only the slide shown takes focus,
/// keys and presses.
///
/// Inside `disabled()` a carousel takes no focus, key or press. It is not drawn dimmed.
public struct Carousel<Content: View>: View {
  private let binding: Binding<Int>?
  private let number: Int?
  private let content: Content
  private var isLooping = false
  private var height: CarouselHeight?
  private var changeAction: ((Int) -> Void)?

  public var body: some View {
    var control = CarouselControl(
      index: binding?.wrappedValue ?? number, isBound: binding != nil, slides: content
    )
    .loop(isLooping)
    if let height {
      control = control.slideHeight(height)
    }
    guard binding?.isConstant != true, binding != nil || changeAction != nil else {
      return control
    }
    return control.onChange { [binding, changeAction] slide in
      binding?.wrappedValue = slide
      changeAction?(slide)
    }
  }

  /// A carousel over the views in `content`, opening at `index`, the first without one. The
  /// user can move away from there, and a new `index` from the program moves the carousel to
  /// it. Without an `index` the slide shown stays up as slides come and go around it.
  public init(index: Int? = nil, @ViewBuilder content: () -> Content) {
    binding = nil
    number = index
    self.content = content()
  }

  /// A carousel over the views in `content` that shows and changes `index`, counted from 0.
  /// An index outside the slides shows the nearest of them.
  public init(index: Binding<Int>, @ViewBuilder content: () -> Content) {
    binding = index
    number = nil
    self.content = content()
  }

  /// This carousel wrapping around past either end when `loop` is true; off, the ends
  /// stop.
  public func loop(_ loop: Bool = true) -> Self {
    var carousel = self
    carousel.isLooping = loop
    return carousel
  }

  /// This carousel with every slide `lines` rows high, and at least 3. A picture, or a view
  /// that draws its own ring, fills that height; the carousel frames anything else, leaving
  /// space around it, and cuts off what does not fit.
  public func slideHeight(lines: Int) -> Self {
    slideHeight(.lines(lines))
  }

  /// This carousel with the slide height a description states.
  @_spi(Kinds) public func slideHeight(_ height: CarouselHeight) -> Self {
    var carousel = self
    carousel.height = height
    return carousel
  }

  /// This carousel calling `action` with the slide a person moved it to, after writing it to
  /// the binding, if it has one.
  public func onChange(_ action: @escaping (Int) -> Void) -> Self {
    var carousel = self
    carousel.changeAction = action
    return carousel
  }
}
