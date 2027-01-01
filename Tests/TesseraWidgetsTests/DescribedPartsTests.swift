import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Each part of `view` as `role label column,row WxH`, then the cell the harness presses for
/// it (`@-` when no cell is its own) and the event the view sends for a press there, or `-`
/// when it sends none.
///
/// A part a tool addresses is where its kind takes a press, so a part that moved off the
/// cells its kind reacts to shows here as a missing event, and a part that holds another
/// target shows the other target's event.
private func parts<View: DescribedView>(
  of view: View, in size: TerminalSize, charset: Charset = .unicode
) -> String {
  view.describedParts(in: size, charset: charset).map { part in
    let event = part.pressCell.flatMap { cell in
      view.describedEvent(
        for: PointerEvent(
          kind: .press(.left), position: cell, size: size, charset: charset)
      ).map { event in
        event.value.map { "\(event.name) \(text(of: $0))" } ?? event.name
      }
    }
    let rect = part.rect
    let cell = part.pressCell.map { "\($0.column),\($0.row)" } ?? "-"
    return "\(part.role) \(part.label) \(rect.origin.column),\(rect.origin.row) "
      + "\(rect.size.columns)x\(rect.size.rows) @\(cell) -> "
      + (event ?? "-")
  }.joined(separator: "\n")
}

/// `value` as one line, a record's fields in name order so the line does not depend on the
/// order a dictionary hands them out.
private func text(of value: DescriptionValue) -> String {
  switch value {
  case .record(let fields):
    "{"
      + fields.sorted { $0.key < $1.key }.map { "\($0.key): \(text(of: $0.value))" }
      .joined(separator: ", ") + "}"
  case .list(let values): "[" + values.map(text(of:)).joined(separator: ", ") + "]"
  case .string(let string): "\"\(string)\""
  case .name(let name): name
  case .bool(let flag): "\(flag)"
  default: "\(value)"
  }
}

/// The parts of `view` at each of `widths`, one block per width.
private func parts<View: DescribedView>(
  of view: View, widths: [Int], rows: Int, charset: Charset = .unicode
) -> String {
  widths.map { width in
    "\(width) columns\n"
      + parts(of: view, in: TerminalSize(columns: width, rows: rows), charset: charset)
  }.joined(separator: "\n")
}

@MainActor
@Suite
struct DescribedPartsTests {
  @Test
  func `a tab and More are parts, and a press on More opens what it holds`() {
    let strip = tabBarControl(
      [TabBarItem("Files", value: "files"), TabBarItem("Commits", value: "commits")],
      selection: "files", keys: .brackets)
    assertInlineSnapshot(of: parts(of: strip, widths: [40, 14], rows: 2), as: .lines) {
      """
      40 columns
      tab Files 0,0 7x1 @3,0 -> select "files"
      tab Commits 7,0 9x1 @11,0 -> select "commits"
      14 columns
      tab Files 0,0 4x1 @2,0 -> select "files"
      tab More 4,0 10x1 @9,0 -> more {open: true, rows: ["commits"]}
      """
    }
  }

  @Test
  func `a menu title and the rows of the open menu are parts`() {
    let edit = [
      MenuItem(act: "undo", label: "Undo").keyboardShortcut("cmd", "z"),
      MenuItem(act: "paste", label: "Paste").disabled(reason: "Clipboard is empty"),
      MenuItem(act: "find", label: "Find").submenu([MenuItem(act: "next", label: "Next")]
      ),
    ]
    let bar = MenuBar([
      MenuBarMenu(
        "File", id: "file",
        items: [
          MenuItem(act: "new", label: "New"), .separator,
          MenuItem(act: "open", label: "Open…"),
        ]),
      MenuBarMenu("Edit", id: "edit", items: edit),
    ])
    .open("edit").settled.holding(\.menuBarStyle, .strip)
    assertInlineSnapshot(of: parts(of: bar, widths: [40, 16], rows: 8), as: .lines) {
      """
      40 columns
      menuTitle File 0,0 6x1 @3,0 -> toggle {key: "file", open: true}
      menuTitle Edit 6,0 6x1 @9,0 -> toggle {key: "edit", open: false}
      16 columns
      menuTitle File 0,0 6x1 @3,0 -> toggle {key: "file", open: true}
      menuTitle Edit 6,0 6x1 @9,0 -> toggle {key: "edit", open: false}
      """
    }
    // The rows are the parts of the menu in its layer, whose cells are its own.
    let entries = MenuItemRows(edit).entries
    let menu = MenuRing(
      label: "Edit", levels: MenuState().levels(of: entries), isDense: false,
      isBar: true, gap: .above(1), dismiss: OwnedMenuEvent.consume.described)
    assertInlineSnapshot(of: parts(of: menu, widths: [14], rows: 7), as: .lines) {
      """
      14 columns
      menuRow Undo 1,2 12x1 @7,2 -> select "undo"
      menuRow Paste 1,3 12x2 @7,4 -> consume
      menuRow Find 1,5 12x1 @7,5 -> select "find"
      """
    }
  }

