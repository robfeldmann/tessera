import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// What the actions of a page did, and the events no view took.
@MainActor
private final class Page: @MainActor Application {
  var ran: [String] = []
  var text = ""
  var opened: String?
  private(set) var applied: [InputEvent] = []
  private let content: @MainActor (Page) -> AnyView

  var body: some View { content(self) }

  init(@ViewBuilder _ content: @escaping @MainActor (Page) -> some View) {
    self.content = { AnyView(content($0)) }
  }

  /// A row named `label` that notes `label` when it runs.
  func row(_ label: String) -> MenuItem {
    MenuItem(label) { self.ran.append(label) }
  }

  func button(_ label: String) -> Button {
    Button(label) { self.ran.append(label) }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
private func makeGraph(for page: Page) -> ViewGraph {
  let graph = ViewGraph(root: { page.body }, size: TerminalSize(columns: 40, rows: 14))
  graph.layoutIfNeeded()
  return graph
}

/// Presses `codes` in turn on `page`.
@MainActor
@discardableResult
private func press(_ codes: KeyCode..., on page: Page) -> ViewGraph {
  let graph = makeGraph(for: page)
  for code in codes {
    _ = Step.run(
      page, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
  }
  return graph
}

@MainActor
private func legend(of graph: ViewGraph) -> [String] {
  KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Keys of menu rows` {
  /// A menu with a row, and a row in a submenu in a submenu.
  private func menu(_ page: Page) -> Menu {
    Menu(
      "Actions",
      items: [
        page.row("Rename").keyboardShortcut("r"),
        MenuItem("Export").submenu([
          page.row("Text"),
          MenuItem("Pictures").submenu([page.row("PNG").keyboardShortcut("p")]),
        ]),
      ]
    )
    .keyboardShortcut("a")
  }

  @Test(arguments: [
    ([KeyCode.character("r")], "Rename"),
    ([.character("a"), .character("r")], "Rename"),
    ([.character("p")], "PNG"),
    ([.character("a"), .character("p")], "PNG"),
  ])
  func `a row's key runs it once, in a closed menu and in one that shows`(
    codes: [KeyCode], label: String
  ) {
    let page = Page { menu($0) }
    let graph = makeGraph(for: page)
    for code in codes {
      let answer = Step.run(
        page, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
      #expect(answer == .handled)
    }
    #expect(page.ran == [label])
    #expect(page.applied.isEmpty)
    #expect(!legend(of: graph).contains("choose"), "the menu is closed again")
  }

  private func bar(_ page: Page) -> MenuBar {
    MenuBar([
      MenuBarMenu("File", items: [page.row("New").keyboardShortcut("n")]),
      MenuBarMenu(
        "Edit",
        items: [
          page.row("Copy").keyboardShortcut("c"),
          MenuItem("Case").submenu([page.row("Upper").keyboardShortcut("u")]),
          page.row("Paste").keyboardShortcut("v").disabled(),
        ]),
    ])
    .open(Binding(get: { page.opened }, set: { page.opened = $0 }))
  }

  @Test
  func `the keys of a bar's rows run them while every menu is closed`() {
    let page = Page { bar($0) }
    press(.character("n"), .character("c"), .character("u"), .character("v"), on: page)
    #expect(page.ran == ["New", "Copy", "Upper"])
    #expect(page.opened == nil)
    #expect(page.applied.count == 1, "the key of the disabled row is left to the app")
  }

  @Test
  func `a bar's menu that shows runs the keys of its own rows and submenus`() {
    let page = Page { bar($0) }
    page.opened = "Edit"
    press(.character("n"), on: page)
    #expect(page.ran.isEmpty)
    press(.character("u"), on: page)
    #expect(page.ran == ["Upper"])
    #expect(page.opened == nil)
  }

  @Test
  func `the right arrow goes into a submenu of a bar and Enter runs its row`() {
    let page = Page { bar($0) }
    page.opened = "Edit"
    press(.down, .right, .enter, on: page)
    #expect(page.ran == ["Upper"])
  }

  @Test
  func `the cursor of a bar's menu stops at the last enabled row`() {
    let page = Page {
      MenuBar([
        MenuBarMenu(
          "Edit", items: [$0.row("Cut"), $0.row("Copy"), $0.row("No").disabled()])
      ])
    }
    press(.function(10), .down, .down, .down, .enter, on: page)
    #expect(page.ran == ["Copy"])
  }

  @Test
  func `a disabled row, the rows under one and those of a disabled menu do not answer`() {
    let page = Page { page in
      VStack(alignment: .leading, spacing: 0) {
        Menu(
          "One",
          items: [
            page.row("Rename").keyboardShortcut("r").disabled(),
            MenuItem("Export").submenu([page.row("PNG").keyboardShortcut("p")])
              .disabled(reason: "Nothing chosen"),
          ])
        Menu("Two", items: [page.row("Send").keyboardShortcut("s")]).disabled()
        VStack { Menu("Three", items: [page.row("Mute").keyboardShortcut("m")]) }
          .disabled()
      }
    }
    press(
      .character("r"), .character("p"), .character("s"), .character("m"), on: page)
    #expect(page.ran.isEmpty)
    #expect(page.applied.count == 4)
  }

  @Test(arguments: [false, true])
  func `a closed row without an action leaves its key to the next taker`(isBar: Bool) {
    let page = Page { page in
      let items = [MenuItem("Soon").keyboardShortcut("r")]
      VStack(alignment: .leading, spacing: 0) {
        if isBar {
          MenuBar([MenuBarMenu("File", items: items)])
        } else {
          Menu("File", items: items)
          Buttons { Menu("Edit", items: items) }
        }
      }
      .keyBinding("r", label: "refresh") { page.ran.append("refresh") }
    }

    let graph = press(.character("r"), on: page)

    #expect(page.ran == ["refresh"])
    #expect(legend(of: graph).contains("refresh"))
  }

  @Test
  func `a hidden menu does not answer`() {
    let page = Page { page in
      Menu("Hidden", items: [page.row("Send").keyboardShortcut("s")]).hidden()
    }
    press(.character("s"), on: page)
    #expect(page.ran.isEmpty)
    #expect(page.applied.count == 1)
  }

  @Test
  func `a text field with focus gets the letter and a menu gets the chord`() {
    let page = Page { page in
      VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { page.text }, set: { page.text = $0 }))
        Menu(
          "Actions",
          items: [
            page.row("Rename").keyboardShortcut("r"),
            page.row("Send").keyboardShortcut("ctrl", "s"),
          ])
      }
    }
    let graph = makeGraph(for: page)
    let events = [
      Key(code: .tab), Key(code: .character("r")),
      Key(code: .character("s"), modifiers: .control),
    ]
    for key in events {
      _ = Step.run(page, graph: graph, event: .key(key), isolation: MainActor.shared)
    }
    #expect(page.text == "r")
    #expect(page.ran == ["Send"])
  }

