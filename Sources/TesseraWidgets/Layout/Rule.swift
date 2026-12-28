import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A thin line across the width, one row high, with room for a label (`rule`). Use it to
/// separate sections, to set a remark between entries, or to mark a point in a transcript
/// with a tag. The marker scrolls with the rows around it.
///
/// The `end` slot sits at its far end.
@_spi(Kinds) public struct Rule<End: View>: KindView {
  package static var role: String { "rule" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.kind),
      KindProp("label", \.label),
      KindProp("icon", \.icon),
      KindProp("time", \.time),
    ]
  }

  /// What the rule's row is; ``RuleKind/line`` when `nil`.
  public var kind: RuleKind?
  /// The label on the rule.
  public var label: Spans?
  /// A symbol that leads the label.
  public var icon: IconName?
  /// The time after the label.
  public var time: String?

  private let end: End

  /// The rule as its kind draws it. A tone colors the hairline, the frame or the pill.
  public var body: some View {
    EnvironmentReader { environment in
      let tone = environment.commonProps.tone
      switch kind ?? .line {
      case .line:
        _RuleLineLayout {
          _RuleHairline(role: tone?.role ?? .border).layoutValue(
            key: _RulePartKey.self, value: .left)
          lineMark(tone: tone, charset: environment.charset)
            .layoutValue(key: _RulePartKey.self, value: .mark)
          _RuleHairline(role: tone?.role ?? .border).layoutValue(
            key: _RulePartKey.self, value: .right)
          Slot("end", end).layoutValue(key: _RulePartKey.self, value: .end)
        }
      case .note:
        note(tone: tone)
      case .pin: pin(tone: tone, charset: environment.charset)
      }
    }
  }

  @ViewBuilder
  private var noteTail: some View {
    if let time {
      TesseraCore.Text(time).lineLimit(1).dim().shrink(0)
    }
    Slot("end", end).shrink(0)
  }

  /// A rule that reads `icon`, `label` and `time` in that order, with `end` at the far side.
  public init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil,
    @ViewBuilder end: () -> End
  ) {
    self.label = label?.spans
    self.icon = icon
    self.time = time
    self.end = end()
  }

  /// What this rule's row is: a line, a note set between entries, or a pin.
  public func kind(_ kind: RuleKind) -> Self {
    setting(\.kind, kind)
  }

  /// The icon, `nil` when `charset` has no glyph for it: it then takes no cell and no
  /// separator.
  private func drawnIcon(in charset: Charset) -> IconName? {
    icon.flatMap { $0.glyph(in: charset).isNone ? nil : $0 }
  }

  /// The icon, label and time of the rule in one row; nothing when it has none of them.
  @ViewBuilder
  private func mark(tone: Tone?, charset: Charset) -> some View {
    let icon = drawnIcon(in: charset)
    if icon != nil || label != nil || time != nil {
      KindStack(
        .horizontal,
        spacing: .xs,
        alignment: nil,
        justification: nil,
        wraps: false,
        content: marks(icon: icon, tone: tone)
      )
    }
  }

  /// The icon, label and time of a line rule, which give way to the room the line leaves
  /// in a ``PriorityRow``: the label cuts down to eight cells first, then `· time` drops
  /// whole, then the icon, then the label.
  ///
  /// The label does not take the room a dropped time frees, so widening the row by one
  /// column never removes characters that were showing.
  @ViewBuilder
  private func lineMark(tone: Tone?, charset: Charset) -> some View {
    let icon = drawnIcon(in: charset)
    if icon != nil || label != nil || time != nil {
      PriorityRow(spacing: 1) {
        if let icon {
          Icon(icon).tone(tone).layoutPriority(1).priorityFitBound(holds: true)
        }
        if let label {
          DrawnText(label.runs).lineLimit(1).secondary().layoutPriority(2)
            .priorityFitBound(least: 8, holds: true)
        }
        if let time {
          KindStack(
            .horizontal,
            spacing: .xs,
            alignment: nil,
            justification: nil,
            wraps: false,
            content: lineTime(time, after: label != nil || icon != nil)
          )
          .layoutPriority(0).priorityFitBound(holds: true)
        }
      }
    }
  }

  /// A line rule's `time`, after a dot when something precedes it.
  @ViewBuilder
  private func lineTime(_ time: String, after: Bool) -> some View {
    if after {
      _RuleDot().shrink(0)
    }
    TesseraCore.Text(time).lineLimit(1).dim().shrink(0)
  }

  @ViewBuilder
  private func marks(icon: IconName?, tone: Tone?) -> some View {
    if let icon {
      Icon(icon).tone(tone).shrink(0)
    }
    if let label {
      DrawnText(label.runs).lineLimit(1).secondary()
    }
    if label != nil || icon != nil, time != nil {
      _RuleDot().shrink(0)
    }
    if let time {
      TesseraCore.Text(time).lineLimit(1).dim().shrink(0)
    }
  }

  /// A muted row, the time at its right edge; framed in a rounded border when it has an end.
  private func note(tone: Tone?) -> some View {
    EnvironmentReader { environment in
      let row = KindStack(
        .horizontal,
        spacing: .xs,
        alignment: nil,
        justification: nil,
        wraps: false,
        content: noteParts(tone: tone)
      )
      if End.self == EmptyView.self {
        row
      } else {
        row.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
          .border(.rounded, environment.styleRoles[tone?.role ?? .border])
      }
    }
  }

  @ViewBuilder
  private func noteParts(tone: Tone?) -> some View {
    KindStack(
      .horizontal,
      spacing: .xs,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: noteHead(tone: tone)
    )
    _RuleFiller().grow()
    KindStack(
      .horizontal,
      spacing: .sm,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: noteTail
    )
  }

  @ViewBuilder
  private func noteHead(tone: Tone?) -> some View {
    if let icon {
      Icon(icon).tone(tone).shrink(0)
    }
    if let label {
      DrawnText(label.runs).lineLimit(1).secondary()
    }
  }

  /// A tee, then the label on a raised pill, then the end.
  private func pin(tone: Tone?, charset: Charset) -> some View {
    KindStack(
      .horizontal,
      spacing: .xs,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: pinParts(tone: tone, charset: charset)
    )
  }

  @ViewBuilder
  private func pinParts(tone: Tone?, charset: Charset) -> some View {
    KindStack(
      .horizontal,
      spacing: Spacing.none,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: pinHead(tone: tone, charset: charset)
    )
    Slot("end", end).shrink(0)
  }

  @ViewBuilder
  private func pinHead(tone: Tone?, charset: Charset) -> some View {
    _RuleTee(role: tone?.role ?? .border).shrink(0)
    mark(tone: tone, charset: charset)
      .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      .background(fill: tone?.role)
  }
}

