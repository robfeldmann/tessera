import Synchronization
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - Levels

/// One ring of an open menu: the rows of the menu or of a submenu, and the row lit in it.
struct MenuLevel: Equatable, Sendable {
  /// The entries of this ring.
  var items: [MenuItem]
  /// The id of the lit row, `nil` when no row is.
  var cursor: String?
  /// Whether the cursor has gone into the lit row's submenu, so the row is drawn as the
  /// current row of a part without focus.
  var isCursorInSubmenu = false
  /// ``MenuState/keyMoves``: a ring brings its lit row into sight when this changes.
  var keyMoves = 0
}

/// The rows a page moves in the ring the cursor is in, `0` while it does not scroll. That
/// ring writes it after a layout, and the menu's own ring, the only one the page keys
/// reach, reads it.
final class MenuPageSize: Sendable, Equatable {
  let rows = Atomic<Int>(0)

  static func == (lhs: MenuPageSize, rhs: MenuPageSize) -> Bool {
    lhs === rhs
  }
}

/// The events of a menu's rows that ``OwnedMenuEvent`` does not name.
enum MenuEvent {
  /// The cursor goes into the submenu of the row it is on.
  static let into = DescribedEvent(name: "into")
  /// The cursor comes out of a submenu, which closes.
  static let back = DescribedEvent(name: "back")
  /// Escape: the submenu closes, or, with none open, the menu.
  static let escape = DescribedEvent(name: "escape")
  /// The whole menu closes.
  static let close = DescribedEvent(name: "close")
  /// The row a submenu opens from went out of sight.
  static let lost = DescribedEvent(name: "lost")

  /// The cursor steps `rows` rows, a page of a menu that scrolls.
  static func page(_ rows: Int) -> DescribedEvent {
    DescribedEvent(name: "page", value: .integer(rows))
  }

  /// A ring's rows move `rows` lines down, or up when `rows` is negative.
  static func scroll(_ rows: Int) -> DescribedEvent {
    DescribedEvent(name: "scroll", value: .integer(rows))
  }
}

// MARK: - Lines

/// The lines inside a menu's ring, and the row each one belongs to.
struct MenuSheet: Equatable {
  struct Line: Equatable {
    var row: PopoverRow
    /// The row the line is of, `nil` for a header or a separator.
    var facts: MenuRowFacts?
    /// Whether the line is the first of its row.
    var isFirst = true
  }

  /// What one mark column shows.
  private struct MarkColumn {
    /// The check or the radio of a row that is on.
    var checks: Bool
    /// The icon of a row.
    var icons: Bool
  }

  private(set) var lines: [Line] = []
  /// The cells between the ring's sides that hold every line whole.
  private(set) var innerWidth = 0

  /// The lines of `level`: a row with a detail takes two, or one when `isDense`.
  init(
    _ level: MenuLevel, isDense: Bool, marks: MenuMarksLook, roles: StyleRoles,
    charset: Charset
  ) {
    let shapes = level.items.map(\.shape)
    // A menu with no icon, check or radio leaves the mark column out. ASCII draws no
    // icons: their names would not fit the column.
    let rows = shapes.compactMap { shape -> MenuRowFacts? in
      guard case .row(let facts) = shape else {
        return nil
      }
      return facts
    }
    let checks = rows.contains { $0.checked != nil || $0.radio != nil }
    let icons = charset != .ascii && rows.contains { $0.icon != nil }
    let columns: [MarkColumn] =
      switch marks {
      case .shared: checks || icons ? [MarkColumn(checks: checks, icons: icons)] : []
      case .apart:
        (checks ? [MarkColumn(checks: true, icons: false)] : [])
          + (icons ? [MarkColumn(checks: false, icons: true)] : [])
      }
    let trailing = columns.isEmpty ? 2 : 1
    for shape in shapes {
      switch shape {
      case .separator:
        lines.append(Line(row: .separator, facts: nil))
      case .header(let title):
        append(PopoverRow(left: [PopoverText(title, roles[.secondary])]), facts: nil)
      case .row(let facts):
        let isCurrent = !facts.isDisabled && facts.id == level.cursor
        let isInactive = isCurrent && level.isCursorInSubmenu
        let secondary = facts.isDisabled ? roles[.disabled] : roles[.secondary]
        let text =
          facts.isDisabled
          ? roles[.disabled] : facts.isDanger ? roles[.destructive] : Style()
        var row = PopoverRow(isCurrent: isCurrent, isCurrentInactive: isInactive)
        row.left = columns.flatMap {
          Self.mark(of: facts, in: $0, isInactive: isInactive, roles, charset)
        }
        row.left.append(PopoverText(facts.label, text))
        let detail = facts.disabledReason ?? facts.detail
        if isDense, let detail {
          row.left.append(PopoverText("  ", Style()))
          row.left.append(PopoverText(detail, secondary))
        }
        // A submenu row takes no key, so it shows none.
        if !facts.keys.isEmpty, facts.items.isEmpty {
          row.right = [
            PopoverText(MenubarPlan.chord(facts.keys, charset: charset), secondary)
          ]
        }
        if !facts.items.isEmpty {
          row.right.append(PopoverText(charset == .ascii ? ">" : "▸", secondary))
        }
        append(row, facts: facts, trailing: trailing)
        if !isDense, let detail {
          var second = PopoverRow(isCurrent: isCurrent, isCurrentInactive: isInactive)
          second.left = columns.map { _ in PopoverText("  ", Style()) }
          second.left.append(PopoverText(detail, secondary))
          append(second, facts: facts, isFirst: false, trailing: trailing)
        }
      }
    }
  }

