import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - Levels

/// One ring of an open menu: the rows of the menu or of a submenu, and the row lit in it.
struct MenuLevel: Equatable, Sendable {
  /// The entries of this ring.
  var items: [MenuEntry]
  /// The id of the lit row, `nil` when no row is.
  var cursor: String?
  /// Whether the cursor has gone into the lit row's submenu, so the row is drawn as the
  /// current row of a part without focus.
  var isCursorInSubmenu = false
  /// ``MenuState/keyMoves``: a ring brings its lit row into sight when this changes.
  var keyMoves = 0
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

  /// The keys of the rows of `items` while their menu, named `menu` in a bar, is closed,
  /// but for those in `taken` and those of rows for which `runs` is false. Each asks for its
  /// row's act as a surface that draws the menu itself does, so the row runs and nothing
  /// shows. A legend lists only those of rows with a ``MenuRowLegend``.
  static func closedKeys(
    of items: [MenuEntry], menu: String? = nil, after taken: [KeyPattern],
    where runs: (MenuRowFacts) -> Bool
  ) -> [KeyDeclaration] {
    var seen = taken
    return MenuState.runnableRows(under: items).compactMap { facts in
      guard let key = KeyPattern(chord: facts.keys), !seen.contains(key), runs(facts)
      else {
        return nil
      }
      seen.append(key)
      var fields = ["act": DescriptionValue.string(facts.id)]
      fields["item"] = menu.map(DescriptionValue.string)
      var declaration = KeyDeclaration(
        key, label: facts.label,
        event: DescribedEvent(name: "action", value: .record(fields)))
      declaration.list(as: facts.legend)
      declaration.actsOnce = true
      return declaration
    }
  }
}

// MARK: - Lines

/// The lines inside a menu's ring, and the row each one belongs to.
struct MenuSheet: Equatable {
  struct Line: Equatable, RowRingLine {
    var row: PopoverRow
    /// The row the line is of, `nil` for a header or a separator.
    var facts: MenuRowFacts?
    /// Whether the line is the first of its row.
    var isFirst = true

    var rowID: String? {
      facts?.id
    }

    var isEnabled: Bool {
      facts?.isDisabled == false
    }
  }

  private(set) var lines: [Line] = []
  /// The cells between the ring's sides that hold every line whole.
  private(set) var innerWidth = 0

  /// The lines of `level`: a row with a detail takes two, or one when `isDense`. The ring of
  /// a menu bar's menu, `isBar`, lines its keys up clear of its longest label.
  init(
    _ level: MenuLevel, isDense: Bool, isBar: Bool, roles: StyleRoles, charset: Charset,
    wording: Wording
  ) {
    let shapes = level.items.map(\.shape)
    let hasMarks = Self.hasMarks(shapes, charset: charset)
    let trailing = hasMarks ? 1 : 2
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
          ? roles[.disabled] : facts.isDestructive ? roles[.destructive] : Style()
        var row = PopoverRow(isCurrent: isCurrent, isCurrentInactive: isInactive)
        if hasMarks {
          let iconStyle =
            if facts.isDisabled {
              roles[.disabled]
            } else if isInactive {
              roles[.secondary]
            } else if isBar {
              isCurrent
                ? roles[.accent] : facts.icon.map { roles[$0.defaultRole] } ?? Style()
            } else {
              facts.isDestructive ? roles[.destructive] : roles[.accent]
            }
          row.left = Self.markCells(
            of: facts, iconStyle: iconStyle, roles: roles, charset: charset)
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
            PopoverText(
              MenuBarPlan.chord(facts.keys, charset: charset, wording: wording), secondary
            )
          ]
        }
        if !facts.items.isEmpty {
          row.right.append(PopoverText(charset == .ascii ? ">" : "▸", secondary))
        }
        append(row, facts: facts, trailing: trailing)
        if !isDense, let detail {
          var second = PopoverRow(isCurrent: isCurrent, isCurrentInactive: isInactive)
          if hasMarks {
            second.left = [PopoverText("  ", Style())]
          }
          second.left.append(PopoverText(detail, secondary))
          append(second, facts: facts, isFirst: false, trailing: trailing)
        }
      }
    }
    if isBar {
      innerWidth = Popover.naturalInnerWidth(of: lines.map(\.row))
    }
  }

  /// Whether a menu of `shapes` keeps the mark column: a row has a check, a radio or an
  /// icon that shows.
  static func hasMarks(_ shapes: [MenuEntryShape], charset: Charset) -> Bool {
    PopoverRow.hasIcons(shapes.lazy.map(\.icon), charset: charset)
      || shapes.contains { shape in
        guard case .row(let facts) = shape else {
          return false
        }
        return facts.checked != nil || facts.radio != nil
      }
  }

  /// The two cells of the mark column: the check or the radio of a row that is on, else
  /// its icon in `iconStyle`, else blanks. A radio row shows no icon.
  static func markCells(
    of facts: MenuRowFacts, iconStyle: Style, roles: StyleRoles, charset: Charset
  ) -> [PopoverText] {
    if facts.checked == true {
      // The column has one cell for a mark, so an ASCII radio mark drops its brackets.
      let glyph =
        facts.radio == nil
        ? charset.checkMark
        : (charset == .ascii ? GlyphMark.selectionMember : .radioOn).glyph(in: charset)
          .text
      return [
        PopoverText(glyph, facts.isDisabled ? roles[.disabled] : roles[.accent]),
        PopoverText(" ", Style()),
      ]
    }
    return PopoverRow.iconCells(
      facts.radio == nil ? facts.icon : nil, charset: charset
    ) { _ in iconStyle }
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
}

// MARK: - Ring

