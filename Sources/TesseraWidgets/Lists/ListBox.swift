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

  /// The words of the rows of `content` outside `built`, those before it and those after
  /// it, one text to a line, read without building the rows: those of each view that gives
  /// its words, which the containers around it are walked to find. A view that draws through
  /// its `body` is not looked into.
  static func words<Content: View>(
    of content: Content, outside built: Range<Int>
  ) -> (before: [String], after: [String]) {
    var before: [String] = []
    var after: [String] = []
    var words: [String] = []
    func read(_ child: _ViewChild) {
      if let view = child.view as? any _CopyableTextView {
        if !view.copyableText.isEmpty {
          words.append(view.copyableText)
        }
      } else if let structural = child.view as? any _StructuralView {
        structural._visitChildren(
          in: child.environment, environmentOverrides: child.environmentOverrides, read)
      }
    }
    var index = 0
    visit(content, in: EnvironmentValues(), environmentOverrides: []) { child, _ in
      if !built.contains(index) {
        words = []
        read(child)
        if index < built.lowerBound {
          before += words
        } else {
          after += words
        }
      }
      index += 1
    }
    return (before, after)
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

  /// `child` as a list holds it: an item, bare or given an `.id`, without its own action,
  /// so that a click on the row reaches the list and not the item.
  static func listed(_ child: _ViewChild) -> _ViewChild {
    if let item = child.view as? Item {
      return replacing(child, with: item.listed())
    }
    if let identified = child.view as? any ListedRow {
      return replacing(child, with: identified.listed())
    }
    return child
  }

  private static func replacing(_ child: _ViewChild, with view: some View) -> _ViewChild {
    _ViewChild(
      slot: child.slot, view: view, environment: child.environment,
      environmentOverrides: child.environmentOverrides)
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

/// A row that holds an item inside a wrapper the list can see through.
private protocol ListedRow: View {
  /// This row with its item as a list holds it.
  func listed() -> any View
}

extension _IDView: ListedRow where Content == Item {
  fileprivate func listed() -> any View {
    ListedItemID(item: content.listed(), id: AnyHashable(id))
  }
}

/// An item given an `.id`, held as a list holds it: the same one child under the same slot
/// as the `.id` makes, around the item without its own action.
private struct ListedItemID: View, _StructuralView {
  typealias Body = Never

  let item: Item
  let id: AnyHashable

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .explicit(id), view: item, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}

/// The rows of a list, a scroll indicator beside them when they overflow, and the empty
/// line when there are none.
///
/// It places the rows from `offset`, one on each line and as wide as the list less the
/// indicator's column, and leaves the rows outside the window unplaced, so they draw
/// nothing. It does not build the rows outside the window at all: a row is one line tall,
/// so the rows in view are known from the offset, and a row's own state is rebuilt when it
/// scrolls back into view.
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

  /// The index of the first row placed.
  private var first: Int {
    ListScroll(offset: offset).clamped(count: rows.count, visible: visible).offset
  }

  /// The rows that become children: those in view.
  private var built: Range<Int> {
    first..<(first + visible)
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
      && empty == other.empty && emptyLook == other.emptyLook
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    ListScan.visit(
      content, in: environment, environmentOverrides: environmentOverrides,
      window: overflows ? built : nil
    ) { child, info in
      var child = ListScan.listed(child)
      child.environment.listRow = ListRowContext(
        isEnabled: info.isEnabled, isSelected: info.id == selection, filter: filter)
      child.environmentOverrides.append(.keyPath(\EnvironmentValues.listRow))
      visit(child)
    }
    if overflows {
      visit(
        _ViewChild(
          slot: .explicit("list.indicator"),
          view: ScrollIndicator(
            axis: .vertical, contentExtent: rows.count, viewportExtent: visible,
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

extension ListBox: _PartlyBuiltView {
  var unbuiltWords: (before: [String], after: [String]) {
    overflows ? ListScan.words(of: content, outside: built) : ([], [])
  }
}

/// The line a list shows while it has no rows, in `secondary`.
private struct ListEmptyLine: Equatable, LeafView {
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
