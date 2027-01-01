import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Lists page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
let listsTable: [KindTableRow] = [
  KindTableRow(
    "list",
    List<String, EmptyView>.self,
    props: [
      TableProp("selected", "selection", .string),
      TableProp("filter", "filter", .string),
      TableProp("empty", "empty", .spans),
      TableProp(
        "max",
        "max",
        .record,
        fields: ["<0…1>": "fraction", "{lines = n}": "lines"]
      ),
      TableProp("virtual", "virtual", .bool),
    ],
    common: ["key", "role", "tone"]
  ),
  KindTableRow(
    "item",
    Item.self,
    props: [
      TableProp("label", "label", .spans),
      TableProp("detail", "detail", .spans),
      TableProp("value", "value", .spans),
      icon,
      TableProp("hint", "hint", .list),
      TableProp("disabled", "disabled", .bool),
    ],
    common: ["tone"]
  ),
  KindTableRow(
    "menu",
    Menu.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        names: ["-": "separator"],
        fields: ["<id>": "act", "header": "header", "{ id, … }": "row"]
      ),
      TableProp("text", "title", .string),
      icon,
      TableProp("trigger", "trigger", .name, names: SharedSpellings.buttonVariant),
      TableProp("caret", "caret", .bool),
      TableProp("size", "controlSize", .name, names: SharedSpellings.controlSize),
      TableProp("variant", "variant", .name, names: spelled("dense")),
      TableProp("open", "open", .bool),
      TableProp("active", "active", .string),
      TableProp("align", "align", .name, names: spelled("end", "start")),
      TableProp(
        "disabled",
        "disabled",
        [.name, .record],
        names: ["true": "yes"],
        fields: ["<reason>": "reason"]
      ),
    ],
    common: ["key", "title", "tone"]
  ),
  KindTableRow(
    "menubar",
    MenuBar.self,
    props: [
      TableProp("menus", "menus", .list, fields: spelled("id", "items", "label")),
      TableProp("variant", "variant", .name, names: spelled("pill", "strip")),
      icon,
      TableProp("open", "open", .string),
      TableProp("active", "active", .string),
    ]
  ),
  KindTableRow(
    "tabs",
    TabsElement.self,
    props: [
      TableProp("items", "items", .list, fields: spelled("id", "label")),
      TableProp("active", "selection", .string),
      TableProp("variant", "variant", .name, names: spelled("underline")),
    ]
  ),
  KindTableRow(
    "nav",
    NavElement.self,
    props: [
      TableProp(
        "items",
        "items",
        .list,
        fields: spelled("count", "icon", "id", "items", "label")
      ),
      TableProp("active", "active", .string),
      TableProp("open", "open", .string),
      TableProp("variant", "variant", .name, names: spelled("links", "pills")),
    ]
  ),
  KindTableRow(
    "breadcrumb",
    BreadcrumbControl.self,
    props: [
      TableProp("items", "items", .list, fields: spelled("href", "icon", "id", "label")),
      TableProp("variant", "variant", .name, names: spelled("chevron", "path")),
      TableProp("max", "max", .integer),
      TableProp("open", "open", .bool),
      TableProp("active", "active", .string),
    ]
  ),
  KindTableRow(
    "pager",
    PaginationControl.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("more", "pages", "range")),
      TableProp("page", "page", .integer),
      TableProp("pages", "pages", .integer),
      TableProp("total", "total", .integer),
      TableProp("size", "size", .integer),
      TableProp("loading", "loading", .bool),
      TableProp("label", "label", .string),
    ],
    common: ["aria", "grow", "key", "min", "title"]
  ),
  KindTableRow(
    "picker",
    SearchPanelControl<EmptyView>.self,
    props: [
      TableProp("size", "size", .name, names: spelled("lg", "md", "screen")),
      TableProp(
        "layout",
        "layout",
        .name,
        names: spelled("cards", "rows", "timeline", "tree")
      ),
      TableProp("preview", "preview", .name, names: spelled("below", "none", "side")),
      TableProp("title", "title", .spans),
      TableProp("subtitle", "subtitle", .spans),
      icon,
      TableProp("query", "query", .string),
      TableProp("cursor", "cursor", .integer),
      TableProp("placeholder", "placeholder", .string),
      TableProp("noun", "noun", .string),
      TableProp(
        "focus",
        "focus",
        .name,
        names: spelled("list", "menu", "preview", "scopes", "strip", "tabs")
      ),
      TableProp(
        "state", "state", .name,
        names: ["error": "failed", "loading": "loading", "ready": "ready"]),
      TableProp("message", "message", .spans),
      TableProp("empty", "empty", .spans),
      TableProp("total", "total", .integer),
      TableProp(
        "items",
        "items",
        .list,
        fields: [
          "badges": "badges", "chips": "chips", "depth": "depth", "detail": "detail",
          "disabled": "disabled", "dot": "dot", "facts": "facts", "hits": "hits",
          "icon": "icon", "id": "id", "label": "label", "mark": "mark", "mono": "mono",
          "node": "node", "open": "open", "role": "role", "title": "help", "tone": "tone",
        ]
      ),
      TableProp(
        "itemsAdd",
        "itemsAdd",
        .list,
        fields: [
          "badges": "badges", "chips": "chips", "depth": "depth", "detail": "detail",
          "disabled": "disabled", "dot": "dot", "facts": "facts", "hits": "hits",
          "icon": "icon", "id": "id", "label": "label", "mark": "mark", "mono": "mono",
          "node": "node", "open": "open", "role": "role", "title": "help", "tone": "tone",
        ]
      ),
      TableProp("itemsDel", "itemsDel", .list),
      TableProp(
        "order",
        "order",
        .list,
        fields: ["{group, label, count?}": "group", "<item id>": "item"]
      ),
      TableProp("selected", "selection", .string),
      TableProp("current", "current", .list),
      TableProp("hits", "hits", .list, fields: ["[id]": "id", "{from, to}": "hits"]),
      TableProp(
        "columns",
        "columns",
        .list,
        fields: spelled("format", "head", "id", "min", "priority")
      ),
      TableProp("confirm", "confirm", .record, fields: spelled("act", "label", "text")),
      TableProp(
        "scopes",
        "scopes",
        .list,
        fields: spelled(
          "count", "disabled", "dot", "group", "icon", "id", "label", "mark")
      ),
      TableProp("scope", "scope", .string),
      TableProp("tabs", "tabs", .list, fields: spelled("count", "id", "label")),
      TableProp("tab", "tab", .string),
      TableProp(
        "strip",
        "strip",
        .record,
        fields: ["items": "items", "label": "label", "selected": "selection"]
      ),
      TableProp(
        "actions",
        "actions",
        .list,
        fields: spelled(
          "danger", "disabled", "end", "id", "keys", "label", "on", "primary"
        )
      ),
    ],
    slots: ["children": "preview"]
  ),
]

