import TesseraCore

/// What a pane, a card, a list, or a drop target shows when it has nothing yet (`empty`):
/// an icon, a title, one muted line, and the actions that fill it.
@_spi(Kinds) public struct Empty<Content: View>: KindView {
  package static var role: String { "empty" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("title", \.title),
      KindProp("text", \.text),
      KindProp("framed", \.isFramed),
      KindProp("over", \.isOver),
    ]
  }

  /// The empty state's look.
  public var variant: EmptyVariant?
  /// Its icon.
  public var icon: IconName?
  /// Its title.
  public var title: Spans?
  /// The muted line under the title.
  public var text: Spans?
  /// Whether an inline empty state is drawn in a hairline card.
  public var isFramed = false
  /// Whether a drag is over a drop zone.
  public var isOver = false

  private let content: Content

  package var descriptionLabel: String? { title?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// An empty state titled `title` after `icon`, with the muted line `text` and the
  /// actions `content`.
  public init(
    _ title: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    text: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title?.spans
    self.icon = icon
    self.text = text?.spans
    self.content = content()
  }

  /// This empty state's look.
  public func variant(_ variant: EmptyVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This inline empty state drawn in a hairline card.
  public func framed(_ framed: Bool = true) -> Self {
    setting(\.isFramed, framed)
  }

  /// This drop zone lit while a drag is over it.
  public func over(_ over: Bool = true) -> Self {
    setting(\.isOver, over)
  }
}

extension Empty where Content == EmptyView {
  /// An empty state titled `title` after `icon`, with the muted line `text` and no actions.
  public init(
    _ title: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    text: (any SpansConvertible)? = nil
  ) {
    self.init(title, icon: icon, text: text) {}
  }
}
