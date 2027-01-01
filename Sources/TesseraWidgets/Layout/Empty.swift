@_spi(Kinds) import TesseraCore
@_spi(Kinds) import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a place says while it holds nothing: an icon, a title, a quiet line, and what a
/// person can do about it.
///
/// It is a centered column, or one row in the style ``EmptyStyle/inline``.
public struct Empty<Content: View>: KindView, StyledView {
  package static var role: String { "empty" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("title", \.shownTitle),
      KindProp("text", \.shownText),
      KindProp("framed", \.isFramed),
      KindProp("over", \.isOver),
    ]
  }

  /// Its icon.
  package var icon: IconName?
  /// Its title; `nil` too where ``search(text:)`` says in the library's words what was not
  /// found.
  package var title: Spans?
  /// The muted line under the title; `nil` too where ``search(text:)`` gives the library's.
  package var text: Spans?
  /// Whether an inline empty state is drawn in a hairline card.
  package var isFramed = false
  /// Whether files can be dropped here.
  package var isDropZone = false
  /// Whether a drag is over a drop zone.
  package var isOver = false

  /// What a search looked for and did not find.
  private var query: String?
  private var style = EmptyStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  private let content: Content

  /// The title, or the library's for a search that found nothing.
  private var shownTitle: Spans? {
    title ?? query.map { wording.empty.noResults($0).spans }
  }

  /// The line under the title, or the library's for a search that found nothing.
  private var shownText: Spans? {
    text ?? query.map { _ in wording.empty.noResultsAdvice.spans }
  }

  /// The look the empty state is drawn and sent as, `nil` for the default one. A drop zone
  /// is one in every style.
  package var variant: EmptyVariant? {
    guard !isDropZone else {
      return .drop
    }
    switch style.look {
    case .automatic: return nil
    case .center: return .center
    case .inline: return .inline
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      drawing(in: environment)
        .environment(\._stackAxis, nil)
    }
  }

  /// Creates an empty state with views below its words, or after them in a row.
  ///
  /// - Parameters:
  ///   - title: What is not there, `nil` for no title.
  ///   - icon: The icon, `nil` for the one its style and tone bring.
  ///   - text: The muted line after the title, `nil` for none.
  ///   - content: What a person can do about it.
  public init(
    _ title: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    text: (any SpansConvertible)? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title?.spans
    self.icon = icon
    self.text = text?.spans
    self.content = content()
  }

  /// Draws a rounded border around this empty state in the style ``EmptyStyle/inline``.
  public func framed(_ framed: Bool = true) -> Self {
    setting(\.isFramed, framed)
  }

  /// Draws this empty state as a place to drop files: a column in a dashed border, in every
  /// ``EmptyStyle``.
  public func dropZone(_ dropZone: Bool = true) -> Self {
    setting(\.isDropZone, dropZone)
  }

  /// Draws this drop zone's border heavy and in the accent color, for while a file is held
  /// over it.
  public func over(_ over: Bool = true) -> Self {
    setting(\.isOver, over)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.emptyStyle
    wording = environment.wording
  }

  /// The empty state as the reference draws it, for `environment`'s roles and charset.
  ///
  /// The looks are one tree, so what the actions hold keeps its state and its focus when
  /// the style around the empty state changes.
  private func drawing(in environment: EnvironmentValues) -> some View {
    let look = variant ?? .center
    let roles = environment.styleRoles
    let charset = environment.charset
    let tone = environment.commonProps.tone
    let shown = icon ?? defaultIcon(look, tone: tone)
    let glyph = shown?.glyph(in: charset) ?? .none
    let iconRole = iconRole(of: shown, tone: tone)
    let titleSpans = styled(
      shownTitle?.runs.drawnAsText(in: charset, wording: wording) ?? [], role: .primary,
      bold: true)
    let textSpans = styled(
      shownText?.runs.drawnAsText(in: charset, wording: wording) ?? [], role: .secondary,
      bold: false)
    let isInline = look == .inline
    let isZone = look == .drop
    let arrangement: _EmptyArrangement =
      isInline
      ? .row(_EmptyInlineLayout())
      : .column(
        _EmptyColumnLayout(
          hasIcon: !glyph.isNone, hasTitle: !titleSpans.isEmpty,
          hasText: !textSpans.isEmpty, margin: isZone ? 0 : 1, gap: isZone ? 0 : 1,
          edge: isZone ? 1 : 0, sharesRow: isZone))
    let border: BorderStyle =
      switch (isZone, isOver) {
      case (false, _): .rounded
      case (true, false): .dashed
      case (true, true): .heavyDashed
      }
    // The icon, the title or the row's lead, the line under the title, and the actions.
    return Box(border: border) {
      _EmptyLayout(arrangement: arrangement) {
        _Clamped(forwardsHeight: !isInline) {
          TextRows(
            glyph.isNone && isInline
              ? []
              : [
                TextSpan(isInline ? glyph.beforeLabel : glyph.text, look: .role(iconRole))
              ]
          )
          .lineLimit(1)
        }
        _Clamped(forwardsHeight: true) {
          if isInline {
            TextRows(_EmptyInlineLead(title: titleSpans, text: textSpans).spans)
          } else {
            _EmptyLines(spans: titleSpans)
          }
        }
        _Clamped(forwardsHeight: true) {
          if !isInline {
            _EmptyLines(spans: textSpans)
          }
        }
        _Clamped(forwardsHeight: true) {
          HStack(spacing: .sm) { Slot(content) }
        }
      }
    }
    .ringStyle(isZone && isOver ? roles[.accent] : nil)
    .frameless(!isZone && !(isInline && isFramed))
  }

  /// The role the icon draws in: a tone icon (`check`, `xmark`, `warning`, `info`) keeps its
  /// catalog role, any other icon takes the tone's, and with no tone it is `secondary`.
  private func iconRole(of icon: IconName?, tone: Tone?) -> StyleRole {
    if let role = icon?.defaultRole, [.success, .error, .warning, .info].contains(role) {
      return role
    }
    return tone?.role ?? .secondary
  }

  /// The icon the look draws where none is named: the mark of a warning or an error tone,
  /// else the look's own.
  private func defaultIcon(_ look: EmptyVariant, tone: Tone?) -> IconName? {
    if let tone, tone == .warning || tone == .error {
      return tone.markIcon
    }
    switch look {
    case .center: return .inbox
    case .drop: return .filePlus
    case .inline: return nil
    }
  }

  /// `spans` in `role` where they name no role of their own, and bold when `bold`.
  private func styled(_ spans: [TextSpan], role: StyleRole, bold: Bool) -> [TextSpan] {
    spans.map { span in
      var span = span
      span.look = span.look ?? .role(role)
      if bold {
        span.style.attributes.insert(.bold)
      }
      return span
    }
  }
}

