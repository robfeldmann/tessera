import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A part of a page that can be folded away (`section`). No box surrounds it: the heading
/// has a chevron, and the body below is set in behind a vertical line.
///
/// The head is text, or a view in the `header` slot.
@_spi(Kinds) public struct Section<Content: View, Head: View>: KindView {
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
  public var head: Spans?
  /// Whether the head folds the section.
  public var isCollapsible = false
  /// Whether the section starts folded.
  public var isCollapsed = false

  private let content: Content
  private let header: Head

  /// The head over the body: a chevron and the head on one row, then the body a column in
  /// past a rule. A folded section draws its head alone, its body kept but given no room.
  public var body: some View {
    KindStack(
      .vertical,
      spacing: nil,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: parts
    )
  }

  @ViewBuilder
  private var parts: some View {
    if Head.self != EmptyView.self || head != nil {
      KindStack(
        .horizontal,
        spacing: .xs,
        alignment: .start,
        justification: nil,
        wraps: false,
        content: headParts
      )
    }
    KindStack(
      .horizontal,
      spacing: .xs,
      alignment: .stretch,
      justification: nil,
      wraps: false,
      content: bodyParts
    )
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
    KindStack(
      .vertical,
      spacing: nil,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: Slot(FieldRows(content, spacing: nil))
    )
    .grow()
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

/// The disclosure glyph before a section's head: `▾` open, `▸` folded, `-` and `+` in ASCII,
/// in the `secondary` role.
private struct SectionChevron: View {
  let isFolded: Bool

  var body: some View {
    EnvironmentReader { environment in
      let mark = isFolded ? GlyphMark.disclosureCollapsed : .disclosureExpanded
      TesseraCore.Text(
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