  @Test
  func `the previous arrow of the first page takes no press, and the next one does`() {
    let pagination = PaginationControl(page: 1, total: 312, size: 12, label: "rows")
    assertInlineSnapshot(
      of: parts(of: pagination, widths: [40, 24], rows: 1), as: .lines
    ) {
      """
      40 columns
      pagerArrow previous 37,0 1x1 @37,0 -> -
      pagerArrow next 39,0 1x1 @39,0 -> change integer(2)
      24 columns
      pagerArrow previous 21,0 1x1 @21,0 -> -
      pagerArrow next 23,0 1x1 @23,0 -> change integer(2)
      """
    }
  }

  @Test
  func
    `a page slot is a part labelled with its page, and a press on it changes the page`()
  {
    let pagination = PaginationControl(page: 3, total: 312, size: 12, label: "rows")
      .holding(
        \.paginationStyle, .pages)
    assertInlineSnapshot(
      of: parts(of: pagination, widths: [40, 30], rows: 1), as: .lines
    ) {
      """
      40 columns
      pagerArrow previous 0,0 1x1 @0,0 -> change integer(2)
      pageSlot 1 2,0 4x1 @4,0 -> change integer(1)
      pageSlot 2 6,0 4x1 @8,0 -> change integer(2)
      pageSlot 3 10,0 4x1 @12,0 -> -
      pageSlot 4 14,0 4x1 @16,0 -> change integer(4)
      pageSlot 5 18,0 4x1 @20,0 -> change integer(5)
      pageSlot 26 26,0 4x1 @28,0 -> change integer(26)
      pagerArrow next 31,0 1x1 @31,0 -> change integer(4)
      30 columns
      pagerArrow previous 0,0 1x1 @0,0 -> change integer(2)
      pageSlot 1 2,0 4x1 @4,0 -> change integer(1)
      pageSlot 2 6,0 4x1 @8,0 -> change integer(2)
      pageSlot 3 10,0 4x1 @12,0 -> -
      pageSlot 4 14,0 4x1 @16,0 -> change integer(4)
      pageSlot 5 18,0 4x1 @20,0 -> change integer(5)
      pageSlot 26 26,0 4x1 @28,0 -> change integer(26)
      pagerArrow next 31,0 1x1 @31,0 -> change integer(4)
      """
    }
  }

  @Test
  func `the chip of a more pagination is a part, and while loading it is the chip drawn`()
  {
    let pagination = PaginationControl(page: 1, total: 312, size: 50, label: "commits")
      .more()
    assertInlineSnapshot(
      of: parts(of: pagination, widths: [80, 40], rows: 2), as: .lines
    ) {
      """
      80 columns
      moreChip Show 50 more commits 22,1 24x1 @34,1 -> action "more"
      40 columns
      moreChip Show 50 more commits 2,1 24x1 @14,1 -> action "more"
      """
    }
    assertInlineSnapshot(
      of: parts(of: pagination.loading(), widths: [80, 40], rows: 2), as: .lines
    ) {
      """
      80 columns
      moreChip Loading… 28,1 12x1 @34,1 -> -
      40 columns
      moreChip Loading… 8,1 12x1 @14,1 -> -
      """
    }
    assertInlineSnapshot(
      of: parts(of: pagination.loading(), widths: [80, 40], rows: 2, charset: .ascii),
      as: .lines
    ) {
      """
      80 columns
      moreChip Loading... 27,1 14x1 @34,1 -> -
      40 columns
      moreChip Loading... 7,1 14x1 @14,1 -> -
      """
    }
  }

  @Test
  func `a crumb and the fold chip of a chevron trail are parts`() {
    let bar = BreadcrumbControl(
      Breadcrumb([
        BreadcrumbItem("vale", id: "vale"), BreadcrumbItem("infra", id: "infra"),
        BreadcrumbItem("k8s", id: "k8s"), BreadcrumbItem("prod-eu", id: "prod-eu"),
      ]).identified()
    )
    .max(3).holding(\.breadcrumbStyle, .chevron)
    assertInlineSnapshot(of: parts(of: bar, widths: [40, 30], rows: 4), as: .lines) {
      """
      40 columns
      crumb vale 0,0 4x1 @2,0 -> select {string: "vale"}
      foldChip 1 folded 7,0 3x1 @8,0 -> toggle {folded: [{string: "infra"}], open: true}
      crumb k8s 13,0 3x1 @14,0 -> select {string: "k8s"}
      crumb prod-eu 19,0 7x1 @22,0 -> consume
      30 columns
      crumb vale 0,0 4x1 @2,0 -> select {string: "vale"}
      foldChip 1 folded 7,0 3x1 @8,0 -> toggle {folded: [{string: "infra"}], open: true}
      crumb k8s 13,0 3x1 @14,0 -> select {string: "k8s"}
      crumb prod-eu 19,0 7x1 @22,0 -> consume
      """
    }
  }