  @Test(arguments: [false, true])
  func `of a button and a menu's row with one key the first on the page runs`(
    menuFirst: Bool
  ) {
    let page = Page { page in
      let menu = Menu("Actions", items: [page.row("Rename").keyboardShortcut("r")])
      VStack(alignment: .leading, spacing: 0) {
        if menuFirst { menu }
        page.button("Refresh").keyboardShortcut("r")
        if !menuFirst { menu }
      }
    }
    press(.character("r"), on: page)
    #expect(page.ran == [menuFirst ? "Rename" : "Refresh"])
  }

  @Test
  func `a menu's row runs before a key binding of the page around it`() {
    let page = Page { page in
      VStack {
        Menu("Actions", items: [page.row("Rename").keyboardShortcut("r")])
      }
      .keyBinding("r", label: "refresh") { page.ran.append("refresh") }
    }
    press(.character("r"), on: page)
    #expect(page.ran == ["Rename"])
  }

  @Test
  func `a menu under a modal does not answer and one in the modal does`() {
    let page = Page { page in
      ZStack {
        Menu("Under", items: [page.row("Rename").keyboardShortcut("r")])
        Overlay("Sure?") {
          Menu("Over", items: [page.row("Send").keyboardShortcut("s")])
        }
        .modal()
      }
    }
    press(.character("r"), .character("s"), on: page)
    #expect(page.ran == ["Send"])
  }

