import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// One entry of a ``Status`` strip, made of an icon, text and a tone. Outside a strip it
/// looks the same, standing by itself.
///
/// It is a single row with a blank cell at each end. Inside them come the icon, if there is
/// one, then the children, then the text, with one blank cell between neighbours; so a
/// segment that is only an icon is three cells wide. Text is `secondary`. With a tone, the
/// icon takes its color and the text becomes `primary`; without an icon the text takes the
/// tone's color itself. A span of the text that has a look of its own keeps it. Text that
/// does not fit the row is cut with `…`.
///
/// A ``Status`` uses each segment's `layoutPriority` and least width to make its row fit:
/// it gives up the segments with the lowest priority first, and
/// `frame(minWidth: .characters(12))`, or a `.fraction` of the row, sets how far a
/// segment's text may be cut. That width measures the text only: the padding, icon and
/// children around it are never cut. A plain number, `frame(minWidth: 12)`, means the same
/// to the strip, and also keeps a shorter segment 12 columns wide.
public struct StatusItem<Content: View>: KindView {
  package static var role: String { "seg" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("icon", \.icon),
    ]
  }

  /// The segment's text.
  @_spi(Kinds) public var text: Spans?
  /// The segment's icon.
  @_spi(Kinds) public var icon: IconName?
  /// The tone written on the segment itself, over any from the views around it.
  private var ownTone: Tone?
  /// Whether text that does not fit one row takes more, rather than being cut.
  private var wraps = false

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      StatusItemRowLayout { row(in: environment) }
        .layoutValue(
          key: StatusItemFitKey.self,
          value: StatusItemFit(
            least: environment.commonProps.minWidth,
            textWidth: textWidth(in: environment))
        )
    }
  }

  /// A segment showing `icon`, `content` and `text`, in that order.
  public init(
    _ text: some SpansConvertible,
    icon: IconName? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.text = text.spans
    self.icon = icon
    self.content = content()
  }

  /// A segment showing `icon` and then `content`.
  public init(icon: IconName? = nil, @ViewBuilder content: () -> Content) {
    self.icon = icon
    self.content = content()
  }

  /// This segment with its icon, or its text when it has no icon, in `tone`'s color, or the
  /// default's when `tone` is `nil`.
  public func tone(_ tone: Tone?) -> Self {
    var copy = self
    copy.ownTone = tone
    return copy
  }

  /// This segment wrapping text that does not fit one row, as a ``Confirm``'s question does.
  package func wrapping() -> Self {
    var copy = self
    copy.wraps = true
    return copy
  }

  private func row(in environment: EnvironmentValues) -> some View {
    let roles = environment.styleRoles
    let tone = ownTone ?? environment.commonProps.tone
    let glyph = icon?.glyph(in: environment.charset)
    let hasIcon = !(glyph?.isNone ?? true)
    let textRole: StyleRole =
      switch (tone, hasIcon) {
      case (nil, _): .secondary
      case (_?, true): .primary
      case (let tone?, false): tone.role
      }
    let iconRole = tone?.role ?? .secondary
    let followsIcon = Content.self != EmptyView.self || text != nil
    return HStack(alignment: .top, spacing: 0) {
      TextRows(" ")
      if let glyph, hasIcon {
        TextRows(glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text)
          .style(roles[iconRole])
        if followsIcon {
          TextRows(" ")
        }
      }
      if Content.self != EmptyView.self {
        Slot(content)
        if text != nil {
          TextRows(" ")
        }
      }
      if let text {
        textLeaf(text, role: textRole, in: roles)
      }
      TextRows(" ")
    }
  }

  /// The cells the text takes on one row, which are not the cells of the rest of the segment.
  private func textWidth(in environment: EnvironmentValues) -> Int {
    guard let text else {
      return 0
    }
    var state: Void = ()
    return textLeaf(text, role: .secondary, in: environment.styleRoles).sizeThatFits(
      ProposedSize(width: nil, height: 1), state: &state, environment: environment
    ).columns
  }

  private func textLeaf(_ text: Spans, role: StyleRole, in roles: StyleRoles) -> InnerText
  {
    InnerText(
      Text(styled(text, in: roles, role: role)).lineLimit(wraps ? nil : 1)
        .truncationMode(.tail))
  }

  /// The runs of `text` that have no look of their own in `role`.
  private func styled(_ text: Spans, in roles: StyleRoles, role: StyleRole) -> [TextSpan]
  {
    text.runs.map { run in
      var run = run
      if run.look == nil {
        run.style = roles[role].merging(run.style)
      }
      return run
    }
  }
}

extension StatusItem: ButtonHosting {
  func _visitHostedChildren(_ visit: (any View) -> Void) {
    visitHosted(content, visit)
  }
}

extension StatusItem: _NodePropsView {
  package func nodeProps(over given: (any NodeProps)?) -> (any NodeProps)? {
    guard let ownTone else {
      return given
    }
    var props = given as? CommonProps ?? CommonProps()
    props.tone = ownTone
    return props
  }
}

extension StatusItem where Content == EmptyView {
  /// A segment showing `icon` and then `text`.
  public init(_ text: some SpansConvertible, icon: IconName? = nil) {
    self.init(text, icon: icon) {}
  }

  /// A segment showing only `icon`.
  public init(icon: IconName? = nil) {
    self.init(icon: icon) {}
  }
}

/// What a segment tells the strip that holds it.
struct StatusItemFit: Equatable {
  /// The text width the segment truncates down to before it drops.
  var least: Extent?
  /// The cells the segment's text takes at its natural width.
  var textWidth = 0
}

/// The key a segment supplies its ``StatusItemFit`` under, nil for any other view.
enum StatusItemFitKey: LayoutValueKey {
  static let defaultValue: StatusItemFit? = nil
}

/// Gives a segment's row its own width where there is more, so a bar among the children does
/// not fill the row the segment stands in.
private struct StatusItemRowLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let row = subviews.first else {
      return TerminalSize(columns: 0, rows: 0)
    }
    return row.sizeThatFits(
      ProposedSize(width: width(of: row, in: proposal.width), height: proposal.height))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let row = subviews.first else {
      return
    }
    row.place(
      at: bounds.origin,
      proposal: ProposedSize(
        width: width(of: row, in: bounds.size.columns), height: bounds.size.rows))
  }

  private func width(of row: Subviews.Subview, in offered: Int?) -> Int? {
    offered.map { min($0, row.sizeThatFits(.unspecified).columns) }
  }
}