  @Test
  func `an entry and the rows of the open group are parts`() throws {
    let nav = tabBarControl(
      [
        TabBarItem("Overview", value: "overview"),
        TabBarItem("Deploys", value: "deploys")
          .menu([
            TabBarMenuItem("Production", value: "production"),
            TabBarMenuItem("History", value: "history"),
          ]),
      ], selection: "overview", open: "deploys")
    assertInlineSnapshot(of: parts(of: nav, widths: [60, 24], rows: 8), as: .lines) {
      """
      60 columns
      tab Overview 0,0 10x1 @5,0 -> select "overview"
      tab Deploys 10,0 11x1 @15,0 -> toggle {key: "deploys", open: false}
      24 columns
      tab Overview 0,0 10x1 @5,0 -> select "overview"
      tab Deploys 10,0 11x1 @15,0 -> toggle {key: "deploys", open: false}
      """
    }
    let group = try #require(nav.contents.menu.openGroup(nav.viewState.menu))
    let menu = nav.popover(of: group, dismiss: OwnedMenuEvent.consume.described)
    assertInlineSnapshot(of: parts(of: menu, widths: [15], rows: 5), as: .lines) {
      """
      15 columns
      tabMenuItem Production 1,1 13x1 @7,1 -> select "production"
      tabMenuItem History 1,2 13x1 @7,2 -> select "history"
      """
    }
  }

  @Test
  func
    `a tree row is pressed on its label, so a narrow tree moves the cursor and does not fold`()
  {
    let nodes = [
      TreeNode(
        "src", id: "src",
        children: [
          TreeNode(
            "kinds", id: "src/kinds",
            children: [TreeNode("tree.swift", id: "src/kinds/tree.swift")]
          ).open()
        ]
      )
      .open(),
      TreeNode("Cargo.toml", id: "Cargo.toml"),
    ]
    var tree = TreeControl(nodes)
    tree.viewState = tree.viewState.reconciled(with: nodes)
    assertInlineSnapshot(of: parts(of: tree, widths: [40, 10, 6], rows: 6), as: .lines) {
      """
      40 columns
      treeRow src 0,0 40x1 @4,0 -> cursor "src"
      treeFold src 2,0 2x1 @2,0 -> toggle {collapsed: true, key: "src"}
      treeRow kinds 0,1 40x1 @6,1 -> cursor "src/kinds"
      treeFold kinds 4,1 2x1 @4,1 -> toggle {collapsed: true, key: "src/kinds"}
      treeRow tree.swift 0,2 40x1 @8,2 -> cursor "src/kinds/tree.swift"
      treeRow Cargo.toml 0,3 40x1 @4,3 -> cursor "Cargo.toml"
      10 columns
      treeRow src 0,0 10x1 @4,0 -> cursor "src"
      treeFold src 2,0 2x1 @2,0 -> toggle {collapsed: true, key: "src"}
      treeRow kinds 0,1 10x1 @6,1 -> cursor "src/kinds"
      treeFold kinds 4,1 2x1 @4,1 -> toggle {collapsed: true, key: "src/kinds"}
      treeRow tree.swift 0,2 10x1 @8,2 -> cursor "src/kinds/tree.swift"
      treeRow Cargo.toml 0,3 10x1 @4,3 -> cursor "Cargo.toml"
      6 columns
      treeRow src 0,0 6x1 @4,0 -> cursor "src"
      treeFold src 2,0 2x1 @2,0 -> toggle {collapsed: true, key: "src"}
      treeRow kinds 0,1 6x1 @0,1 -> cursor "src/kinds"
      treeFold kinds 4,1 2x1 @4,1 -> toggle {collapsed: true, key: "src/kinds"}
      treeRow tree.swift 0,2 6x1 @0,2 -> cursor "src/kinds/tree.swift"
      treeRow Cargo.toml 0,3 6x1 @4,3 -> cursor "Cargo.toml"
      """
    }
  }

