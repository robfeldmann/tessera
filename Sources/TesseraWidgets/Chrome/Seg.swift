import TesseraCore
import TesseraLayout

/// One segment of a `Status`: an icon, text and a tone, which draws as one segment on its
/// own outside a status (`seg`).
///
/// A segment is one row: a blank cell, the icon when there is one, a blank cell after the
/// icon when children or text follow it, the children and a blank cell when text follows
/// them, the text, and a blank cell. An icon alone is three cells: blank, icon, blank. The text is in
/// `secondary`. A tone colours the icon in the tone's role and lifts the text to `primary`;
/// a tone with no icon colours the text instead. A text run with a look of its own keeps it.
/// A `Status` reads the segment's side, priority and least width to fit it; the least width
/// counts the text alone, so a segment truncates to its least width of text and what
/// surrounds the text, padding, icon and children, stays.
///
/// Its children sit between the icon and the text.
@_spi(Kinds) public struct Seg<Content: View>: KindView {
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
  /// The drop order when the strip is narrow: lower drops first.
  public var priority: Double?

  private let content: Content

  public var body: some View {
    EnvironmentReader { environment in
      row(in: environment)
        .layoutValue(
          key: SegFitKey.self,
          value: SegFit(
            side: side, priority: priority, least: environment.commonProps.minWidth,
            textWidth: textWidth(in: environment))
        )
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

  private func row(in environment: EnvironmentValues) -> some View {
    let roles = environment.styleRoles
    let looks = environment.kindLooks
    // A neutral segment left in `secondary` draws as one with no tone.
    let tone = environment.commonProps.tone.flatMap { tone in
      tone == .neutral && looks.segNeutral == .secondary ? nil : tone
    }
    let glyph = icon?.glyph(in: environment.charset)
    let hasIcon = !(glyph?.isNone ?? true)
    let textRole: StyleRole =
      switch (tone, hasIcon) {
      case (nil, _): .secondary
      case (_?, true): .primary
      case (_?, false) where looks.segToneNoIcon == .liftOnly: .primary
      case (let tone?, false): tone.role
      }
    let iconRole = tone?.role ?? .secondary
    let followsIcon = Content.self != EmptyView.self || text != nil
    return HStack(spacing: 0) {
      TesseraCore.Text(" ")
      if let glyph, hasIcon {
        TesseraCore.Text(glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text)
          .style(roles[iconRole])
        if followsIcon {
          TesseraCore.Text(" ")
        }
      }
      if Content.self != EmptyView.self {
        Slot(content)
        if text != nil {
          TesseraCore.Text(" ")
        }
      }
      if let text {
        textLeaf(text, role: textRole, in: roles)
      }
      TesseraCore.Text(" ")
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

  private func textLeaf(_ text: Spans, role: StyleRole, in roles: StyleRoles) -> TextLeaf
  {
    TextLeaf(
      spans: styled(text, in: roles, role: role), wrap: nil, truncation: .end,
      lineLimit: 1, measure: nil)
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

/// What a segment tells the strip that holds it.
struct SegFit: Equatable {
  /// The group the segment sits in.
  var side: SegSide?
  /// The drop order: lower drops first.
  var priority: Double?
  /// The text width the segment truncates down to before it drops.
  var least: Extent?
  /// The cells the segment's text takes at its natural width.
  var textWidth = 0
}

/// The key a segment supplies its ``SegFit`` under, nil for any other view.
enum SegFitKey: LayoutValueKey {
  static let defaultValue: SegFit? = nil
}