  /// The two cells of the mark column `column`: the check or the radio of a row that is
  /// on, else its icon, else blanks.
  private static func mark(
    of facts: MenuRowFacts, in column: MarkColumn, isInactive: Bool, _ roles: StyleRoles,
    _ charset: Charset
  ) -> [PopoverText] {
    let glyph: String
    var endsInGap = false
    var style = roles[.accent]
    if column.checks, facts.checked == true {
      glyph =
        facts.radio == nil ? charset.checkMark : charset == .ascii ? "*" : "●"
    } else if column.icons, facts.radio == nil || !column.checks,
      let icon = facts.icon?.glyph(in: charset), !icon.isNone
    {
      glyph = icon.text
      endsInGap = icon.endsInGap
      if facts.isDanger {
        style = roles[.destructive]
      }
      if isInactive {
        style = roles[.secondary]
      }
    } else {
      return [PopoverText("  ", Style())]
    }
    if facts.isDisabled {
      style = roles[.disabled]
    }
    let mark = PopoverText(glyph, style)
    return endsInGap ? [mark] : [mark, PopoverText(" ", Style())]
  }

  private mutating func append(
    _ row: PopoverRow, facts: MenuRowFacts?, isFirst: Bool = true, trailing: Int = 1
  ) {
    lines.append(Line(row: row, facts: facts, isFirst: isFirst))
    let right = row.rightWidth
    innerWidth = max(
      innerWidth,
      Popover.gutter + row.leftWidth + (right > 0 ? 2 + right + 1 : trailing))
  }

  /// The lines in view when `scroll` shows `visible` lines of them.
  func view(at scroll: ListScroll, visible: Int) -> Range<Int> {
    let offset = scroll.clamped(count: lines.count, visible: visible).offset
    return offset..<min(offset + visible, lines.count)
  }

  /// The line the row with id `id` starts on.
  func line(of id: String?) -> Int? {
    id.flatMap { id in lines.firstIndex { $0.facts?.id == id } }
  }
}

// MARK: - Ring

/// A ring of an open menu in its layer, with the submenu beside one of its rows.
///
/// The kind that opens it keeps the cursor and takes its events: a press and a move over
/// the rows make events nothing here takes, so the graph hands them to that kind. The ring
/// keeps only where it is scrolled to. It takes the rows there are: a ring with more lines
/// scrolls, keeps the cursor in sight after a move of the cursor, and draws its thumb over
/// the right edge.
struct MenuRing: DescribedView, StatefulView, SizeAwareView, Equatable {
  struct Position: Equatable, Sendable {
    /// What the scroll last brought into view, and after which key.
    struct Sight: Equatable, Sendable {
      var row: String?
      var keyMoves: Int
    }

    var scroll = ListScroll()
    var revealed: Sight?
    /// The lines there was room for, so that a smaller window can bring the row back.
    var visible = 0
    /// The menu's own ring's: see ``MenuRing/pageSize``.
    var pageSize: MenuPageSize?
  }

