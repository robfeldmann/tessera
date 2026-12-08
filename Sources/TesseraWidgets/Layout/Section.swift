import TesseraCore

/// A disclosure group with no frame: a chevron and a head over a body indented past a rule
/// (`section`).
///
/// The head is text, or a view in the `head` slot.
package struct Section<Content: View, Head: View>: KindView {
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
  package var head: Spans?
  /// Whether the head folds the section.
  package var isCollapsible = false
  /// Whether the section starts folded.
  package var isCollapsed = false

  private let content: Content
  private let header: Head

  package var label: String? { head?.plainText }

  package var body: some View {
    FallbackBox(Self.role, title: label) {
      Slot("head", header)
      Slot(content)
    }
  }

  /// A section whose head holds `header`, holding `content`.
  package init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Head) {
    self.content = content()
    self.header = header()
  }

  /// This section with a head that folds it.
  package func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// This section starting folded, when it is collapsible.
  package func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }
}

extension Section where Head == EmptyView {
  /// A section headed `head`, holding `content`.
  package init(_ head: some SpansConvertible, @ViewBuilder content: () -> Content) {
    self.init(content: content) {}
    self.head = head.spans
  }
}
