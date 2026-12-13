import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A horizontal hairline, one line tall, that may carry a label (`rule`): a divider, a note
/// row, or a pinned transcript marker.
///
/// The `end` slot is drawn at the end of the rule.
@_spi(Kinds) public struct Rule<End: View>: KindView {
  package static var role: String { "rule" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("icon", \.icon),
      KindProp("time", \.time),
    ]
  }

  /// The rule's look.
  public var variant: RuleVariant?
  /// The label on the rule.
  public var label: Spans?
  /// The icon before the label.
  public var icon: IconName?
  /// The time after the label.
  public var time: String?

  private let end: End

  /// The rule as its variant draws it. A tone colors the hairline, the frame or the pill.
  public var body: some View {
    EnvironmentReader { environment in
      let tone = environment.commonProps.tone
      switch variant ?? .line {
      case .line:
        _RuleLineLayout {
          _RuleHairline(role: tone?.role ?? .border).layoutValue(
            key: _RulePartKey.self, value: .left)
          lineMark(tone: tone).layoutValue(key: _RulePartKey.self, value: .mark)
          _RuleHairline(role: tone?.role ?? .border).layoutValue(
            key: _RulePartKey.self, value: .right)
          Slot("end", end).layoutValue(key: _RulePartKey.self, value: .end)
        }
      case .note:
        note(tone: tone)
      case .pin:
        pin(tone: tone)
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

  /// A rule labelled `label`, with `icon` before the label and `time` after it, and `end` at
  /// its end.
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

  /// This rule's look.
  public func variant(_ variant: RuleVariant) -> Self {
    setting(\.variant, variant)
  }

  /// The icon, label and time of the rule in one row; nothing when it has none of them.
  @ViewBuilder
  private func mark(tone: Tone?) -> some View {
    if icon != nil || label != nil || time != nil {
      KindStack(
        .horizontal,
        spacing: .xs,
        alignment: nil,
        justification: nil,
        wraps: false,
        content: marks(tone: tone)
      )
    }
  }

  /// The icon, label and time of a line rule, which give way to the room the line leaves:
  /// see `_RuleMarkLayout`.
  @ViewBuilder
  private func lineMark(tone: Tone?) -> some View {
    if icon != nil || label != nil || time != nil {
      _RuleMarkLayout {
        if let icon {
          Icon(icon).tone(tone).layoutValue(key: _RuleMarkPartKey.self, value: .icon)
        }
        if let label {
          TesseraCore.Text(label.runs).lineLimit(1).secondary()
            .layoutValue(key: _RuleMarkPartKey.self, value: .label)
        }
        if label != nil || icon != nil, time != nil {
          _RuleDot().layoutValue(key: _RuleMarkPartKey.self, value: .dot)
        }
        if let time {
          TesseraCore.Text(time).lineLimit(1).dim()
            .layoutValue(key: _RuleMarkPartKey.self, value: .time)
        }
      }
    }
  }

  @ViewBuilder
  private func marks(tone: Tone?) -> some View {
    if let icon {
      Icon(icon).tone(tone).shrink(0)
    }
    if let label {
      TesseraCore.Text(label.runs).lineLimit(1).secondary()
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
      TesseraCore.Text(label.runs).lineLimit(1).secondary()
    }
  }

  /// A tee, then the label on a raised pill, then the end.
  private func pin(tone: Tone?) -> some View {
    KindStack(
      .horizontal,
      spacing: .xs,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: pinParts(tone: tone)
    )
  }

  @ViewBuilder
  private func pinParts(tone: Tone?) -> some View {
    KindStack(
      .horizontal,
      spacing: .none,
      alignment: nil,
      justification: nil,
      wraps: false,
      content: pinHead(tone: tone)
    )
    Slot("end", end).shrink(0)
  }

  @ViewBuilder
  private func pinHead(tone: Tone?) -> some View {
    _RuleTee(role: tone?.role ?? .border).shrink(0)
    mark(tone: tone)
      .padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      .background(fill: tone?.role)
  }
}

extension Rule where End == EmptyView {
  /// A rule labelled `label`, with `icon` before the label and `time` after it.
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

/// The hairline of a rule: `─` across the width it is given, `-` in ASCII, in `role`.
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
    let glyph = environment.charset == .ascii ? "-" : "─"
    region.write(
      String(repeating: glyph, count: max(region.bounds.size.columns, 0)),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(environment.styleRoles[role])
    )
  }
}

/// The tee of a pin: `├─`, `+-` in ASCII, in `role`.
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
      environment.charset == .ascii ? "+-" : "├─",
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

/// The part of a line rule's mark a view is.
private enum _RuleMarkPart: Equatable {
  case dot
  case icon
  case label
  case time
}

private enum _RuleMarkPartKey: LayoutValueKey {
  static let defaultValue: _RuleMarkPart? = nil
}

/// A line rule's icon, label, dot and time on one row, a cell apart, that give way to the
/// room they are offered.
///
/// What does not fit is cut in an order: the label, or the time when there is no label,
/// shortens first, to an ellipsis at least; when even that does not fit, the dot and the
/// time go, then the icon, and with no label the icon and the dot go. What remains keeps
/// single cells between the parts, and nothing is drawn in less than a cell.
private struct _RuleMarkLayout: Equatable, Layout {
  /// The cells each subview takes in `width`, 0 for one that is left out.
  private func columns(in width: Int?, subviews: Subviews) -> [Int] {
    let natural = subviews.map { $0.sizeThatFits(.unspecified).columns }
    let parts = subviews.map { $0[_RuleMarkPartKey.self] }
    guard let width else {
      return natural
    }
    let all = Set(subviews.indices.filter { natural[$0] > 0 })
    func indices(of kinds: _RuleMarkPart...) -> Set<Int> {
      Set(
        parts.indices.filter { all.contains($0) && parts[$0].map(kinds.contains) == true }
      )
    }
    let hasLabel = !indices(of: .label).isEmpty
    var candidates = [all]
    if hasLabel {
      candidates.append(all.subtracting(indices(of: .dot, .time)))
      candidates.append(all.subtracting(indices(of: .dot, .time, .icon)))
    } else {
      candidates.append(all.subtracting(indices(of: .dot, .icon)))
    }
    for kept in candidates {
      let gaps = max(kept.count - 1, 0)
      let shrinkable = kept.first { parts[$0] == (hasLabel ? .label : .time) }
      let fixed = kept.reduce(gaps) { $0 + ($1 == shrinkable ? 0 : natural[$1]) }
      let least = shrinkable == nil ? 0 : 1
      guard fixed + least <= width else {
        continue
      }
      return subviews.indices.map { index in
        guard kept.contains(index) else {
          return 0
        }
        return index == shrinkable ? min(natural[index], width - fixed) : natural[index]
      }
    }
    return subviews.map { _ in 0 }
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let taken = columns(in: proposal.width, subviews: subviews).filter { $0 > 0 }
    let rows = subviews.map { $0.sizeThatFits(.unspecified).rows }.max() ?? 0
    return TerminalSize(
      columns: taken.reduce(0, +) + max(taken.count - 1, 0), rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let taken = columns(in: bounds.size.columns, subviews: subviews)
    var column = 0
    for (subview, columns) in zip(subviews, taken) {
      let offered = ProposedSize(width: columns, height: bounds.size.rows)
      let size = subview.sizeThatFits(offered)
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + column,
          row: bounds.origin.row + max((bounds.size.rows - size.rows) / 2, 0)),
        proposal: offered,
        clip: Rect(
          origin: TerminalPosition(
            column: bounds.origin.column + column, row: bounds.origin.row),
          size: TerminalSize(columns: columns, rows: bounds.size.rows)))
      if columns > 0 {
        column += columns + 1
      }
    }
  }
}

/// A rule's line: the hairline, the mark on it with a cell clear each side, and the end
/// after it. Its subviews are tagged with their `_RulePart`; one that is missing is empty.
///
/// The mark is centered in the room the end leaves, `floor((room - mark) / 2)` cells of
/// hairline before it. A mark wider than the room less one cell of hairline each side is
/// cut to fit. Without a mark the left hairline takes the room.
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
    if shown > 0, let mark {
      let fitted = mark.sizeThatFits(ProposedSize(width: shown, height: rows)).columns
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