/// A ring of an open menu in its layer, with the submenu beside one of its rows.
///
/// The kind that opens it keeps the cursor and takes its events: a press and a move over
/// the rows make events nothing here takes, so the graph hands them to that kind. The ring
/// keeps only where it is scrolled to. It takes the rows there are: a ring with more lines
/// scrolls, keeps the cursor in sight after a move of the cursor, and draws its thumb over
/// the right edge.
struct MenuRing: DescribedView, StyledView, StatefulView, SizeAwareView, Equatable {
  /// The name of what opened the ring: the menu's, or the row's of a submenu.
  var label: String
  /// This ring, then each submenu open from it.
  var levels: [MenuLevel]
  var isDense: Bool
  /// Whether the ring is of a menu bar's menu.
  var isBar = false
  /// The rows of the menu bar left undrawn between its title and the ring.
  var gap = MenuPopover.Gap.above(0)
  /// What a press on those rows asks for.
  var dismiss: DescribedEvent?

  /// The words of the environment the view sits in.
  var wording = Wording()
  var viewState = RowRing.Position()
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

  /// The page keys, while this ring scrolls and the cursor is in it.
  var declaredKeys: [KeyDeclaration] {
    guard level.cursor != nil, !level.isCursorInSubmenu, let visible = visibleLines
    else {
      return []
    }
    return RowRing.pageKeys(
      RowRing.page(
        sheet(charset: .unicode).lines, at: viewState.scroll, visible: visible),
      wording: wording)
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
    MenuRingCells(
      level: level, isDense: isDense, isBar: isBar, gap: gap, scroll: viewState.scroll
    )
    .layer(
      isOpen: submenu != nil, policy: .companion,
      placement: .alongsideOwner(
        id: parent?.id ?? "", clearance: 1, raised: 1, inset: 1),
      closeEvent: { reason in
        switch reason {
        case .escape: MenuEvent.escape
        case .anchorHidden, .replaced: MenuEvent.lost
        case .outsidePress, .press: OwnedMenuEvent.consume.described
        }
      },
      content: {
        if let submenu {
          AnyView(
            Self(
              label: parent?.label ?? "", levels: submenu, isDense: isDense,
              isBar: isBar))
        }
      })
  }

  /// The lines the ring had room for at its last layout.
  private var visibleLines: Int? {
    laidOut.map { max($0.size.rows - gap.rows - 2, 0) }
  }

  private func sheet(charset: Charset) -> MenuSheet {
    MenuSheet(
      level, isDense: isDense, isBar: isBar, roles: StyleRoles(), charset: charset,
      wording: wording)
  }

  mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  func reconcile(_ state: inout RowRing.Position, isFocused: Bool) {
    guard let visible = visibleLines else {
      return
    }
    state.reconcile(
      sheet(charset: .unicode).lines, cursor: level.cursor, keyMoves: level.keyMoves,
      visible: visible)
  }

  func receive(
    _ event: DescribedEvent, state: inout RowRing.Position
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
    var pointer = pointer
    pointer.position = TerminalPosition(
      column: pointer.position.column, row: pointer.position.row - gap.rowsOver)
    pointer.size = TerminalSize(
      columns: pointer.size.columns, rows: pointer.size.rows - gap.rows)
    guard (0..<pointer.size.rows).contains(pointer.position.row) else {
      return pointer.kind == .press(.left) ? dismiss : nil
    }
    return RowRing.describedEvent(
      for: pointer, sheet(charset: pointer.charset).lines, at: viewState.scroll)
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2 else {
      return []
    }
    let lines = sheet(charset: charset).lines
    let view = RowRing.view(
      of: lines.count, at: viewState.scroll, visible: max(size.rows - gap.rows - 2, 0))
    return RowRing.rows(lines, in: view).compactMap { range in
      guard let facts = lines[range.lowerBound].facts else {
        return nil
      }
      return DescribedPart(
        role: "menuRow", label: facts.name ?? facts.label,
        rect: Rect(
          column: 1, row: gap.rowsOver + range.lowerBound - view.lowerBound + 1,
          columns: size.columns - 2, rows: range.count),
        props: ["id": .string(facts.id), "disabled": .bool(facts.isDisabled)])
    }
  }
}

/// The cells of a menu's ring and of the lines in view.
private struct MenuRingCells: Equatable, LeafView {
  typealias Body = Never

  let level: MenuLevel
  let isDense: Bool
  let isBar: Bool
  let gap: MenuPopover.Gap
  let scroll: ListScroll

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let sheet = sheet(environment)
    let width = sheet.innerWidth + 2
    let height = sheet.lines.count + 2 + gap.rows
    return TerminalSize(
      columns: min(width, proposal.width ?? width),
      rows: min(height, proposal.height ?? height))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let lines = sheet(environment).lines
    let visible = max(size.rows - gap.rows - 2, 0)
    let view = RowRing.view(of: lines.count, at: scroll, visible: visible)
    let shown = lines[view].map(\.row)
    let ring = Popover(rows: shown, innerWidth: max(size.columns - 2, 0))
    var canvas = CellCanvas(columns: ring.width, rows: ring.height + gap.rows)
    let roles = environment.styleRoles
    ring.draw(
      in: &canvas, column: 0, row: gap.rowsOver, roles: roles,
      charset: environment.charset)
    RowRing.drawThumb(
      in: &canvas, column: ring.width - 1, row: gap.rowsOver + 1, count: lines.count,
      visible: visible,
      offset: view.lowerBound, style: roles[.accent], charset: environment.charset)
    canvas.render(in: &region, base: environment.defaultStyle)
  }

  private func sheet(_ environment: EnvironmentValues) -> MenuSheet {
    MenuSheet(
      level, isDense: isDense, isBar: isBar, roles: environment.styleRoles,
      charset: environment.charset, wording: environment.wording)
  }
}