extension Empty where Content == EmptyView {
  /// Creates an empty state of words alone.
  ///
  /// - Parameters:
  ///   - title: What is not there, `nil` for no title.
  ///   - icon: The icon, `nil` for the one its style and tone bring.
  ///   - text: The muted line after the title, `nil` for none.
  public init(
    _ title: (any SpansConvertible)? = nil,
    icon: IconName? = nil,
    text: (any SpansConvertible)? = nil
  ) {
    self.init(title, icon: icon, text: text) {}
  }

  /// Creates the empty state of a search for `query` that found nothing, in the words of
  /// `Wording.empty`.
  public static func search(text query: String) -> Self {
    Self(icon: .search).setting(\.query, query)
  }
}

// MARK: - Drawing
/// How an empty state's four children are laid out: the two looks of one tree.
private enum _EmptyArrangement: Equatable {
  case column(_EmptyColumnLayout)
  case row(_EmptyInlineLayout)
}

private struct _EmptyLayout: Equatable, Layout {
  let arrangement: _EmptyArrangement

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    switch arrangement {
    case .column(let layout): layout.sizeThatFits(proposal, subviews: subviews)
    case .row(let layout): layout.sizeThatFits(proposal, subviews: subviews)
    }
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    switch arrangement {
    case .column(let layout):
      layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews)
    case .row(let layout):
      layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews)
    }
  }
}