  /// The name of what opened the ring: the menu's, or the row's of a submenu.
  var label: String
  /// This ring, then each submenu open from it.
  var levels: [MenuLevel]
  var isDense: Bool
  var marks: MenuMarksLook
  /// Shared by a menu with its submenus; `nil` on the menu's own ring, which keeps it.
  var pageSize: MenuPageSize?

  var viewState = Position()
  var laidOut: LaidOutGeometry?

  private var level: MenuLevel {
    levels[0]
  }

  var bodyReadsLaidOutSize: Bool {
    true
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "menuPopover", label: label)
  }

  var pointerInterest: PointerInterest {
    [.motion, .presses, .wheel]
  }

  /// A submenu's ring hands the ring it opened from what it declines, which is the menu's.
  var handsDownDeclinedEvents: Bool { true }

  /// The page keys, while the ring the cursor is in scrolls. The menu's own ring declares
  /// them for a submenu too: a companion layer is offered the arrows, Enter, Tab and
  /// Escape alone.
  var declaredKeys: [KeyDeclaration] {
    guard pageSize == nil else {
      return []
    }
    let rows =
      level.isCursorInSubmenu
      ? viewState.pageSize?.rows.load(ordering: .relaxed) ?? 0
      : visibleLines.map { page(of: sheet(charset: .unicode), viewState.scroll, $0) } ?? 0
    guard rows > 0 else {
      return []
    }
    return [
      KeyDeclaration(KeyPattern(.pageUp), label: "page", event: MenuEvent.page(-rows)),
      KeyDeclaration(KeyPattern(.pageDown), label: "page", event: MenuEvent.page(rows)),
    ]
  }

  var body: some View {
    let submenu = levels.count > 1 ? Array(levels.dropFirst()) : nil
    let parent =
      level.items.lazy.compactMap { item -> MenuRowFacts? in
        guard case .row(let facts) = item.shape, facts.id == level.cursor else {
          return nil
        }
        return facts
      }.first
    let pageSize = pageSize ?? viewState.pageSize
    MenuRingCells(level: level, isDense: isDense, marks: marks, scroll: viewState.scroll)
      .layer(
        isOpen: submenu != nil, policy: .companion,
        placement: .alongsideOwner(
          id: parent?.id ?? "", clearance: 1, raised: 1, inset: 1),
        closeEvent: { reason in
          switch reason {
          case .escape: MenuEvent.escape
          case .anchorHidden: MenuEvent.lost
          case .outsidePress, .press: OwnedMenuEvent.consume.described
          }
        },
        content: {
          if let submenu {
            AnyView(
              Self(
                label: parent?.label ?? "", levels: submenu, isDense: isDense,
                marks: marks,
                pageSize: pageSize))
          }
        })
  }

  /// The lines the ring had room for at its last layout.
  private var visibleLines: Int? {
    laidOut.map { max($0.size.rows - 2, 0) }
  }

  private func sheet(charset: Charset) -> MenuSheet {
    MenuSheet(
      level, isDense: isDense, marks: marks, roles: StyleRoles(), charset: charset)
  }

  /// The rows a page of this ring moves, the enabled rows wholly in view and at least one;
  /// `0` while the ring does not scroll or the cursor is not in it.
  private func page(of sheet: MenuSheet, _ scroll: ListScroll, _ visible: Int) -> Int {
    let lines = sheet.lines
    guard level.cursor != nil, !level.isCursorInSubmenu, lines.count > visible else {
      return 0
    }
    let view = sheet.view(at: scroll, visible: visible)
    let rows = view.count { index in
      guard lines[index].isFirst, let facts = lines[index].facts, !facts.isDisabled else {
        return false
      }
      return index + 1 == lines.count || lines[index + 1].isFirst
        || view.contains(index + 1)
    }
    return max(rows, 1)
  }

  func reconcile(_ state: inout Position, isFocused: Bool) {
    if pageSize == nil, state.pageSize == nil, level.isCursorInSubmenu {
      state.pageSize = MenuPageSize()
    }
    guard let visible = visibleLines else {
      return
    }
    let sheet = sheet(charset: .unicode)
    let count = sheet.lines.count
    let sight = Position.Sight(row: level.cursor, keyMoves: level.keyMoves)
    let hasShrunk = visible < state.visible
    state.visible = visible
    if state.revealed != sight || hasShrunk, let first = sheet.line(of: level.cursor) {
      state.revealed = sight
      // The last line of the row first, so a ring too short for both keeps the first.
      let last = sheet.lines.lastIndex { $0.facts?.id == level.cursor } ?? first
      state.scroll = state.scroll
        .revealing(last, count: count, visible: visible)
        .revealing(first, count: count, visible: visible)
    } else {
      state.scroll = state.scroll.clamped(count: count, visible: visible)
    }
    if let pageSize, level.cursor != nil, !level.isCursorInSubmenu {
      pageSize.rows.store(page(of: sheet, state.scroll, visible), ordering: .relaxed)
    }
  }

  func receive(
    _ event: DescribedEvent, state: inout Position
  ) -> EventDisposition {
    guard event.name == "scroll", case .integer(let rows)? = event.value,
      let visible = visibleLines
    else {
      return .ignored
    }
    state.scroll = state.scroll.scrolled(
      by: rows, count: sheet(charset: .unicode).lines.count, visible: visible)
    return .handled
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  func activates(by event: DescribedEvent) -> Bool {
    event.name == "select"
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.isInside else {
      return nil
    }
    let sheet = sheet(charset: pointer.charset)
    let visible = max(pointer.size.rows - 2, 0)
    let offset =
      viewState.scroll.clamped(count: sheet.lines.count, visible: visible).offset
    let row = pointer.position.row - 1
    let index = offset + row
    let facts =
      (1..<pointer.size.columns - 1).contains(pointer.position.column)
        && (0..<visible).contains(row) && sheet.lines.indices.contains(index)
      ? sheet.lines[index].facts : nil
    let target = facts.flatMap { $0.isDisabled ? nil : $0.id }
    switch pointer.kind {
    case .move:
      return target.map { OwnedMenuEvent.point($0).described }
    case .press(.left):
      return (target.map(OwnedMenuEvent.select) ?? .consume).described
    case .scroll(let direction):
      let rows = direction == .down ? ListScroll.wheelRows : -ListScroll.wheelRows
      return direction == .down || direction == .up ? MenuEvent.scroll(rows) : nil
    default:
      return nil
    }
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2 else {
      return []
    }
    let sheet = sheet(charset: charset)
    let lines = sheet.lines
    let view = sheet.view(at: viewState.scroll, visible: max(size.rows - 2, 0))
    // One part a row, over the lines of it in view.
    return view.compactMap { index in
      guard index == view.lowerBound || lines[index].isFirst,
        let facts = lines[index].facts
      else {
        return nil
      }
      var end = index + 1
      while view.contains(end), !lines[end].isFirst {
        end += 1
      }
      return DescribedPart(
        role: "menuRow", label: facts.label,
        rect: Rect(
          column: 1, row: index - view.lowerBound + 1, columns: size.columns - 2,
          rows: end - index),
        props: ["id": .string(facts.id), "disabled": .bool(facts.isDisabled)])
    }
  }
}