extension Rule where End == EmptyView {
  /// A rule that reads `icon`, `label` and `time` in that order.
  public init(
    _ label: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    time: String? = nil
  ) {
    self.init(label, icon: icon, time: time) {}
  }
}

extension View {
  /// This view's text in the `secondary` role.
  fileprivate func secondary() -> some View {
    EnvironmentReader { environment in
      style(environment.styleRoles[.secondary])
    }
  }

  /// This view's text dim, in the `secondary` role.
  fileprivate func dim() -> some View {
    EnvironmentReader { environment in
      style(environment.styleRoles[.secondary].merging(Style(attributes: .dim)))
    }
  }

  /// This view on the `surface` role's fill, or on `faint(role)` when it has a tone.
  fileprivate func background(fill role: StyleRole?) -> some View {
    EnvironmentReader { environment in
      if let role {
        background(.faint(role))
      } else {
        style(environment.styleRoles[.surface]).background { _RuleSurface() }
      }
    }
  }
}

/// The hairline of a rule: ``GlyphMark/hairline`` across the width it is given, in `role`.
private struct _RuleHairline: Equatable, LeafView {
  typealias Body = Never

  let role: StyleRole

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let glyph = GlyphMark.hairline.glyph(in: environment.charset).text
    region.write(
      String(repeating: glyph, count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[role])
    )
  }
}

/// The tee of a pin: ``GlyphMark/tee`` in `role`.
private struct _RuleTee: Equatable, LeafView {
  typealias Body = Never