  @Test
  func `a table row is pressed where no button takes the press, at any width`() {
    var table = TableControl(
      columns: [
        TableControlColumn("name", head: "Service", grow: 1),
        TableControlColumn("act", head: "Act"),
        TableControlColumn("note", head: "Note", grow: 1),
      ],
      rows: [
        TableControlRow(
          "api",
          cells: [
            "name": "api",
            "act": .button(TableControlButton("Restart now", action: "restart")),
            "note": "ok",
          ])
      ]
    )
    .selectable()
    table.viewState = table.viewState.reconciled(with: table)
    assertInlineSnapshot(of: parts(of: table, widths: [40, 30, 22], rows: 4), as: .lines)
    {
      """
      40 columns
      headerCell Service 2,0 12x1 @8,0 -> -
      headerCell Act 16,0 13x1 @22,0 -> -
      headerCell Note 31,0 9x1 @35,0 -> -
      tableRow api 0,2 40x1 @15,2 -> select "api"
      30 columns
      headerCell Service 2,0 7x1 @5,0 -> -
      headerCell Act 11,0 13x1 @17,0 -> -
      headerCell Note 26,0 4x1 @28,0 -> -
      tableRow api 0,2 30x1 @10,2 -> select "api"
      22 columns
      headerCell Service 2,0 20x1 @12,0 -> -
      tableRow api 0,2 22x1 @11,2 -> select "api"
      """
    }
  }

  @Test
  func `a table row whose cells are all buttons has no cell of its own to press`() {
    let table = TableControl(
      columns: [TableControlColumn("act", head: "Act", grow: 1)],
      rows: [
        TableControlRow(
          "api",
          cells: ["act": .button(TableControlButton("Restart now", action: "restart"))])
      ]
    )
    let expected = """
      10 columns
      headerCell Act 0,0 10x1 @5,0 -> -
      tableRow api 0,2 10x1 @- -> -
      13 columns
      headerCell Act 0,0 13x1 @6,0 -> -
      tableRow api 0,2 13x1 @- -> -
      14 columns
      headerCell Act 0,0 14x1 @7,0 -> -
      tableRow api 0,2 14x1 @13,2 -> -
      """
    for charset in [Charset.unicode, .ascii] {
      #expect(
        parts(of: table, widths: [10, 13, 14], rows: 4, charset: charset) == expected)
    }
  }

  @Test
  func `the rows of a table are found from one scan of its targets`() {
    var scans = 0
    struct Counted: Sequence {
      let hits: [TableHit]
      let count: () -> Void
      func makeIterator() -> IndexingIterator<[TableHit]> {
        count()
        return hits.makeIterator()
      }
    }
    for rows in [3, 300] {
      scans = 0
      let lines = (0..<rows).map {
        TableRowLine(row: $0, id: "r\($0)", isDisabled: false)
      }
      let hits = (0..<rows).map {
        TableHit(row: $0, columns: 2..<5, target: .button(row: "r\($0)", column: "act"))
      }
      let parts = TableControl.rowParts(
        lines: lines, hits: Counted(hits: hits) { scans += 1 }, width: 10)
      #expect(parts.count == rows)
      #expect(scans == 1)
      #expect(parts.last?.pressCell == TerminalPosition(column: 5, row: rows - 1))
    }
  }

  @Test
  func `a table head, its rows, and a disabled row are parts`() {
    var table = TableControl(
      columns: [
        TableControlColumn("name", head: "Service", grow: 1),
        TableControlColumn("state", head: "State", sortable: true),
      ],
      rows: [
        TableControlRow("api", cells: ["name": "api", "state": "live"]),
        TableControlRow("old", cells: ["name": "old", "state": "down"]).disabled(
          reason: "Retired"),
        TableControlRow("web", cells: ["name": "web", "state": "live"]),
      ]
    )
    .selectable()
    table.viewState = table.viewState.reconciled(with: table)
    assertInlineSnapshot(of: parts(of: table, widths: [40, 20], rows: 8), as: .lines) {
      """
      40 columns
      headerCell Service 2,0 29x1 @16,0 -> -
      headerCell State 33,0 7x1 @36,0 -> action {act: sort, column: "state", direction: ascending}
      tableRow api 0,2 40x1 @20,2 -> select "api"
      tableRow old 0,3 40x1 @20,3 -> -
      tableRow web 0,4 40x1 @20,4 -> select "web"
      20 columns
      headerCell Service 2,0 9x1 @6,0 -> -
      headerCell State 13,0 7x1 @16,0 -> action {act: sort, column: "state", direction: ascending}
      tableRow api 0,2 20x1 @10,2 -> select "api"
      tableRow old 0,3 20x1 @10,3 -> -
      tableRow web 0,4 20x1 @10,4 -> select "web"
      """
    }
  }
}