/// An icon prop, as every kind that takes one lists it.
private let icon = TableProp(
  "icon",
  "icon",
  [.name, .record],
  names: SharedSpellings.icon,
  fields: SharedSpellings.iconFields
)

/// A picker row that sets every one of an item's fields.
private var fullItem: SearchPanelRow {
  SearchPanelRow("Alpha", id: "a")
    .detail("first")
    .icon(.folder)
    .role("file")
    .mark(SearchPanelMark("AB", seed: "ab", icon: .provider("tidewater")))
    .dot(.success)
    .mono()
    .facts(["n": 3, "t": "text"])
    .badges([Chip("new", tone: .info, help: "recent")])
    .chips([SearchPanelChip("auto").on().auto().dot(.success)])
    .tone(.info)
    .disabled(reason: "locked")
    .hits([SearchPanelHit(0, 1)])
    .node(.tool)
    .depth(1)
    .open()
    .help("tip")
}

/// Views that together set every prop and fill every slot of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    List(selection: "a") { Item("Alpha") }
      .filter("al")
      .empty("None")
      .max(.lines(8))
      .virtual(),
    List { Item("Beta") }
      .max(.fraction(0.5)),
    Item("Alpha")
      .detail("first")
      .value("1")
      .icon(.folder)
      .hint("cmd", "enter")
      .disabled(),
    Menu(
      "File",
      icon: .folder,
      items: [
        MenuItem(act: "new"), .separator, .header("Recent"),
        MenuItem(act: "open", label: "Open", icon: .folder)
          .keyboardShortcut("cmd", "o")
          .detail("a file")
          .checked()
          .radio("group")
          .disabled(reason: "busy").destructive()
          .submenu([MenuItem(act: "a"), .separator]),
      ]
    )
    .controlSize(.sm)
    .caret()
    .open()
    .active("new")
    .align(.end)
    .disabled()
    .buttonStyle(.plain)
    .menuStyle(.dense),
    Menu(items: [MenuItem(act: "copy")])
      .disabled(reason: "no access"),
    MenuBar([MenuBarMenu("File", id: "file", items: [MenuItem(act: "new")])])
      .icon(.folder)
      .open("file")
      .active("new")
      .menuBarStyle(.pill),
    TabsElement(
      contents: tabBarContents(
        [TabBarItem("One", value: "1"), TabBarItem("Two", value: "2")], selection: "1",
        look: .underlined)),
    NavElement(
      contents: tabBarContents(
        [
          TabBarItem("Docs", value: "docs")
            .icon(.folder)
            .count(3)
            .menu([TabBarMenuItem("Guide", value: "guide").detail("start").icon(.folder)]
            ),
          TabBarItem("Home", value: "home").count("new"),
        ], selection: "docs", open: "docs", look: .filled)),
    Breadcrumb([
      BreadcrumbItem("Home", id: "home", icon: .folder, href: "/"),
      BreadcrumbItem(nil, id: 2),
    ])
    .max(3)
    .open()
    .active("home")
    .breadcrumbStyle(.path),
    PaginationControl(page: 2, pages: 5, total: 100, size: 20, label: "rows")
      .loading()
      .paginationStyle(.range),
    SearchPanelControl(items: [fullItem], selection: "a") { TextRows("preview") }
      .size(.lg)
      .layout(.timeline)
      .preview(.side)
      .title("Models")
      .subtitle("pick one")
      .icon(.folder)
      .query("al")
      .cursor(2)
      .placeholder("Search")
      .noun("models")
      .focus(.list)
      .state(.failed)
      .message("Failed")
      .empty("Nothing")
      .total(40)
      .itemsAdd([fullItem])
      .itemsDel(["b"])
      .order([.group("g", label: "Group", count: 1), "a"])
      .current(["a"])
      .hits(["a": [SearchPanelHit(0, 1)]])
      .columns([
        SearchPanelColumnRecord(id: "n", head: "N", format: .num, priority: 1, min: 4)
      ])
      .confirm(SearchPanelConfirm("Delete?", action: "delete", label: "Delete"))
      .scopes([
        SearchPanelScopeRecord("All", id: "all")
          .group("g")
          .mark(SearchPanelMark("A"))
          .icon(.folder)
          .dot(.info)
          .count(2)
          .disabled()
      ])
      .scope("all")
      .tabs([SearchPanelTabRecord("Recent", id: "recent", count: 1)])
      .tab("recent")
      .strip(
        SearchPanelStrip(
          label: "Show",
          items: [SearchPanelStripItem("Errors", id: "errors").on().dot(.error)],
          selection: "errors"
        )
      )
      .actions([
        SearchPanelButton("Open", id: "open")
          .keyboardShortcut("enter")
          .primary()
          .end()
          .danger()
          .on()
          .disabled()
      ]),
    SearchPanelControl(selection: "a"),
    // A sheet that says why it has no rows hides its preview, so the one above has no slot.
    SearchPanelControl(items: [fullItem], selection: "a") { TextRows("preview") }.preview(
      .side),
  ]
}

