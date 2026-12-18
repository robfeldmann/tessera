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

/// A row of a list as the list sees it: the id it is selected by, and whether it can be.
package struct ListRowInfo: Equatable, Sendable {
  package var id: String
  package var isEnabled: Bool
}

/// Reads the rows out of a list's content without drawing it.
enum ListScan {
  /// The rows of `content`, in order.
  static func rows<Content: View>(of content: Content) -> [ListRowInfo] {
    var rows: [ListRowInfo] = []
    visit(content, in: EnvironmentValues(), environmentOverrides: []) { _, info in
      rows.append(info)
    }
    return rows
  }

  /// Visits each row of `content` with what the list knows of it.
  ///
  /// A `ForEach`, a group and a branch hold rows, not a row: the rows they hold are
  /// visited, each in a slot of its own path so that two groups' first rows do not meet.
  /// With a `window`, only the rows whose index is in it are visited.
  static func visit<Content: View>(
    _ content: Content,
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    window: Range<Int>? = nil,
    _ visit: (_ViewChild, ListRowInfo) -> Void
  ) {
    var index = 0
    func flatten(_ child: _ViewChild, path: String) {
      if let list = child.view as? any _ViewList {
        list._visitChildren(
          in: child.environment, environmentOverrides: child.environmentOverrides
        ) { flatten($0, path: path + child.slot.description + "/") }
        return
      }
      defer { index += 1 }
      if let window, !window.contains(index) {
        return
      }
      let row = Self.info(of: child, index: index)
      visit(
        path.isEmpty
          ? child
          : _ViewChild(
            slot: .explicit(path + child.slot.description), view: child.view,
            environment: child.environment,
            environmentOverrides: child.environmentOverrides),
        row)
    }
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides
    ) { flatten($0, path: "") }
  }

  /// The row `child` is, the `index`th of its list. A row's id is the one its `ForEach`
  /// keys it by or its `.id` gives it, and its position in the list otherwise; a row is
  /// enabled unless it is an item that is disabled.
  static func info(of child: _ViewChild, index: Int) -> ListRowInfo {
    var id = child.slot.keyedID.map { String(describing: $0) }
    var isEnabled = true
    var current = child
    while true {
      if let item = current.view as? Item {
        isEnabled = !item.isDisabled
        break
      }
      guard let structural = current.view as? any _StructuralView else {
        break
      }
      var first: _ViewChild?
      structural._visitChildren(
        in: current.environment, environmentOverrides: current.environmentOverrides
      ) { child in
        if first == nil {
          first = child
        }
      }
      guard let first else {
        break
      }
      if id == nil, case .explicit(let explicit) = first.slot {
        id = String(describing: explicit)
      }
      current = first
    }
    return ListRowInfo(id: id ?? String(index), isEnabled: isEnabled)
  }
}

/// The rows of a list, a scroll indicator beside them when they overflow, and the empty
/// line when there are none.
///
/// It places the rows from `offset`, one on each line and as wide as the list less the
/// indicator's column, and leaves the rows outside the window unplaced, so they draw
/// nothing. A virtual list does not build the rows outside the window at all.
struct ListBox<Content: View>: _LayoutView {
  typealias Body = Never

  let content: Content
  let rows: [ListRowInfo]
  let selection: String?
  let filter: String?
  let empty: Spans?
  let emptyLook: ListEmptyLook
  /// The most rows in view, or `nil` for as many as there are.
  let cap: Int?
  /// The index of the first row in view.
  let offset: Int
  /// Whether the rows outside the window are left unbuilt.
  var isVirtual = false

  /// The index of the first row placed.
  private var first: Int {
    min(max(offset, 0), max(rows.count - visible, 0))
  }

  /// The rows that become children: every row, or those in view when virtual.
  private var built: Range<Int> {
    isVirtual ? first..<(first + visible) : 0..<rows.count
  }

  private var visible: Int {
    cap.map { min(rows.count, max($0, 1)) } ?? rows.count
  }

  private var overflows: Bool {
    rows.count > visible
  }

  private var showsEmpty: Bool {
    rows.isEmpty && empty != nil
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return rows == other.rows && cap == other.cap && offset == other.offset
      && isVirtual == other.isVirtual && empty == other.empty
      && emptyLook == other.emptyLook
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    ListScan.visit(
      content, in: environment, environmentOverrides: environmentOverrides,
      window: isVirtual ? built : nil
    ) { child, info in
      var child = child
      child.environment.listRow = ListRowContext(
        isSelected: info.id == selection, filter: filter)
      child.environmentOverrides.append(.keyPath(\EnvironmentValues.listRow))
      visit(child)
    }
    if overflows {
      visit(
        _ViewChild(
          slot: .explicit("list.indicator"),
          view: ListIndicator(
            thumb: ScrollThumb(
              track: visible, content: rows.count, viewport: visible, offset: offset)),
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
    let rowCount = visible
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
    let first = self.first
    let built = self.built
    for row in first..<min(first + visible, rows.count) {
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

/// The scroll indicator of a capped list: a thumb on a track, one cell wide.
private struct ListIndicator: Equatable, LeafView {
  var thumb: ScrollThumb

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: proposal.height ?? thumb.start + thumb.length)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isASCII = environment.charset == .ascii
    let thumbRange = thumb.start..<(thumb.start + thumb.length)
    for row in 0..<region.bounds.size.rows {
      let isThumb = thumbRange.contains(row)
      region.write(
        isThumb ? (isASCII ? "#" : "█") : (isASCII ? "|" : "│"),
        at: TerminalPosition(column: 0, row: row),
        style: roles[isThumb ? .accent : .border])
    }
  }
}

/// The line a list shows while it has no rows, in `secondary`.
private struct ListEmptyLine: Equatable, LeafView {
  var spans: Spans
  var look: ListEmptyLook

  private var width: Int {
    cellWidth(of: spans.plainText)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 2 + width, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    var column =
      switch look {
      case .atLabelColumn: 2
      case .centred: max((region.bounds.size.columns - width) / 2, 0)
      }
    for span in spans.runs {
      let style = roles[.secondary].merging(span.resolvedStyle(in: roles))
      region.write(
        span.content, at: TerminalPosition(column: column, row: 0), style: style)
      column += cellWidth(of: span.content)
    }
  }
}
