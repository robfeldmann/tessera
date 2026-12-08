import TesseraCore

/// One segment of a `Status`: an icon, text and a tone, which draws as one segment on its
/// own outside a status (`seg`).
///
/// Its children sit between the icon and the text.
@_spi(Kinds) public struct Seg<Content: View>: KindView {
  package static var role: String { "seg" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("icon", \.icon),
      KindProp("side", \.side),
      KindProp("priority", \.priority),
    ]
  }

  /// The segment's text.
  public var text: Spans?
  /// The segment's icon.
  public var icon: IconName?
  /// The group the segment sits in.
  public var side: SegSide?
  /// The drop order when the strip is narrow: lower drops first.
  public var priority: Double?

  private let content: Content

  package var descriptionLabel: String? { text?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A segment of `text` after `icon`, in group `side`, dropped before segments of higher
  /// `priority` when the strip is narrow, with `content` between the icon and the text.
  public init(
    _ text: some SpansConvertible,
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.text = text.spans
    self.icon = icon
    self.side = side
    self.priority = priority
    self.content = content()
  }

  /// A segment of `icon` alone, in group `side`, dropped before segments of higher
  /// `priority` when the strip is narrow, with `content` after the icon.
  public init(
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.icon = icon
    self.side = side
    self.priority = priority
    self.content = content()
  }
}

extension Seg where Content == EmptyView {
  /// A segment of `text` after `icon`, in group `side`, dropped before segments of higher
  /// `priority` when the strip is narrow.
  public init(
    _ text: some SpansConvertible,
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil
  ) {
    self.init(text, icon: icon, side: side, priority: priority) {}
  }

  /// A segment of `icon` alone, in group `side`, dropped before segments of higher
  /// `priority` when the strip is narrow.
  public init(
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil
  ) {
    self.init(icon: icon, side: side, priority: priority) {}
  }
}
