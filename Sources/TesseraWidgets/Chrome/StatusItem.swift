import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// One entry of a ``Status`` strip (`seg`), made of an icon, text and a tone. Outside a
/// strip it looks the same, standing by itself.
///
/// It is a single row with a blank cell at each end. Inside them come the icon, if there is
/// one, then the children, then the text, with one blank cell between neighbours; so a
/// segment that is only an icon is three cells wide. Text is `secondary`. With a tone, the
/// icon takes its role and the text becomes `primary`; without an icon the text takes the
/// tone's role itself. A run of the text that has a `look` keeps it.
///
/// A ``Status`` uses each segment's side, priority and least width to make the row fit. The
/// least width measures the text only: truncation stops there, and the padding, icon and
/// children around it are never cut.
@_spi(Kinds) public struct StatusItem<Content: View>: KindView {
  package static var role: String { "seg" }

  package static var cells: KindCells { .drawn }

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
  /// Which segments a crowded strip gives up first: those with the smallest number.
  public var priority: Double?

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      StatusItemRowLayout { row(in: environment) }
        .layoutValue(
          key: StatusItemFitKey.self,
          value: StatusItemFit(
            side: side, priority: priority, least: environment.commonProps.minWidth,
            textWidth: textWidth(in: environment))
        )
    }
  }

  /// A segment showing `icon`, `content` and `text`, in that order, in the group `side`. A
  /// crowded strip gives it up before segments with a greater `priority`.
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

  /// A segment showing `icon` and then `content`, in the group `side`. A crowded strip
  /// gives it up before segments with a greater `priority`.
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

  private func row(in environment: EnvironmentValues) -> some View {
    let roles = environment.styleRoles
    let tone = environment.commonProps.tone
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
      Text(styled(text, in: roles, role: role)).lineLimit(1).truncationMode(.tail))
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

extension StatusItem where Content == EmptyView {
  /// A segment showing `icon` and then `text`, in the group `side`. A crowded strip gives
  /// it up before segments with a greater `priority`.
  public init(
    _ text: some SpansConvertible,
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil
  ) {
    self.init(text, icon: icon, side: side, priority: priority) {}
  }

  /// A segment showing only `icon`, in the group `side`. A crowded strip gives it up before
  /// segments with a greater `priority`.
  public init(
    icon: IconName? = nil,
    side: SegSide? = nil,
    priority: Double? = nil
  ) {
    self.init(icon: icon, side: side, priority: priority) {}
  }
}

/// What a segment tells the strip that holds it.
struct StatusItemFit: Equatable {
  /// The group the segment sits in.
  var side: SegSide?
  /// The drop order: lower drops first.
  var priority: Double?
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
