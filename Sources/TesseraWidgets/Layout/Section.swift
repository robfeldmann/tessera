import TesseraCore
@_spi(Kinds) import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A heading with the views that belong to it set in below, behind a vertical line.
public struct Section<Content: View, Head: View>: KindView {
  package static var role: String { "section" }

  package static var cells: KindCells { .drawn }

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

  // A folded section keeps its body and gives it no room, so the body's state lasts.
  public var body: some View {
    VStack { parts }
  }

  @ViewBuilder
  private var parts: some View {
    if Head.self != EmptyView.self || head != nil {
      HStack(alignment: .top, spacing: .xs) { headParts }
    }
    HStack(spacing: .xs) { bodyParts }.stretchingChildren()
      .hidden(isCollapsible && isCollapsed)
  }

  /// The chevron, and the header's view or the head's text cut to one row.
  @ViewBuilder
  private var headParts: some View {
    SectionChevron(isFolded: isCollapsible && isCollapsed)
    if Head.self != EmptyView.self {
      Slot("header", header)
    } else if let head {
      DrawnText(head.runs).lineLimit(1)
    }
  }

  /// The rule, and the children one under another in the width the rule leaves, so a
  /// column in the body is as wide as the section.
  @ViewBuilder
  private var bodyParts: some View {
    SectionRule()
    VStack { Slot(FieldRows(content, gap: 0)) }
      .grow()
  }

  /// Creates a section with a view as its heading.
  ///
  /// - Parameters:
  ///   - content: The views below the heading, from top to bottom.
  ///   - header: The heading, after the chevron.
  public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Head) {
    self.content = content()
    self.header = header()
  }

  /// Lets ``collapsed(_:)`` fold this section.
  public func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// Folds this section to its heading, when it is ``collapsible(_:)``.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }
}

extension Section where Head == EmptyView {
  /// Creates a section with a heading of one line, cut where it does not fit.
  ///
  /// - Parameters:
  ///   - head: The words of the heading.
  ///   - content: The views below the heading, from top to bottom.
  public init(_ head: some SpansConvertible, @ViewBuilder content: () -> Content) {
    self.init(content: content) {}
    self.head = head.spans
  }
}

/// The disclosure glyph before a section's head: `▾` open, `▸` folded, `-` and `+` in ASCII,
/// in the `secondary` role.
private struct SectionChevron: View {
  let isFolded: Bool

  var body: some View {
    EnvironmentReader { environment in
      let mark = isFolded ? GlyphMark.disclosureCollapsed : .disclosureExpanded
      TextRows(
        mark.glyph(in: environment.charset).text,
        style: environment.styleRoles[.secondary]
      )
      .copied(as: "")
    }
  }
}

/// The rule down a section's body: one column of ``GlyphMark/rail`` in the `border` role,
/// as tall as the body it is stretched to.
private struct SectionRule: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let glyph = GlyphMark.rail.glyph(in: environment.charset).text
    let paint = environment.defaultStyle.merging(environment.styleRoles[.border])
    for row in 0..<region.bounds.size.rows {
      region.write(glyph, at: TerminalPosition(column: 0, row: row), style: paint)
    }
  }
}
