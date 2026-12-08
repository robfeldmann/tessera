import TesseraCore

/// A framed panel: a head of an icon, a title, muted meta and a status chip over a body,
/// which may fold (`card`).
///
/// The head is a title, or a view in the `head` slot; the `end` slot is drawn at the head's
/// right end.
package struct Card<Content: View, Head: View, End: View>: KindView {
  package static var role: String { "card" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("head", \.title),
      KindProp("icon", \.icon),
      KindProp("meta", \.meta),
      KindProp("status", \.status),
      KindProp("collapsible", \.isCollapsible),
      KindProp("collapsed", \.isCollapsed),
      KindProp("preview", \.preview),
      KindProp("selected", \.isSelected),
      KindProp("inset", \.isInset),
      KindProp("variant", \.variant),
    ]
  }

  /// The head's title, when the head is not a view.
  package var title: Spans?
  /// The head's icon.
  package var icon: IconName?
  /// Muted text after the title.
  package var meta: Spans?
  /// The state chip in the head.
  package var status: WorkStatus?
  /// Whether the head folds the card.
  package var isCollapsible = false
  /// Whether the card starts folded.
  package var isCollapsed = false
  /// The lines shown while folded.
  package var preview: CardPreview?
  /// Whether the card is drawn with an accent ring.
  package var isSelected = false
  /// Whether the body fills the card edge to edge.
  package var isInset = false
  /// The card's look.
  package var variant: CardVariant?

  private let content: Content
  private let head: Head
  private let end: End

  package var label: String? { title?.plainText }

  package var body: some View {
    FallbackBox(Self.role, title: label) {
      Slot("head", head)
      Slot(content)
      Slot("end", end)
    }
  }

  /// A card whose head holds `header`, after `icon`, then `meta` in muted text, holding
  /// `content`, with `end` at the head's right end.
  package init(
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder header: () -> Head,
    @ViewBuilder end: () -> End
  ) {
    self.icon = icon
    self.meta = meta?.spans
    self.content = content()
    head = header()
    self.end = end()
  }

  /// This card with a chip of its state.
  package func status(_ status: WorkStatus?) -> Self {
    setting(\.status, status)
  }

  /// This card with a head that folds it.
  package func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// This card starting folded, when it is collapsible.
  package func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }

  /// This card drawn with an accent ring.
  package func selected(_ selected: Bool = true) -> Self {
    setting(\.isSelected, selected)
  }

  /// This card's lines shown while it is folded; `nil` shows none.
  package func preview(_ preview: CardPreview?) -> Self {
    setting(\.preview, preview)
  }

  /// This card with no padding around its body.
  package func inset(_ inset: Bool = true) -> Self {
    setting(\.isInset, inset)
  }

  /// This card's look.
  package func variant(_ variant: CardVariant) -> Self {
    setting(\.variant, variant)
  }
}

extension Card where End == EmptyView {
  /// A card whose head holds `header`, after `icon`, then `meta`, holding `content`.
  package init(
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder header: () -> Head
  ) {
    self.init(icon: icon, meta: meta, content: content, header: header) {}
  }
}

extension Card where Head == EmptyView {
  /// A card headed `title` after `icon`, then `meta` in muted text, holding `content`, with
  /// `end` at the head's right end.
  package init(
    _ title: some SpansConvertible,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder end: () -> End
  ) {
    self.init(icon: icon, meta: meta, content: content, header: {}, end: end)
    self.title = title.spans
  }
}

extension Card where Head == EmptyView, End == EmptyView {
  /// A card headed `title` after `icon`, then `meta` in muted text, holding `content`.
  package init(
    _ title: some SpansConvertible,
    icon: IconName? = nil,
    meta: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(title, icon: icon, meta: meta, content: content) {}
  }
}
