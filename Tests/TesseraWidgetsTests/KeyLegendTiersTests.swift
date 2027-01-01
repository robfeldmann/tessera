import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Each distinct listed entry of `keys`, as `label tier`, in declaration order.
private func tiers(_ keys: [KeyDeclaration]) -> [String] {
  var entries: [String] = []
  for key in keys where key.isListed {
    let tier = "\(key.priority)".replacing(".0", with: "")
    let entry = "\(key.label) \(tier)"
    if !entries.contains(entry) {
      entries.append(entry)
    }
  }
  return entries
}

private func treeKeys(cursor id: String) -> [KeyDeclaration] {
  let nodes = [
    TreeNode(
      "src", id: "src",
      children: [
        TreeNode("main.rs", id: "main"),
        TreeNode("kinds", id: "kinds", children: [TreeNode("data.rs", id: "data")])
          .open(false),
      ]
    )
    .open()
  ]
  var tree = Tree(nodes)
  tree.viewState = TreeState().applying(.cursor(id), to: nodes).state
  return tree.keyBindings
}

/// The tiers `key-legend.md` gives each label, one kind at a time: in a list, a table and a
/// tree `move` 5, Enter's `open` 3.5, `page` 3, and `out`, `pick` and a branch's `open` 2; in tabs `view` 4 and in a
/// menu bar `menus` 3. An open menu or fold orders its own keys `choose` 4, `close` 3,
/// `move` 2, `next` and `previous` 1.
@MainActor
@Suite
struct KeyLegendTiersTests {
  @Test
  func `a list declares move 5, page 3 and open 3.5`() {
    var list = List(selection: "a") {
      Item("a").id("a")
      Item("b").id("b")
    }
    .max(.lines(1))
    .onSelect { _ in }
    .onActivate { _ in }
    list.reconcile(&list.viewState, isFocused: true)

    #expect(tiers(list.keyBindings) == ["move 5", "page 3", "open 3.5"])
  }

  @Test
  func `a table declares move 5, page 3, open 3.5, pick 2 and its buttons' keys 2`() {
    var table = Table(
      columns: [TableColumn("name"), TableColumn("act")],
      rows: (1...20).map { number in
        TableRow(
          "r\(number)",
          cells: [
            "name": "r\(number)",
            "act": .button(TableButton("Go", action: "go").keyboardShortcut("p")),
          ])
      }
    )
    .multi()
    .onActivate { _ in }
    .onChange { _ in }
    .onAction { _, _ in }
    table.laidOut = LaidOutGeometry(
      size: TerminalSize(columns: 80, rows: 30),
      visible: Rect(column: 0, row: 0, columns: 80, rows: 6),
      charset: .unicode)
    table.viewState.cursor = "r3"

    #expect(
      tiers(table.keyBindings) == ["move 5", "page 3", "open 3.5", "pick 2", "Go 2"])
  }

  @Test
  func `a tree declares move 5 and, by where its cursor is, open 2 and out 2`() {
    #expect(tiers(treeKeys(cursor: "src")) == ["move 5", "open 2"])
    #expect(tiers(treeKeys(cursor: "kinds")) == ["move 5", "open 2", "out 2"])
    #expect(tiers(treeKeys(cursor: "main")) == ["move 5", "out 2"])
  }

  @Test
  func `tabs declare view 4`() {
    let tabs = tabBarControl(
      [TabBarItem("A", value: "a"), TabBarItem("B", value: "b")], selection: "a",
      keys: .brackets)

    #expect(tiers(tabs.declaredKeys) == ["view 4"])
  }

  @Test
  func `a menu bar declares menus 3, and an open menu choose 4, close 3, move 2`() {
    let menus = [
      MenuBarMenu("File", id: "file", items: [MenuItem(act: "new", label: "New")]),
      MenuBarMenu("Help", id: "help", items: [MenuItem(act: "keys", label: "Keys")]),
    ]

    #expect(tiers(MenuBar(menus).keyBindings) == ["menus 3"])
    #expect(
      tiers(MenuBar(menus).open("file").active("new").settled.keyBindings) == [
        "previous 1", "next 1", "move 2", "close 3", "choose 4",
      ])
  }

  @Test
  func
    `a tab bar on digits declares section 0, and an open group move 2, close 3, choose 4`()
  {
    let items = [
      TabBarItem("Overview", value: "overview"),
      TabBarItem("Deploys", value: "deploys").menu([
        TabBarMenuItem("Production", value: "production")
      ]),
    ]
    let closed = tabBarControl(items, selection: "overview")
    let open = tabBarControl(items, selection: "overview", open: "deploys")

    #expect(tiers(closed.declaredKeys) == ["section 0"])
    #expect(tiers(open.declaredKeys) == ["move 2", "close 3", "choose 4"])
  }

  @Test
  func `a breadcrumb with its fold open declares choose 4, close 3, move 2`() {
    let items = ["vale", "infra", "k8s", "clusters", "prod-eu"].map {
      BreadcrumbCrumb(id: .string($0), label: $0)
    }
    var open = BreadcrumbControl(items).max(3).open().onSelect { _ in }
    let model = BreadcrumbModel(
      items: items, variant: nil, max: 3, isOpen: true, active: nil)
    let size = BreadcrumbPlan(
      model, state: BreadcrumbState(), width: 80, roles: StyleRoles(), charset: .unicode
    ).size
    open.laidOut = LaidOutGeometry(
      size: size,
      visible: Rect(column: 0, row: 0, columns: size.columns, rows: size.rows),
      charset: .unicode)

    #expect(tiers(open.keyBindings) == ["move 2", "close 3", "choose 4"])
  }

  @Test
  func `a button declares its title at 0`() {
    let button = Button("Refresh") {}.keyboardShortcut("r")

    #expect(tiers(button.keyBindings) == ["refresh 0"])
  }
}