/// The run of an inline empty state after its icon: the title, two cells, and the text.
private struct _EmptyInlineLead {
  let spans: [TextSpan]

  init(title: [TextSpan], text: [TextSpan]) {
    var spans = title
    if !title.isEmpty, !text.isEmpty {
      spans.append(TextSpan("  "))
    }
    spans += text
    self.spans = spans
  }
}

/// Lays out an inline empty state: its icon, its run of title and text, and the actions at
/// the right edge, or under the run at the right edge when the three do not fit one row.
///
/// The run wraps in the width the icon leaves, each row past the icon, which stays on the
/// first. Under a fixed height the actions keep their rows and the run fills the rest, at
/// least one, its last row cut by the truncation mark.
private struct _EmptyInlineLayout: Equatable, Layout {
  private struct Shape {
    var columns: Int
    var iconColumns: Int
    var leadRows: Int
    var actionColumns: Int
    var actionRows: Int
    var sharesRow: Bool
    var rows: Int { leadRows + (sharesRow ? 0 : actionRows) }
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 4 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let shape = shape(
      width: proposal.width, height: proposal.height, base: proposal.fractionBase,
      subviews)
    return TerminalSize(
      columns: shape.columns,
      rows: proposal.height.map { min(shape.rows, $0) } ?? shape.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 4 else {
      return
    }
    let shape = shape(
      width: bounds.size.columns, height: bounds.size.rows, base: proposal.fractionBase,
      subviews)
    let origin = bounds.origin
    let columns = bounds.size.columns
    // The row's lead holds the title and the text, so the line under the title is empty.
    subviews[2].place(
      at: origin, proposal: ProposedSize(width: 0, height: 0),
      clip: Rect(column: 0, row: 0, columns: 0, rows: 0))
    let icon = min(shape.iconColumns, columns)
    subviews[0].place(
      at: origin,
      proposal: ProposedSize(width: icon, height: 1),
      clip: Rect(column: origin.column, row: origin.row, columns: icon, rows: 1))
    let runOrigin = TerminalPosition(column: origin.column + icon, row: origin.row)
    subviews[1].place(
      at: runOrigin,
      proposal: ProposedSize(width: columns - icon, height: shape.leadRows),
      clip: Rect(
        column: runOrigin.column, row: runOrigin.row, columns: columns - icon,
        rows: shape.leadRows))
    guard shape.actionRows > 0 else {
      subviews[3].place(
        at: origin, proposal: ProposedSize(width: 0, height: 0),
        clip: Rect(column: 0, row: 0, columns: 0, rows: 0))
      return
    }
    let row = origin.row + (shape.sharesRow ? 0 : shape.leadRows)
    let column = origin.column + max(columns - shape.actionColumns, 0)
    subviews[3].place(
      at: TerminalPosition(column: column, row: row),
      proposal: ProposedSize(
        width: shape.actionColumns, height: shape.actionRows,
        base: proposal.fractionBase),
      clip: Rect(
        column: column, row: row, columns: min(shape.actionColumns, columns),
        rows: shape.actionRows))
  }

