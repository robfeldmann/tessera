import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Each part of `view` as `role label column,row WxH`, then the name of the event a press on
/// the part's first cell sends, or `-` when it sends none.
///
/// A part a tool addresses is where its kind takes a press, so a part that moved off the
/// cells its kind reacts to shows here as a missing event.
private func parts<View: DescribedView>(of view: View, in size: TerminalSize) -> String {
  view.describedParts(in: size, charset: .unicode).map { part in
    let press = PointerEvent(
      kind: .press(.left),
      position: TerminalPosition(
        column: part.rect.origin.column, row: part.rect.origin.row),
      size: size, charset: .unicode)
    let event = view.describedEvent(for: press)?.name ?? "-"
    let rect = part.rect
    return "\(part.role) \(part.label) \(rect.origin.column),\(rect.origin.row) "
      + "\(rect.size.columns)x\(rect.size.rows) -> \(event)"
  }.joined(separator: "\n")
}

@MainActor
@Suite
struct DescribedPartsTests {
  @Test
  func `a tab is a part with its title, and a press on it selects it`() {
    let strip = Tabs(
      [TabsItem("Files", id: "files"), TabsItem("Commits", id: "commits")],
      selection: "files")
    assertInlineSnapshot(
      of: parts(of: strip, in: TerminalSize(columns: 40, rows: 2)), as: .lines
    ) {
      """
      tab Files 0,0 7x1 -> select
      tab Commits 7,0 9x1 -> select
      """
    }
  }

  @Test
  func `a menu title and the rows of the open menu are parts`() {
    let bar = Menubar([
      MenubarMenu(
        "File", id: "file",
        items: [MenuItem("new", label: "New"), "-", MenuItem("open", label: "Open…")]),
      MenubarMenu(
        "Edit", id: "edit",
        items: [
          MenuItem("undo", label: "Undo"),
          MenuItem("paste", label: "Paste").disabled(reason: "Clipboard is empty"),
        ]),
    ])
    .variant(.strip).open("edit")
    assertInlineSnapshot(
      of: parts(of: bar, in: TerminalSize(columns: 40, rows: 8)), as: .lines
    ) {
      """
      menuTitle File 0,0 6x1 -> toggle
      menuTitle Edit 6,0 6x1 -> toggle
      menuRow Undo 7,3 8x1 -> select
      menuRow Paste 7,4 8x1 -> consume
      """
    }
  }

  @Test
  func `the previous arrow of the first page takes no press, and the next one does`() {
    let pager = Pager(page: 1, total: 312, size: 12, label: "rows")
    assertInlineSnapshot(
      of: parts(of: pager, in: TerminalSize(columns: 40, rows: 1)), as: .lines
    ) {
      """
      pagerArrow previous 37,0 1x1 -> -
      pagerArrow next 39,0 1x1 -> change
      """
    }
  }

  @Test
  func
    `a page slot is a part labelled with its page, and a press on it changes the page`()
  {
    let pager = Pager(page: 3, total: 312, size: 12, label: "rows").variant(.pages)
    assertInlineSnapshot(
      of: parts(of: pager, in: TerminalSize(columns: 40, rows: 1)), as: .lines
    ) {
      """
      pagerArrow previous 0,0 1x1 -> change
      pageSlot 1 2,0 4x1 -> change
      pageSlot 2 6,0 4x1 -> change
      pageSlot 3 10,0 4x1 -> -
      pageSlot 4 14,0 4x1 -> change
      pageSlot 5 18,0 4x1 -> change
      pageSlot 26 26,0 4x1 -> change
      pagerArrow next 31,0 1x1 -> change
      """
    }
  }

  @Test
  func `the chip of a more pager is a part`() {
    let pager = Pager(page: 1, total: 312, size: 50, label: "commits").variant(.more)
    assertInlineSnapshot(
      of: parts(of: pager, in: TerminalSize(columns: 80, rows: 2)), as: .lines
    ) {
      """
      moreChip Show 50 more commits 22,1 24x1 -> action
      """
    }
  }

  @Test
  func `a crumb and the fold chip of a chevron trail are parts`() {
    let bar = Breadcrumb(
      [
        BreadcrumbItem("acme", id: "acme"), BreadcrumbItem("infra", id: "infra"),
        BreadcrumbItem("k8s", id: "k8s"), BreadcrumbItem("prod-eu", id: "prod-eu"),
      ]
    )
    .variant(.chevron).max(3)
    assertInlineSnapshot(
      of: parts(of: bar, in: TerminalSize(columns: 40, rows: 4)), as: .lines
    ) {
      """
      crumb acme 0,0 4x1 -> select
      foldChip 1 folded 7,0 3x1 -> toggle
      crumb k8s 13,0 3x1 -> select
      crumb prod-eu 19,0 7x1 -> consume
      """
    }
  }

  @Test
  func `a nav pill and the sub-items of the open group are parts`() {
    let nav = Nav(
      [
        NavItem("Overview", id: "overview"),
        NavItem("Deploys", id: "deploys")
          .items([
            NavSubitem("Production", id: "production"),
            NavSubitem("History", id: "history"),
          ]),
      ], active: "overview"
    )
    .variant(.pills).open("deploys")
    assertInlineSnapshot(
      of: parts(of: nav, in: TerminalSize(columns: 60, rows: 8)), as: .lines
    ) {
      """
      navPill Overview 0,0 10x1 -> select
      navPill Deploys 10,0 11x1 -> toggle
      navItem Production 11,2 13x1 -> select
      navItem History 11,3 13x1 -> select
      """
    }
  }

  @Test
  func `a tree row and the fold of a row with children are parts`() {
    let nodes = [
      TreeNode(
        "src", id: "src",
        children: [TreeNode("main.rs", id: "src/main.rs")]
      )
      .open(),
      TreeNode("Cargo.toml", id: "Cargo.toml"),
    ]
    var tree = Tree(nodes)
    tree.viewState = tree.viewState.reconciled(with: nodes)
    assertInlineSnapshot(
      of: parts(of: tree, in: TerminalSize(columns: 40, rows: 6)), as: .lines
    ) {
      """
      treeRow src 0,0 40x1 -> cursor
      treeFold src 2,0 2x1 -> toggle
      treeRow main.rs 0,1 40x1 -> cursor
      treeRow Cargo.toml 0,2 40x1 -> cursor
      """
    }
  }

  @Test
  func `a table head and its rows are parts, and a disabled row is none`() {
    var table = Table(
      columns: [
        TableColumn("name", head: "Service", grow: 1),
        TableColumn("state", head: "State", sortable: true),
      ],
      rows: [
        TableRow("api", cells: ["name": "api", "state": "live"]),
        TableRow("old", cells: ["name": "old", "state": "down"]).disabled(
          reason: "Retired"),
        TableRow("web", cells: ["name": "web", "state": "live"]),
      ]
    )
    .selectable()
    table.viewState = table.viewState.reconciled(with: table)
    assertInlineSnapshot(
      of: parts(of: table, in: TerminalSize(columns: 40, rows: 8)), as: .lines
    ) {
      """
      headerCell Service 2,0 29x1 -> -
      headerCell State 33,0 7x1 -> action
      tableRow api 0,2 40x1 -> select
      tableRow web 0,4 40x1 -> select
      """
    }
  }
}