@MainActor
@Suite
struct `Lists kinds` {
  @Test
  func `every Lists kind states and describes the props and slots its page lists`()
    throws
  {
    try checkTable(listsTable, page: .lists, samples: samples)
  }

  @Test
  func `the Lists page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(ListsKinds.kinds) == 0)
  }

  @Test
  func `an item's label is its description's label and a prop`() throws {
    let description = try #require(describedRoot(Item("Alpha")).viewDescription)
    #expect(description.label == "Alpha")
    #expect(description.props["label"] == .spans(["Alpha"]))
  }

  @Test
  func `a picker's preview describes as its views' own nodes`() throws {
    let picker = SearchPanelControl(selection: nil) {
      Text("the title")
      Badge("new")
    }
    let node = try describedRoot(picker)

    let preview = try #require(node.slots["preview"])
    #expect(preview.map { $0.viewDescription?.role } == ["text", "badge"])
    #expect(node.children.isEmpty)
  }

  @Test
  func `a picker with no preview describes nothing under it`() throws {
    let node = try describedRoot(SearchPanelControl(selection: nil))

    #expect(node.slots.isEmpty)
    #expect(node.children.isEmpty)
  }

  @Test
  func `a picker's hits describe as rows sorted by id`() throws {
    let picker = SearchPanelControl(selection: nil).hits([
      "b": [SearchPanelHit(2, 3)], "a": [SearchPanelHit(0, 1)],
    ])
    let description = try #require(describedRoot(picker).viewDescription)
    #expect(
      description.props["hits"]
        == .list([
          .record([
            "id": .string("a"),
            "hits": .list([.record(["from": .integer(0), "to": .integer(1)])]),
          ]),
          .record([
            "id": .string("b"),
            "hits": .list([.record(["from": .integer(2), "to": .integer(3)])]),
          ]),
        ])
    )
  }
}
