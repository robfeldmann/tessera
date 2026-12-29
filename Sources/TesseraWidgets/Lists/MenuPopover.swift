import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a menu's rows are drawn from, which gives its ring for a width and a look.
enum MenuRows: Equatable, Sendable {
  /// The folded crumbs of a breadcrumb, by their place in the trail.
  case breadcrumb(BreadcrumbModel, folded: Range<Int>, state: BreadcrumbState)
  /// A menu of a menu bar, with the place of the item the cursor is on.
  case menuBar(MenuBarMenu, cursor: Int?)
  /// The menu of an entry of a tab bar, or its `More`, with the id of the row the cursor is
  /// on.
  case owned([OwnedMenuRow], cursor: String?)

  /// The ring, no wider than `limit` cells, its texts cut to fit.
  func popover(limit: Int?, roles: StyleRoles, charset: Charset, wording: Wording)
    -> Popover
  {
    switch self {
    case .breadcrumb(let model, let folded, let state):
      BreadcrumbPlan.ring(
        model: model, folded: folded, state: state, limit: limit, roles: roles,
        charset: charset)
    case .menuBar(let menu, let cursor):
      MenuBarPlan.ring(
        of: menu, cursor: cursor, limit: limit, roles: roles, charset: charset,
        wording: wording)
    case .owned(let rows, let cursor):
      Popover.ownedMenu(
        rows, cursor: cursor, limit: limit, roles: roles, charset: charset)
    }
  }
}

/// What one line of a menu's ring is to the pointer and to a reader of the screen.
struct MenuLine: Equatable, Sendable {
  /// A line that is no row.
  static var blank: Self {
    Self()
  }

  /// The row's label; `nil` for a line that is no row, such as a separator.
  var label: String?
  /// What the kind says of the row: see ``DescribedPart/props``.
  var props: [String: DescriptionValue] = [:]
  /// What the pointer's arrival on the line asks for.
  var point: DescribedEvent?
  /// What a press on the line chooses; `nil` for a line that cannot be chosen.
  var select: DescribedEvent?
}

/// The menu a menu bar, a tab bar or a breadcrumb opens in its layer: the ring of rows.
///
/// The kind that opens it keeps the cursor and takes its events: a press and a move over
/// the rows make events that nothing here takes, so the graph hands them to that kind.
struct MenuPopover: DescribedView, Equatable {
  /// The side of the ring that the rows of the opener's bar lie on, which the menu leaves
  /// undrawn between itself and the title it opens from.
  enum Gap: Equatable, Sendable {
    case above(Int)
    case below(Int)

    /// The undrawn rows over the ring.
    var rowsOver: Int {
      if case .above(let rows) = self {
        return rows
      }
      return 0
    }

    var rows: Int {
      switch self {
      case .above(let rows), .below(let rows): rows
      }
    }
  }

  /// The role of the parts its rows are, such as `menuRow`.
  var role: String
  /// The name of what opened it.
  var label: String
  var rows: MenuRows
  var lines: [MenuLine]
  var gap = Gap.above(0)
  /// What a press on the undrawn rows asks for: they are part of the opener's bar, where a
  /// press closes the menu.
  var dismiss: DescribedEvent?

  var viewDescription: ViewDescription {
    ViewDescription(role: "menuPopover", label: label)
  }

  var pointerInterest: PointerInterest {
    [.motion, .presses]
  }

  var body: some View {
    MenuPopoverCells(rows: rows, gap: gap)
  }

  func activates(by event: DescribedEvent) -> Bool {
    event.name == "select"
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let row = pointer.position.row - gap.rowsOver
    let height = pointer.size.rows - gap.rows
    guard pointer.isInside else {
      return nil
    }
    guard (0..<height).contains(row) else {
      return pointer.kind == .press(.left) ? dismiss : nil
    }
    let line =
      (1..<pointer.size.columns - 1).contains(pointer.position.column)
        && lines.indices.contains(row - 1) ? lines[row - 1] : nil
    switch pointer.kind {
    case .move:
      return line?.point
    case .press(.left):
      return line?.select ?? DescribedEvent(name: "consume")
    default:
      return nil
    }
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    lines.indices.compactMap { index in
      let row = gap.rowsOver + 1 + index
      guard let label = lines[index].label, size.columns > 2 else {
        return nil
      }
      return DescribedPart(
        role: role, label: label,
        rect: Rect(column: 1, row: row, columns: size.columns - 2, rows: 1),
        props: lines[index].props)
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// The cells of a menu's ring, and nothing on the rows of its gap.
private struct MenuPopoverCells: Equatable, LeafView {
  typealias Body = Never

  let rows: MenuRows
  let gap: MenuPopover.Gap

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let ring = ring(proposal.width, environment)
    return TerminalSize(columns: ring.width, rows: ring.height + gap.rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let ring = ring(region.bounds.size.columns, environment)
    var canvas = CellCanvas(columns: ring.width, rows: ring.height + gap.rows)
    ring.draw(
      in: &canvas, column: 0, row: gap.rowsOver, roles: environment.styleRoles,
      charset: environment.charset)
    canvas.render(in: &region, base: environment.defaultStyle)
  }

  private func ring(_ limit: Int?, _ environment: EnvironmentValues) -> Popover {
    rows.popover(
      limit: limit, roles: environment.styleRoles, charset: environment.charset,
      wording: environment.wording)
  }
}