/// The cells of a menu's ring and of the lines in view.
private struct MenuRingCells: Equatable, LeafView {
  typealias Body = Never

  let level: MenuLevel
  let isDense: Bool
  let marks: MenuMarksLook
  let scroll: ListScroll

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let sheet = sheet(environment)
    let width = sheet.innerWidth + 2
    let height = sheet.lines.count + 2
    return TerminalSize(
      columns: min(width, proposal.width ?? width),
      rows: min(height, proposal.height ?? height))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let lines = sheet(environment).lines
    let visible = max(size.rows - 2, 0)
    let offset = scroll.clamped(count: lines.count, visible: visible).offset
    let shown = lines[offset..<min(offset + visible, lines.count)].map(\.row)
    let ring = Popover(rows: shown, innerWidth: max(size.columns - 2, 0))
    var canvas = CellCanvas(columns: ring.width, rows: ring.height)
    let roles = environment.styleRoles
    ring.draw(
      in: &canvas, column: 0, row: 0, roles: roles, charset: environment.charset)
    if lines.count > visible {
      let thumb = ScrollThumb(
        track: visible, content: lines.count, viewport: visible, offset: offset)
      for row in thumb.start..<thumb.start + thumb.length {
        canvas.put(
          environment.charset == .ascii ? "#" : "█", column: ring.width - 1, row: row + 1,
          style: roles[.accent])
      }
    }
    canvas.render(in: &region, base: environment.defaultStyle)
  }

  private func sheet(_ environment: EnvironmentValues) -> MenuSheet {
    MenuSheet(
      level, isDense: isDense, marks: marks, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