  private func shape(
    width: Int?, height: Int?, base: FractionBase, _ subviews: Subviews
  ) -> Shape {
    let icon = subviews[0].sizeThatFits(ProposedSize(width: nil, height: 1)).columns
    let run = subviews[1].sizeThatFits(ProposedSize(width: nil, height: 1)).columns
    let actions = subviews[3].sizeThatFits(
      ProposedSize(width: nil, height: nil, base: base))
    let hasActions = actions.rows > 0 && actions.columns > 0
    let actionRows = hasActions ? actions.rows : 0
    guard let width else {
      let gap = hasActions ? 2 : 0
      return Shape(
        columns: icon + run + gap + (hasActions ? actions.columns : 0),
        iconColumns: icon, leadRows: 1, actionColumns: actions.columns,
        actionRows: actionRows, sharesRow: true)
    }
    let sharesRow = icon + run + 1 + actions.columns <= width
    var leadRows = 1
    if !sharesRow, width > icon {
      let wrapped = subviews[1].sizeThatFits(
        ProposedSize(width: width - icon, height: nil))
      leadRows = max(wrapped.rows, 1)
      if let height {
        leadRows = max(min(leadRows, height - actionRows), 1)
      }
    }
    return Shape(
      columns: width, iconColumns: icon, leadRows: leadRows,
      actionColumns: actions.columns, actionRows: actionRows, sharesRow: sharesRow)
  }
}

/// Spans wrapped to the width and drawn centred, one row at a time.
///
/// A row breaks at spaces, a word wider than the width breaks between graphemes, and rows
/// beyond the height are left out, the last one drawn cut by the truncation mark.
private struct _EmptyLines: Equatable, LeafView {
  typealias Body = Never

  private struct Cell {
    var text: String
    var width: Int
    var span: Int
    var isSpace: Bool
  }

  let spans: [TextSpan]

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let rows = Array(wrap(width: proposal.width).prefix(proposal.height ?? .max))
    let columns = rows.map(width(of:)).max() ?? 0
    return TerminalSize(
      columns: proposal.width.map { min(columns, $0) } ?? columns, rows: rows.count)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let all = wrap(width: size.columns)
    let rows = Array(all.prefix(size.rows))
    let mark = environment.charset == .ascii ? "~" : "…"
    for (index, source) in rows.enumerated() {
      var row = source
      if index == rows.count - 1, rows.count < all.count {
        while width(of: row) > max(size.columns - 1, 0), !row.isEmpty {
          row.removeLast()
        }
        row.append(Cell(text: mark, width: 1, span: row.last?.span ?? 0, isSpace: false))
      }
      var column = max((size.columns - width(of: row)) / 2, 0)
      var start = 0
      while start < row.count {
        var end = start + 1
        while end < row.count, row[end].span == row[start].span {
          end += 1
        }
        let run = row[start..<end]
        region.write(
          run.map(\.text).joined(),
          at: TerminalPosition(column: column, row: index),
          style: environment.defaultStyle.merging(
            spans[row[start].span].resolvedStyle(in: environment.styleRoles)))
        column += run.reduce(0) { $0 + $1.width }
        start = end
      }
    }
  }

  private func width(of row: [Cell]) -> Int {
    row.reduce(0) { $0 + $1.width }
  }

  /// The source lines as rows of at most `width` cells: the whole line under a nil width.
  private func wrap(width: Int?) -> [[Cell]] {
    var lines: [[Cell]] = [[]]
    for (index, span) in spans.enumerated() {
      for character in span.content {
        if character.endsTextLine {
          lines.append([])
          continue
        }
        let text = String(character)
        let cells = terminalCellWidth(of: text)
        // A space of no cells, such as a tab, draws nothing but still lets the row break.
        guard cells > 0 || character.isWhitespace else {
          continue
        }
        lines[lines.count - 1].append(
          Cell(
            text: text, width: cells, span: index,
            isSpace: character.isWhitespace && span.form != .keycap))
      }
    }
    guard let width else {
      return lines.map { Array($0.drop(while: \.isSpace)) }
    }
    var rows: [[Cell]] = []
    for line in lines {
      var row: [Cell] = []
      var rowWidth = 0
      var gap: [Cell] = []
      var index = 0
      while index < line.count {
        if line[index].isSpace {
          gap.append(line[index])
          index += 1
          continue
        }
        var word: [Cell] = []
        while index < line.count, !line[index].isSpace {
          word.append(line[index])
          index += 1
        }
        let wordWidth = self.width(of: word)
        let gapWidth = self.width(of: gap)
        if !row.isEmpty, rowWidth + gapWidth + wordWidth <= width {
          row += gap + word
          rowWidth += gapWidth + wordWidth
        } else {
          if !row.isEmpty {
            rows.append(row)
          }
          row = []
          rowWidth = 0
          for cell in word {
            if rowWidth + cell.width > width, !row.isEmpty {
              rows.append(row)
              row = []
              rowWidth = 0
            }
            row.append(cell)
            rowWidth += cell.width
          }
        }
        gap = []
      }
      rows.append(row)
    }
    return rows
  }
}