  @Test
  func `rows with one label each run their own action`() {
    let page = Page { page in
      let rows = [
        MenuItem("Open") { page.ran.append("first") }.keyboardShortcut("1"),
        MenuItem("Open") { page.ran.append("second") }.keyboardShortcut("2"),
        MenuItem("Recent").submenu([
          MenuItem("Open") { page.ran.append("third") }.keyboardShortcut("3")
        ]),
      ]
      Menu("Actions", items: rows).keyboardShortcut("a")
    }
    press(.character("3"), .character("2"), .character("1"), on: page)
    #expect(page.ran == ["third", "second", "first"])
    page.ran = []
    press(.character("a"), .down, .enter, on: page)
    #expect(page.ran == ["second"])
  }

  @Test
  func `a header and a separator have no submenu, and its rows take no names`() {
    let rows = [
      MenuItem.header("Files").submenu([MenuItem("Open")]),
      MenuItem.separator.submenu([MenuItem("Open")]),
      MenuItem("Open"),
    ]

    #expect(
      Menu("Actions", items: rows).items
        == Menu("Actions", items: [.header("Files"), .separator, MenuItem("Open")]).items)
  }

  @Test
  func `a bar's menu without rows never opens and the keys pass over it`() {
    let page = Page { page in
      MenuBar(
        ["None", "File", "Empty", "Edit"].map { title in
          MenuBarMenu(
            title, items: ["File", "Edit"].contains(title) ? [page.row(title)] : [])
        }
      )
      .open(Binding(get: { page.opened }, set: { page.opened = $0 }))
    }
    var opened: [String?] = []
    for codes: [KeyCode] in [
      [.function(10)], [.function(10), .right], [.function(10), .left],
      [.function(10), .right, .right],
    ] {
      page.opened = nil
      press(codes[0], on: page)
      for code in codes.dropFirst() {
        press(code, on: page)
      }
      opened.append(page.opened)
    }
    #expect(opened == ["File", "Edit", "Edit", "File"])

    page.opened = "Empty"
    #expect(!legend(of: makeGraph(for: page)).contains("close"), "nothing shows")
  }

  @Test
  func `the radio rows between separators and headers are one group of their own`() {
    let rows = [
      MenuItem("Dusk").radio(), MenuItem("Plain"), MenuItem("Moonlight").radio(),
      .header("Doors"), MenuItem("Shut").radio(), MenuItem("Open").radio(),
      .separator, MenuItem("Shut").radio(),
      MenuItem("More").submenu([MenuItem("Dusk").radio(), MenuItem("Dawn").radio()]),
      MenuItem("Named").radio("own"),
    ]
    let entries = Menu("Actions", items: rows).items

    #expect(
      entries.map { $0.row?.radio } == [
        "Dusk", nil, "Dusk", nil, "Shut", "Shut", nil, "Shut 2", nil, "own",
      ])
    #expect(entries[8].row?.items.map { $0.row?.radio } == ["Dusk 2", "Dusk 2"])
  }

  @Test
  func `menus of a bar with one title and one row label each run their own`() {
    let page = Page { page in
      MenuBar([
        MenuBarMenu("Go", items: [MenuItem("Open") { page.ran.append("first") }]),
        MenuBarMenu("Go", items: [MenuItem("Open") { page.ran.append("second") }]),
      ])
    }
    press(.function(10), .right, .enter, on: page)
    #expect(page.ran == ["second"])
  }

  @Test
  func `the menu of a split button runs its rows by key and by the cursor`() {
    let page = Page { page in
      Buttons {
        page.button("Send").keyboardShortcut("s")
        Menu(
          items: [
            page.row("Later").keyboardShortcut("l"), page.row("Later"),
          ]
        )
        .caret()
        .keyboardShortcut("o")
      }
      .split()
    }
    press(.character("s"), .character("l"), on: page)
    #expect(page.ran == ["Send", "Later"])
    page.ran = []
    press(.character("o"), .down, .enter, on: page)
    #expect(page.ran == ["Later"])
  }

  @Test
  func `a legend lists the key of a menu bar and no key of a closed row`() {
    let page = Page { page in
      VStack {
        menu(page)
        MenuBar([
          MenuBarMenu("File", items: [page.row("Print").keyboardShortcut("p")])
        ])
      }
    }
    #expect(legend(of: makeGraph(for: page)) == ["menus"])
  }

  @Test(arguments: [(KeyCode.home, "Top"), (.end, "Bottom")])
  func `Home and End go to the first and last enabled row of a bar's menu`(
    key: KeyCode, label: String
  ) {
    let page = Page { page in
      MenuBar([
        MenuBarMenu(
          "File",
          items: [
            page.row("Off").disabled(), page.row("Top"), page.row("Above"),
            page.row("Middle"), page.row("Bottom"), page.row("Gone").disabled(),
          ])
      ])
    }
    press(.function(10), .down, .down, key, .enter, on: page)
    #expect(page.ran == [label])
  }

  @Test
  func `the legend of an open menu leaves out its button and its rows`() {
    let page = Page { menu($0) }
    let open = press(.character("a"), on: page)
    #expect(legend(of: open).contains("choose"))
    #expect(!legend(of: open).contains("actions"))
    #expect(!legend(of: open).contains("Rename"))
  }

  @Test
  func `the legend of an open menu of a bar leaves out its rows`() {
    let page = Page { bar($0) }
    let open = press(.function(10), on: page)
    #expect(legend(of: open).contains("choose"))
    #expect(!legend(of: open).contains("New"))
  }

  @Test
  func `a legend lists the rows of closed menus that have a word for it`() async throws {
    let page = Page { page in
      VStack {
        MenuBar([
          MenuBarMenu(
            "Edit",
            items: [
              page.row("Scroll down").keyboardShortcut("J").keyLegend(
                "scroll", priority: 510),
              page.row("Cut").keyboardShortcut("c").keyLegend("cut").disabled(),
              MenuItem("Paste").keyboardShortcut("v").keyLegend("paste"),
            ]),
          MenuBarMenu(
            "View",
            items: [
              page.row("Scroll up").keyboardShortcut("K").keyLegend(
                "scroll", priority: 520)
            ]),
        ])
      }
      .keyBinding("x", label: "exit") {}
    }
    let entries = KeyLegendEntry.entries(from: makeGraph(for: page).keyDeclarations())
    #expect(entries.map(\.label) == ["menus", "scroll", "exit"])
    #expect(entries[1].keys.count == 2, "both rows are one entry")
    #expect(entries[1].priority == 520)

    try await expectHandledLegendKeys(on: page)
    #expect(legend(of: press(.function(10), on: page)).contains("scroll") == false)
  }

  @Test(arguments: [nil, "again"])
  func `a legend lists the row that takes a binding's key and never the binding`(
    word: String?
  ) async throws {
    let page = Page { page in
      let row = page.row("Rename").keyboardShortcut("r")
      return VStack {
        Menu("Actions", items: [word.map { row.keyLegend($0, priority: 530) } ?? row])
      }
      .keyBinding("b", label: "before") {}
      .keyBinding("r", label: "refresh", priority: 520) {}
      .keyBinding("x", label: "exit") {}
    }
    let entries = KeyLegendEntry.entries(from: makeGraph(for: page).keyDeclarations())
    #expect(entries.map(\.label) == ["before", word, "exit"].compactMap(\.self))
    #expect(word == nil || entries[1].priority == 530)
    press(.character("r"), on: page)
    #expect(page.ran == ["Rename"])
    try await expectHandledLegendKeys(on: page)
  }

  /// Expects each key the legend lists to reach the view it is listed for.
  private func expectHandledLegendKeys(on page: Page) async throws {
    var registry = ApplicationRegistry()
    registry.register("page", viewports: [.desktop]) { page }
    try await registry.withHeadlessHost(
      "page", at: .custom(TerminalSize(columns: 40, rows: 4))
    ) { host in
      #expect(Checker.run([.legendKeysHandled], on: host.projection).isEmpty)
    }
  }

  @Test(arguments: [true, false])
  func `a disabled row leaves its key to a binding, which has the row's condition`(
    isEnabled: Bool
  ) {
    let page = Page { page in
      VStack {
        Menu("Actions", items: [page.row("Row").keyboardShortcut("r").disabled()])
      }
      .keyBinding("r", label: "binding", isEnabled: isEnabled) {
        page.ran.append("Binding")
      }
    }
    press(.character("r"), on: page)
    #expect(page.ran == (isEnabled ? ["Binding"] : []))
    #expect(legend(of: makeGraph(for: page)).contains("binding") == isEnabled)
  }

  // MARK: - Out of sight

  /// The menu, and one whose row is disabled, under text that fills a scroll view.
  private func scrolledAway(_ page: Page, disabled: Bool = false) -> some View {
    ScrollView(.vertical) {
      VStack(alignment: .leading, spacing: 0) {
        Text("one")
        Text("two")
        menu(page).disabled(disabled)
        Menu("More", items: [page.row("Paste").keyboardShortcut("v").disabled()])
      }
    }
    .frame(height: 2)
  }

  /// A group too narrow for the menu after its button.
  private func dropped(_ page: Page, disabled: Bool = false) -> some View {
    Buttons {
      page.button("Save").keyboardShortcut("s")
      menu(page).disabled(disabled)
      Menu("More", items: [page.row("Paste").keyboardShortcut("v").disabled()])
    }
    .frame(width: 12, alignment: .leading)
  }

  private func isMenuInSight(_ graph: ViewGraph) -> Bool {
    graph.diagnostics.nodes.contains {
      $0.viewDescription?.role == "menu" && !$0.clip.isEmpty
    }
  }

  @Test(arguments: [true, false])
  func `the keys of a closed menu's rows work while it is out of sight`(isDropped: Bool) {
    let page = Page { page in
      if isDropped { dropped(page) } else { scrolledAway(page) }
    }
    #expect(!isMenuInSight(makeGraph(for: page)))

    press(.character("r"), .character("p"), on: page)
    #expect(page.ran == ["Rename", "PNG"])
    #expect(page.applied.isEmpty)

    // Its list would open beside nothing.
    press(.character("a"), .character("v"), on: page)
    #expect(page.ran == ["Rename", "PNG"])
    #expect(page.applied.count == 2)
  }

  @Test(arguments: [true, false])
  func `a disabled menu out of sight takes no key`(isDropped: Bool) {
    let page = Page { page in
      if isDropped {
        dropped(page, disabled: true)
      } else {
        scrolledAway(page, disabled: true)
      }
    }
    press(.character("r"), .character("p"), on: page)
    #expect(page.ran.isEmpty)
    #expect(page.applied.count == 2)
  }

  @Test(arguments: [12, 40])
  func
    `a legend lists a row of a closed menu in a group that draws it and one that drops it`(
      width: Int
    ) async throws
  {
    let page = Page { page in
      Buttons {
        page.button("Save").keyboardShortcut("s")
        Menu(
          "Actions",
          items: [
            page.row("Rename").keyboardShortcut("r").keyLegend("name", priority: 520),
            page.row("Copy").keyboardShortcut("c"),
          ]
        )
        .keyboardShortcut("a")
      }
      .frame(width: width, alignment: .leading)
    }
    let graph = makeGraph(for: page)
    #expect(isMenuInSight(graph) == (width == 40))
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())
    #expect(entries.filter { $0.label == "name" }.map(\.priority) == [520])
    #expect(!entries.map(\.label).contains("copy"))
    try await expectHandledLegendKeys(on: page)

    if width == 40 {
      #expect(!legend(of: press(.character("a"), on: page)).contains("name"))
    }
  }
}