  let role: StyleRole

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 2, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(
      GlyphMark.tee.glyph(in: environment.charset).text,
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[role])
    )
  }
}

/// Nothing, which a note's row grows to push its time to the right edge.
private struct _RuleFiller: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 0, rows: 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {}
}

/// The `·` between a rule's label and its time, in the `secondary` role.
private struct _RuleDot: View {
  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(
        GlyphMark.separator.glyph(in: environment.charset).text,
        style: environment.styleRoles[.secondary])
    }
  }
}

/// Paints every cell of its region in the `surface` role's fill.
private struct _RuleSurface: Equatable, LeafView {
  typealias Body = Never

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.fill(
      Cell(style: environment.defaultStyle.merging(environment.styleRoles[.surface])),
      in: Rect(origin: TerminalPosition(column: 0, row: 0), size: region.bounds.size)
    )
  }
}

/// The part of a rule's line a view is, which its layout finds it by.
private enum _RulePart: Equatable {
  case end
  case left
  case mark
  case right
}

private enum _RulePartKey: LayoutValueKey {
  static let defaultValue: _RulePart? = nil
}

/// A rule's line: the hairline, the mark on it with a cell clear each side, and the end
/// after it. Its subviews are tagged with their `_RulePart`; one that is missing is empty.
///
/// The mark is centered in the room the end leaves, `floor((room - mark) / 2)` cells of
/// hairline before it. A mark wider than the room less a cell of hairline and a cell clear
/// each side is offered what remains, and gives way as its fit does; a mark that gives way
/// entirely leaves the hairline alone. Without a mark the left hairline takes the room.
private struct _RuleLineLayout: Equatable, Layout {
  private func part(_ part: _RulePart, in subviews: Subviews) -> Subviews.Subview? {
    subviews.first { $0[_RulePartKey.self] == part }
  }

  private func columns(of subview: Subviews.Subview?) -> Int {
    subview?.sizeThatFits(.unspecified).columns ?? 0
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let empty = TerminalSize(columns: 0, rows: 0)
    let mark = part(.mark, in: subviews)?.sizeThatFits(.unspecified) ?? empty
    let end = part(.end, in: subviews)?.sizeThatFits(.unspecified) ?? empty
    let natural =
      (mark.columns > 0 ? mark.columns + 4 : 1) + (end.columns > 0 ? end.columns + 1 : 0)
    return TerminalSize(
      columns: max(proposal.width ?? natural, 0), rows: max(mark.rows, end.rows, 1))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let rows = bounds.size.rows
    // A part with no room is still placed, with an empty clip, so the graph mounts and
    // describes it.
    func place(_ subview: Subviews.Subview?, column: Int, columns: Int) {
      guard let subview else {
        return
      }
      let columns = max(columns, 0)
      let offered = ProposedSize(width: columns, height: rows)
      let size = subview.sizeThatFits(offered)
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + column,
          row: bounds.origin.row + max((rows - size.rows) / 2, 0)
        ),
        proposal: offered,
        clip: Rect(
          origin: TerminalPosition(
            column: bounds.origin.column + column, row: bounds.origin.row),
          size: TerminalSize(columns: columns, rows: rows)
        )
      )
    }
    let mark = part(.mark, in: subviews)
    let end = part(.end, in: subviews)
    let endColumns = columns(of: end)
    let width = bounds.size.columns
    let room = max(width - (endColumns > 0 ? endColumns + 1 : 0), 0)
    let shown = min(columns(of: mark), max(room - 4, 0))
    let fitted =
      shown > 0
      ? mark?.sizeThatFits(ProposedSize(width: shown, height: rows)).columns ?? 0 : 0
    if fitted > 0, let mark {
      let left = (room - fitted - 2) / 2
      place(part(.left, in: subviews), column: 0, columns: left)
      place(mark, column: left + 1, columns: fitted)
      place(
        part(.right, in: subviews), column: left + fitted + 2,
        columns: room - left - fitted - 2)
    } else {
      place(part(.left, in: subviews), column: 0, columns: room)
      place(mark, column: room, columns: 0)
      place(part(.right, in: subviews), column: room, columns: 0)
    }
    place(end, column: width - endColumns, columns: endColumns)
  }
}