/// Lays out a centred or dropped empty state's four children: the icon, the title, the
/// text, and the actions.
///
/// The column is at most 72 cells wide and centred in the width, and its rows are centred
/// in the height; the title and the text wrap to the column less `margin` cells on each
/// side. Under a height that is too short the text gives up rows first, then the icon and
/// the gap under it, the edge rows, the gap above the actions, and the title's later rows.
private struct _EmptyColumnLayout: Equatable, Layout {
  private struct Plan {
    var width = 0
    var wrapWidth = 0
    var iconColumns = 0
    var titleColumns = 0
    var textColumns = 0
    var actionColumns = 0
    var iconRows = 0
    var iconGap = 0
    var titleRows = 0
    var textRows = 0
    var actionGap = 0
    var actionRows = 0
    var shared = false
    var edge = 0

    var rows: Int {
      2 * edge + iconRows + iconGap + titleRows + textRows + actionGap
        + (shared ? max(actionRows - textRows, 0) : actionRows)
    }

    var widest: Int {
      max(
        iconColumns, titleColumns, shared ? textColumns + 1 + actionColumns : textColumns,
        actionColumns)
    }
  }

  /// The widest column.
  private static let readableWidth = 72

  let hasIcon: Bool
  let hasTitle: Bool
  let hasText: Bool
  let margin: Int
  let gap: Int
  let edge: Int
  let sharesRow: Bool

