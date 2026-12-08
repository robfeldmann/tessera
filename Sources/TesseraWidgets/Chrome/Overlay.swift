import TesseraCore

/// A glass card floating over the view in the layer region, centered or anchored, or a
/// sheet or drawer docked to an edge of it (`overlay`).
///
/// Its children go in the card's body. The `end` slot is drawn at the right end of the title
/// row, and `foot` in a footer bar under the body.
@_spi(Kinds) public struct Overlay<Content: View, End: View, Foot: View>: KindView {
  package static var role: String { "overlay" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("anchor", \.anchor),
      KindProp("side", \.side),
      KindProp("variant", \.variant),
      KindProp("size", \.size),
      KindProp("modal", \.isModal),
      KindProp("head", \.head),
      KindProp("icon", \.icon),
      KindProp("meta", \.meta),
    ]
  }

  /// Where the card goes in the layer.
  public var anchor: OverlayAnchor?
  /// The edge of the layer the overlay docks to.
  public var side: OverlaySide?
  /// How a docked overlay sits against its edge.
  public var variant: OverlayVariant?
  /// How large the overlay is.
  public var size: OverlaySize?
  /// Whether the overlay blocks the view under it with a dim backdrop.
  public var isModal = false
  /// The title.
  public var head: Spans?
  /// The icon before the title.
  public var icon: IconName?
  /// Muted text after the title.
  public var meta: Spans?

  private let content: Content
  private let end: End
  private let foot: Foot

  package var descriptionLabel: String? { head?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot("end", end)
      Slot(content)
      Slot("foot", foot)
    }
  }

  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide (a docked one's width or height), holding `content` with
  /// `end` at the title row's right end and `foot` in a footer bar.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End,
    @ViewBuilder foot: () -> Foot
  ) {
    self.head = head?.spans
    self.icon = icon
    self.meta = meta?.spans
    self.anchor = anchor
    self.side = side
    self.variant = variant
    self.size = size
    self.content = content()
    self.end = end()
    self.foot = foot()
  }

  /// This overlay blocking the view under it, with a dim backdrop that takes the pointer,
  /// when `modal` is true.
  public func modal(_ modal: Bool = true) -> Self {
    setting(\.isModal, modal)
  }
}

extension Overlay where End == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content` with `foot` in a footer bar.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder foot: () -> Foot
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: {}, foot: foot)
  }
}

extension Overlay where Foot == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content` with `end` at the title row's right
  /// end.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: end
    ) {}
  }
}

extension Overlay where End == EmptyView, Foot == EmptyView {
  /// An overlay titled `head` after `icon`, then `meta` in muted text, at `anchor` or
  /// docked to `side`, `size` wide, holding `content`.
  public init(
    _ head: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    anchor: OverlayAnchor? = nil,
    side: OverlaySide? = nil,
    variant: OverlayVariant? = nil,
    size: OverlaySize? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      head, icon: icon, meta: meta, anchor: anchor, side: side, variant: variant,
      size: size, content: content, end: {}, foot: {})
  }
}
