import TesseraCore

/// A disclosure group with no frame: a chevron and a head over a body indented past a rule
/// (`section`).
///
/// The head is text, or a view in the `header` slot.
@_spi(Kinds) public struct Section<Content: View, Head: View>: KindView {
  package static var role: String { "section" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("head", \.head),
      KindProp("collapsible", \.isCollapsible),
      KindProp("collapsed", \.isCollapsed),
    ]
  }

  /// The head's text, when the head is not a view.
  public var head: Spans?
  /// Whether the head folds the section.
  public var isCollapsible = false
  /// Whether the section starts folded.
  public var isCollapsed = false

  private let content: Content
  private let header: Head

  package var descriptionLabel: String? { head?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot("header", header)
      Slot(content)
    }
  }

  /// A section whose head holds `header`, holding `content`.
  public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Head) {
    self.content = content()
    self.header = header()
  }

  /// This section with a head that folds it.
  public func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// This section starting folded, when it is collapsible.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }
}

extension Section where Head == EmptyView {
  /// A section headed `head`, holding `content`.
  public init(_ head: some SpansConvertible, @ViewBuilder content: () -> Content) {
    self.init(content: content) {}
    self.head = head.spans
  }
}