  /// What a fraction in a part is of when one in the empty state is of `base`: the widest
  /// column that has room in it, and its whole height.
  private static func base(_ base: FractionBase) -> FractionBase {
    FractionBase(width: base.width.map { min($0, readableWidth) }, height: base.height)
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.count == 4 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let plan = plan(
      width: proposal.width, height: proposal.height, base: proposal.fractionBase,
      subviews)
    return TerminalSize(
      columns: proposal.width ?? (plan.widest > 0 ? plan.widest + 2 * margin : 0),
      rows: proposal.height ?? plan.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.count == 4 else {
      return
    }
    let plan = plan(
      width: bounds.size.columns, height: bounds.size.rows, base: proposal.fractionBase,
      subviews)
    let left = bounds.origin.column + max((bounds.size.columns - plan.width) / 2, 0)
    var row = bounds.origin.row + max((bounds.size.rows - plan.rows) / 2, 0) + plan.edge
    func place(_ index: Int, column: Int, columns: Int, rows: Int) {
      let position = TerminalPosition(column: column, row: row)
      subviews[index].place(
        at: position,
        proposal: ProposedSize(
          width: columns, height: rows, base: Self.base(proposal.fractionBase)),
        clip: Rect(column: column, row: row, columns: columns, rows: rows))
    }
    func hide(_ index: Int) {
      subviews[index].place(
        at: bounds.origin, proposal: ProposedSize(width: 0, height: 0),
        clip: Rect(column: 0, row: 0, columns: 0, rows: 0))
    }
    if plan.iconRows > 0 {
      place(
        0, column: left + (plan.width - plan.iconColumns) / 2, columns: plan.iconColumns,
        rows: 1)
      row += plan.iconRows + plan.iconGap
    } else {
      hide(0)
    }
    if plan.titleRows > 0 {
      place(
        1, column: left + (plan.width - plan.titleColumns) / 2,
        columns: plan.titleColumns,
        rows: plan.titleRows)
      row += plan.titleRows
    } else {
      hide(1)
    }
    if plan.shared {
      let total = plan.textColumns + 1 + plan.actionColumns
      let column = left + (plan.width - total) / 2
      place(2, column: column, columns: plan.textColumns, rows: 1)
      place(
        3, column: column + plan.textColumns + 1, columns: plan.actionColumns,
        rows: plan.actionRows)
      return
    }
    if plan.textRows > 0 {
      place(
        2, column: left + (plan.width - plan.textColumns) / 2, columns: plan.textColumns,
        rows: plan.textRows)
      row += plan.textRows
    } else {
      hide(2)
    }
    if plan.actionRows > 0 {
      row += plan.actionGap
      let columns = min(plan.actionColumns, plan.width)
      let column = left + (plan.width - columns) / 2
      place(3, column: column, columns: columns, rows: plan.actionRows)
    } else {
      hide(3)
    }
  }

  private func plan(
    width: Int?, height: Int?, base: FractionBase, _ subviews: Subviews
  ) -> Plan {
    var plan = Plan()
    plan.width = min(width ?? Self.readableWidth, Self.readableWidth)
    plan.wrapWidth = max(plan.width - 2 * margin, 0)
    plan.edge = edge
    let wrap = ProposedSize(width: plan.wrapWidth, height: nil)
    if hasIcon {
      let size = subviews[0].sizeThatFits(ProposedSize(width: nil, height: 1))
      plan.iconColumns = size.columns
      plan.iconRows = size.columns > 0 ? 1 : 0
    }
    if hasTitle {
      let size = subviews[1].sizeThatFits(wrap)
      plan.titleColumns = size.columns
      plan.titleRows = size.rows
    }
    if hasText {
      let size = subviews[2].sizeThatFits(wrap)
      plan.textColumns = size.columns
      plan.textRows = size.rows
    }
    let actions = subviews[3].sizeThatFits(
      ProposedSize(width: nil, height: nil, base: Self.base(base)))
    if actions.rows > 0, actions.columns > 0 {
      plan.actionColumns = actions.columns
      plan.actionRows = actions.rows
    }
    plan.shared =
      sharesRow && plan.actionRows > 0 && plan.textRows == 1
      && plan.textColumns + 1 + plan.actionColumns <= plan.width
    let above = plan.iconRows + plan.titleRows + plan.textRows
    plan.iconGap =
      plan.iconRows > 0 && plan.titleRows + plan.textRows + plan.actionRows > 0 ? 1 : 0
    plan.actionGap = plan.actionRows > 0 && !plan.shared && above > 0 ? gap : 0
    if let height, plan.rows > height {
      shrink(&plan, to: height)
    }
    return plan
  }

  /// Takes rows out of `plan` until it fits `height`, or nothing more may go.
  private func shrink(_ plan: inout Plan, to height: Int) {
    var excess = plan.rows - height
    // A row the text shares with an action is the action's too, so cutting the text gives
    // no row back.
    if !plan.shared {
      let cut = min(excess, plan.textRows)
      plan.textRows -= cut
      excess -= cut
    }
    if excess > 0, plan.iconRows > 0 {
      excess -= plan.iconRows + plan.iconGap
      plan.iconRows = 0
      plan.iconGap = 0
    }
    if excess > 0, plan.edge > 0 {
      excess -= 2 * plan.edge
      plan.edge = 0
    }
    if excess > 0, plan.actionGap > 0 {
      excess -= plan.actionGap
      plan.actionGap = 0
    }
    if excess > 0, plan.titleRows > 1 {
      plan.titleRows -= min(excess, plan.titleRows - 1)
    }
  }
}
