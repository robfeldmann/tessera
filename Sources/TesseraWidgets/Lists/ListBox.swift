import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How a ``List`` draws the line it shows while it has no rows.
@_spi(Looks) public enum ListEmptyLook: KindLook {
  /// At the label column of a row, as the design page draws it.
  case atLabelColumn
  /// Centred in the list's width, as an empty state is.
  case centred
}

/// The rows of a list, a scroll indicator beside them when they overflow, and the empty
/// line when there are none.
///
/// It places the rows from `offset`, one on each line and as wide as the list less the
/// indicator's column, and leaves the rows outside the window unplaced, so they draw
/// nothing. Of a long list it does not build those rows at all: a row is one line tall, so
/// the rows in view are known from the offset, and a row's own state is rebuilt when it
/// scrolls back into view.
struct ListBox<Value: Hashable>: _LayoutView {
  typealias Body = Never

  let rows: ListRowTable<Value>
  let selection: Value?
  /// Whether a press on a row acts, so that the row under the pointer shows it.
  let takesChoices: Bool
  let filter: String?
  let empty: Spans?
  let emptyLook: ListEmptyLook
  /// The most rows in view, or `nil` for as many as there are.
  let cap: Int?
  /// The index of the first row in view.
  let offset: Int

  /// How many rows were in view at the last layout.
  let inView: Int
  /// The rows that become children.
  let built: Range<Int>
  /// Whether the list takes no more rows than it is offered. A described surface scrolls
  /// the rows itself.
  let fitsRoom: Bool

  /// The rows the list asks for.
  private var asked: Int {
    cap.map { min(rows.count, max($0, 1)) } ?? rows.count
  }

  private var overflows: Bool {
    rows.count > inView
  }

  private var showsEmpty: Bool {
    rows.isEmpty && empty != nil
  }

  /// A row that is selected moves nothing here, but a scroll view around a focused list
  /// brings it into sight as it lays out, so another selection is another layout.
  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return selection == other.selection && rows.count == other.rows.count
      && cap == other.cap && offset == other.offset
      && inView == other.inView && built == other.built && fitsRoom == other.fitsRoom
      && empty == other.empty && emptyLook == other.emptyLook
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    for index in built {
      let row = rows[index]
      var environment = environment
      environment.listRow = ListRowContext(
        isEnabled: takesChoices && row.isSelectable,
        isSelected: selection != nil && row.value == selection, filter: filter)
      visit(
        _ViewChild(
          slot: row.child.slot, view: row.child.view, environment: environment,
          environmentOverrides: environmentOverrides + [
            .keyPath(\EnvironmentValues.listRow)
          ]))
    }
    if overflows {
      visit(
        _ViewChild(
          slot: .explicit("list.indicator"),
          view: ScrollIndicator(
            axis: .vertical, contentExtent: rows.count, viewportExtent: inView,
            effectiveOffset: offset),
          environment: environment, environmentOverrides: environmentOverrides))
    }
    if showsEmpty, let empty {
      visit(
        _ViewChild(
          slot: .explicit("list.empty"),
          view: ListEmptyLine(spans: empty, look: emptyLook),
          environment: environment, environmentOverrides: environmentOverrides))
    }
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    var rowCount = asked
    if fitsRoom, rowCount > 0, let room = proposal.height {
      rowCount = max(min(rowCount, room), 1)
    }
    var width = proposal.width
    if width == nil {
      var widest = 0
      for index in 0..<built.count {
        let size = Subviews(subviews)[index].sizeThatFits(
          ProposedSize(width: nil, height: 1))
        widest = max(widest, size.columns)
      }
      if showsEmpty, let line = Subviews(subviews).last {
        widest = max(
          widest, line.sizeThatFits(ProposedSize(width: nil, height: 1)).columns)
      }
      width = widest + (overflows ? 1 : 0)
    }
    return TerminalSize(columns: width ?? 0, rows: showsEmpty ? 1 : rowCount)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    let all = Subviews(subviews)
    let rowWidth = max(bounds.size.columns - (overflows ? 1 : 0), 0)
    let visible = fitsRoom ? min(asked, bounds.size.rows) : asked
    let first = ListScroll(offset: offset).clamped(count: rows.count, visible: visible)
      .offset
    for row in built.clamped(to: first..<(first + visible)) {
      all[row - built.lowerBound].place(
        at: TerminalPosition(
          column: bounds.origin.column, row: bounds.origin.row + row - first),
        proposal: ProposedSize(width: rowWidth, height: 1))
    }
    var next = built.count
    if overflows {
      all[next].place(
        at: TerminalPosition(
          column: bounds.origin.column + rowWidth, row: bounds.origin.row),
        proposal: ProposedSize(width: 1, height: visible))
      next += 1
    }
    if showsEmpty {
      all[next].place(
        at: bounds.origin, proposal: ProposedSize(width: bounds.size.columns, height: 1))
    }
  }
}

extension ListBox: _PartlyBuiltView {
  /// The words of the rows before those built and of those after them, one text to a line:
  /// those of each view that gives its words, which the containers around it are walked to
  /// find. A view that draws through its `body` is not looked into.
  var unbuiltWords: (before: [String], after: [String]) {
    (words(of: 0..<built.lowerBound), words(of: built.upperBound..<rows.count))
  }

  var hasUnbuiltWords: Bool {
    let unbuilt = [0..<built.lowerBound, built.upperBound..<rows.count].joined()
    return unbuilt.contains { index in
      var found = false
      visitWordViews(in: rows[index].child) { found = found || $0.hasCopyableText }
      return found
    }
  }

  private func words(of range: Range<Int>) -> [String] {
    var words: [String] = []
    for index in range {
      visitWordViews(in: rows[index].child) { view in
        let copied = view.copyableText
        if !copied.isEmpty {
          words.append(copied)
        }
      }
    }
    return words
  }

  private func visitWordViews(
    in child: _ViewChild, _ visit: (any _CopyableTextView) -> Void
  ) {
    if let view = child.view as? any _CopyableTextView {
      visit(view)
    } else if let structural = child.view as? any _StructuralView {
      structural._visitChildren(
        in: child.environment, environmentOverrides: child.environmentOverrides
      ) {
        visitWordViews(in: $0, visit)
      }
    }
  }
}

/// The line a list shows while it has no rows, in `secondary`.
struct ListEmptyLine: Equatable, LeafView {
  var spans: Spans
  var look: ListEmptyLook

  /// The spans as a row of a list draws them in `environment`.
  private func drawn(in environment: EnvironmentValues) -> [TextSpan] {
    spans.runs.drawnInRow(in: environment.charset, wording: environment.wording)
  }

  private func width(in environment: EnvironmentValues) -> Int {
    cellWidth(of: drawn(in: environment).map(\.content).joined())
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 2 + width(in: environment), rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    var column =
      switch look {
      case .atLabelColumn: 2
      case .centred:
        max((region.bounds.size.columns - width(in: environment)) / 2, 0)
      }
    for span in drawn(in: environment) {
      let style = roles[.secondary].merging(span.resolvedStyle(in: roles))
      region.write(
        span.content, at: TerminalPosition(column: column, row: 0), style: style)
      column += cellWidth(of: span.content)
    }
  }
}
