@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Which items of a bar show in its row at a width, and which its `More` item holds.
///
/// The items that show are the longest run from the first that fits together with the
/// `More` item. An item the bar keeps, its active one, always shows: when it is not in
/// that run it takes the last place of the run that is not kept, and the item there goes
/// into `More`, so the hidden items stay in their order. When even the kept items and
/// `More` do not fit, they show anyway: `More` takes the bar's last cells, whole, and
/// the kept items are cut where it starts, so the rest stays within reach while the bar
/// is at least as wide as `More`; narrower than that, the frame cuts `More` too.
struct OverflowFit: Equatable {
  /// The indices of the items that show, in order.
  var shown: [Int]
  /// The indices of the items `More` holds, in order; empty when every item shows.
  var hidden: [Int]

  /// The fit of items `widths` cells wide in `available` cells, those at `kept` always
  /// showing, with `More` taking `moreWidth` of the count it holds. Every item shows when
  /// `available` is `nil` or holds them all.
  static func fitting(
    widths: [Int], kept: [Int], within available: Int?, moreWidth: (Int) -> Int
  ) -> Self {
    let all = Array(widths.indices)
    guard let available, widths.reduce(0, +) > available else {
      return Self(shown: all, hidden: [])
    }
    let kept = Set(kept.filter(widths.indices.contains)).sorted()
    func run(_ count: Int) -> Self {
      var shown = Array(all.prefix(count))
      let missing = kept.filter { $0 >= count }
      for _ in missing {
        guard let leaving = shown.lastIndex(where: { !kept.contains($0) }) else {
          break
        }
        shown.remove(at: leaving)
      }
      shown = (shown + missing).sorted()
      return Self(shown: shown, hidden: all.filter { !shown.contains($0) })
    }
    func width(_ fit: Self) -> Int {
      fit.shown.reduce(0) { $0 + widths[$1] }
        + (fit.hidden.isEmpty ? 0 : moreWidth(fit.hidden.count))
    }
    for count in stride(from: widths.count - 1, to: kept.count, by: -1) {
      let fit = run(count)
      if width(fit) <= available {
        return fit
      }
    }
    return run(kept.count)
  }
}

extension OverflowFit {
  /// The columns of the items that show, in order, and then `More`'s when it holds any, of
  /// items `widths` cells wide in `available` cells with `More` `moreWidth` wide. They run
  /// on from the first column; when they overrun `available`, `More` takes the last
  /// `moreWidth` cells, or starts at the first column when it is wider, and the items end
  /// where it starts, an item past it taking no columns.
  func columns(widths: [Int], moreWidth: Int, within available: Int) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    var column = 0
    for index in shown {
      ranges.append(column..<column + widths[index])
      column += widths[index]
    }
    guard !hidden.isEmpty else {
      return ranges
    }
    let start = column + moreWidth > available ? max(0, available - moreWidth) : column
    return ranges.map { min($0.lowerBound, start)..<min($0.upperBound, start) }
      + [start..<start + moreWidth]
  }
}

/// The `More` item that ends a bar whose items do not all fit: `More`, the count of the
/// items it holds, and a chevron, with one blank cell on each side.
enum OverflowItem {
  /// The cells the item labelled `label` takes when it holds `count` items, its blank cells
  /// included.
  static func width(count: Int, label: String) -> Int {
    2 + cellWidth(of: label) + 1 + cellWidth(of: String(count)) + 1 + 1
  }

  /// The cells of the bar's first row an item starting at `column` and `width` cells wide
  /// shows in a bar `columns` wide, cut at its edge so that a press on the item's part
  /// lands on a cell the bar draws; `nil` when it shows none.
  static func shownRect(column: Int, width: Int, within columns: Int) -> Rect? {
    let shown = min(width, columns - column)
    return shown > 0 ? Rect(column: column, row: 0, columns: shown, rows: 1) : nil
  }

  /// The mark of an item that opens a menu: it points down while the menu is closed and up
  /// while it is open.
  static func chevron(isOpen: Bool, charset: Charset) -> String {
    switch (isOpen, charset == .ascii) {
    case (false, false): "˅"
    case (true, false): "˄"
    case (false, true): "v"
    case (true, true): "^"
    }
  }
}

/// A row of a menu a bar opens: a group's sub-item, or an item `More` holds.
struct OwnedMenuRow: Equatable {
  /// The id a choice of the row names.
  var id: String
  var icon: IconName?
  var label: String
  /// The text at the right edge, in `secondary`.
  var detail: String?
}

extension Popover {
  /// The ring of a bar's menu: each row's icon, its label, and its detail at the right
  /// edge in `secondary`, the details cut to what `limit` cells leave; the row whose id is
  /// `cursor` is the current row.
  static func ownedMenu(
    _ menuRows: [OwnedMenuRow], cursor: String?, limit: Int?, roles: StyleRoles,
    charset: Charset
  ) -> Popover {
    var rows: [PopoverRow] = []
    let hasIcons = PopoverRow.hasIcons(menuRows.lazy.map(\.icon), charset: charset)
    for menuRow in menuRows {
      let isCurrent = menuRow.id == cursor
      var row = PopoverRow(isCurrent: isCurrent)
      if hasIcons {
        row.left = PopoverRow.iconCells(menuRow.icon, charset: charset) {
          isCurrent ? roles[.accent] : roles[$0.defaultRole]
        }
      }
      row.left.append(PopoverText(menuRow.label, Style()))
      if let detail = menuRow.detail {
        row.right = [PopoverText(detail, roles[.secondary])]
      }
      rows.append(row)
    }
    let natural = naturalInnerWidth(of: rows)
    guard let limit, limit - 2 < natural else {
      return Popover(rows: rows, innerWidth: natural)
    }
    let inner = max(limit - 2, 0)
    let left = rows.map(\.leftWidth).max() ?? 0
    let room = inner - gutter - left - 2 - 1
    for index in rows.indices where !rows[index].right.isEmpty {
      guard room > 0, let detail = rows[index].right.first else {
        rows[index].right = []
        continue
      }
      rows[index].right = [
        PopoverText(
          CellText.cut(detail.text, to: room, mark: charset.cutMark), detail.style)
      ]
    }
    return Popover(rows: rows, innerWidth: inner)
  }
}

extension OwnedMenuModel {
  /// The event that closes `group`'s menu, `More`'s or a group's.
  static func closing(_ group: Group) -> OwnedMenuEvent {
    group.isMore ? .more(open: false, rows: []) : .toggle(group.id, open: false)
  }

  /// The keys of `group`'s open menu: ↑ and ↓ move its cursor, Esc closes it, and Enter
  /// chooses the row the cursor is on.
  func keys(
    of group: Group, state: OwnedMenuState, wording: Wording
  ) -> [KeyDeclaration] {
    var declarations = [
      KeyDeclaration(
        KeyPattern(.up), label: wording.legend.move,
        event: OwnedMenuEvent.move(.previous).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.down), label: wording.legend.move,
        event: OwnedMenuEvent.move(.next).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.escape), label: wording.legend.close,
        event: Self.closing(group).described,
        priority: 3),
    ]
    if let row = cursorIndex(in: group, state: state) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.choose,
          event: OwnedMenuEvent.select(group.rows[row]).described, priority: 4))
    }
    return declarations
  }
}

extension TextOrNumber {
  /// The value as a bar draws it.
  var drawnText: String {
    switch self {
    case .number(let number): "\(number)"
    case .text(let text): text
    }
  }
}
