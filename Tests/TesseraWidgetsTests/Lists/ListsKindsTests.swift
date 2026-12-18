import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

/// The Lists page's kinds as the reference lists them, in its order, each prop under its
/// reference name beside the kind's.
let listsTable: [KindTableRow] = [
  KindTableRow(
    "list",
    List<EmptyView>.self,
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
      TableProp("text", "text", .string),
      icon,
      TableProp("trigger", "trigger", .name, names: SharedSpellings.buttonVariant),
      TableProp("caret", "caret", .bool),
      TableProp("size", "controlSize", .name, names: SharedSpellings.controlSize),
      TableProp("variant", "variant", .name, names: spelled("default", "dense")),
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
    Menubar.self,
    props: [
      TableProp("menus", "menus", .list, fields: spelled("id", "items", "label")),
      TableProp("variant", "variant", .name, names: spelled("dock", "pill", "strip")),
      icon,
      TableProp("open", "open", .string),
      TableProp("active", "active", .string),
    ]
  ),
  KindTableRow(
    "tabs",
    Tabs.self,
    props: [
      TableProp("items", "items", .list, fields: spelled("id", "label")),
      TableProp("active", "selection", .string),
      TableProp("variant", "variant", .name, names: spelled("segmented", "underline")),
    ]
  ),
  KindTableRow(
    "nav",
    Nav.self,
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
    Breadcrumb.self,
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
    Pager.self,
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
    Picker<EmptyView>.self,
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
        names: spelled("list", "preview", "scopes", "strip", "tabs")
      ),
      TableProp("state", "state", .name, names: spelled("error", "loading", "ready")),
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
private var fullItem: PickerItem {
  PickerItem("Alpha", id: "a")
    .detail("first")
    .icon(.folder)
    .role("file")
    .mark(PickerMark("AB", seed: "ab", icon: .provider("anthropic")))
    .dot(.success)
    .mono()
    .facts(["n": 3, "t": "text"])
    .badges([Chip("new", tone: .info, help: "recent")])
    .chips([PickerChip("auto").on().auto().dot(.success)])
    .tone(.info)
    .disabled(reason: "locked")
    .hits([PickerHit(0, 1)])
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
        "new", "-", .header("Recent"),
        MenuItem("open", label: "Open", icon: .folder)
          .keyboardShortcut("cmd", "O")
          .detail("a file")
          .checked()
          .radio("group")
          .disabled(reason: "busy")
          .danger()
          .submenu(["a", .separator]),
      ]
    )
    .trigger(.quiet)
    .controlSize(.sm)
    .variant(.dense)
    .caret()
    .open()
    .active("new")
    .align(.end)
    .disabled(),
    Menu(items: ["copy"])
      .disabled(reason: "no access"),
    Menubar([MenubarMenu("File", id: "file", items: ["new"])])
      .variant(.pill)
      .icon(.folder)
      .open("file")
      .active("new"),
    Tabs([TabsItem("One", id: "1"), TabsItem("Two", id: "2")], selection: "1")
      .variant(.underline),
    Nav(
      [
        NavItem("Docs", id: "docs")
          .icon(.folder)
          .count(3)
          .items([NavSubitem("Guide", id: "guide").detail("start").icon(.folder)]),
        NavItem("Home", id: "home").count("new"),
      ],
      active: "docs"
    )
    .variant(.pills)
    .open("docs"),
    Breadcrumb([
      BreadcrumbItem("Home", id: "home", icon: .folder, href: "/"),
      BreadcrumbItem(nil, id: 2),
    ])
    .variant(.path)
    .max(3)
    .open()
    .active("home"),
    Pager(page: 2, pages: 5, total: 100, size: 20, label: "rows")
      .variant(.range)
      .loading(),
    Picker(items: [fullItem], selection: "a") { Text("preview") }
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
      .state(.error)
      .message("Failed")
      .empty("Nothing")
      .total(40)
      .itemsAdd([fullItem])
      .itemsDel(["b"])
      .order([.group("g", label: "Group", count: 1), "a"])
      .current(["a"])
      .hits(["a": [PickerHit(0, 1)]])
      .columns([PickerColumn(id: "n", head: "N", format: .num, priority: 1, min: 4)])
      .confirm(PickerConfirm("Delete?", act: "delete", label: "Delete"))
      .scopes([
        PickerScope("All", id: "all")
          .group("g")
          .mark(PickerMark("A"))
          .icon(.folder)
          .dot(.info)
          .count(2)
          .disabled()
      ])
      .scope("all")
      .tabs([PickerTab("Recent", id: "recent", count: 1)])
      .tab("recent")
      .strip(
        PickerStrip(
          label: "Show",
          items: [PickerStripItem("Errors", id: "errors").on().dot(.error)],
          selection: "errors"
        )
      )
      .actions([
        PickerAction("Open", id: "open")
          .keyboardShortcut("enter")
          .primary()
          .end()
          .danger()
          .on()
          .disabled()
      ]),
    Picker(selection: "a"),
  ]
}

/// A picker with a long title and a line in its `preview` slot.
@MainActor
private var models: some View {
  Picker(items: [PickerItem("Alpha", id: "a")], selection: "a") {
    Text("preview text")
  }
  .title("Switch the model for the rest of this conversation")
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
    #expect(fallbackCount(ListsKinds.kinds) == 4)
  }

  @Test
  func `an item's label is its description's label and a prop`() throws {
    let description = try #require(describedRoot(Item("Alpha")).viewDescription)
    #expect(description.label == "Alpha")
    #expect(description.props["label"] == .spans(["Alpha"]))
  }

  @Test
  func `a picker's hits describe as rows sorted by id`() throws {
    let picker = Picker(selection: nil).hits([
      "b": [PickerHit(2, 3)], "a": [PickerHit(0, 1)],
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

  @Test
  func `a picker's fallback box holds its name, its title and its preview at 80 columns`()
  {
    assertInlineSnapshot(of: drawnText(models, columns: 80, rows: 4), as: .lines) {
      """
      ┌╌ picker · Switch the model for the rest of this conversation ╌┐
      ╎preview:                                                       ╎
      ╎preview text                                                   ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }

  @Test
  func `a picker's fallback box cuts its heading at 40 columns`() {
    assertInlineSnapshot(of: drawnText(models, columns: 40, rows: 4), as: .lines) {
      """
      ┌╌ picker · Switch the model for the …╌┐
      ╎preview:                              ╎
      ╎preview text                          ╎
      └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
      """
    }
  }
}
