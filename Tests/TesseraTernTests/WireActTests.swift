import CustomDump
import TernWire
import Tessera
import TesseraCore
import TesseraRuntime
import TesseraTern
@_spi(Kinds) import TesseraWidgets
import Testing

/// A terminal names an action by its act, where a scenario's `event` statement writes an
/// `action` event: each kind hears the terminal's.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WireActTests {
  /// A menu's rows: one with a submenu, and one disabled.
  private var rows: [MenuItem] {
    [
      MenuItem(act: "logs", label: "Logs"),
      MenuItem(act: "stop", label: "Stop").disabled(),
      MenuItem(act: "more", label: "More").submenu([MenuItem(act: "copy", label: "Copy")]
      ),
    ]
  }

  @Test
  func `a table hears a row's button, the bar's, its picks and a sort`() throws {
    let heard = Heard()
    let table = TableControl(
      columns: [TableControlColumn("name", head: "Name", grow: 1, sortable: true)],
      rows: [
        TableControlRow("r1", cells: ["name": "one"]),
        TableControlRow("r2", cells: ["name": "two"]),
      ]
    )
    .multi()
    .onAction { action, rows in heard.note(action.name, rows) }
    .onChange { heard.note("picks", $0) }
    .onSort { heard.note("sort", $0.column, $0.direction) }
    let events: [Event] = [
      act("open", item: "r1"),
      act("delete", value: .array([.string("r1"), .string("r2")])),
      act("share", value: .string("chart"), item: "r2"),
      .change(
        ChangeEvent(surface: "s1", id: "main.0", value: .array([.string("r2")]))),
      .change(ChangeEvent(surface: "s1", id: "main.0", value: .object([:]))),
      act("sort", value: .object(["col": .string("name"), "dir": .string("desc")])),
    ]

    for event in events {
      #expect(try deliver(event, to: table) == .handled)
    }

    expectNoDifference(
      heard.calls,
      [
        #"open ["r1"]"#,
        #"delete ["r1", "r2"]"#,
        #"share=chart ["r2"]"#,
        #"picks ["r2"]"#,
        "picks []",
        "sort name descending",
      ])
  }

  @Test
  func `an editor hears its button`() throws {
    let heard = Heard()
    let editor = Editor(text: "Ahoy")
      .buttons([EditorButton("send", text: "Send")])
      .onAction { heard.note($0.name) }

    #expect(try deliver(act("send"), to: editor) == .handled)

    expectNoDifference(heard.calls, ["send"])
  }

  @Test
  func `an input hears its clear button`() throws {
    let heard = Heard()
    let input = Input(text: "Ahoy").clearable().onAction { heard.note($0.name) }

    #expect(try deliver(act("clear"), to: input) == .handled)

    expectNoDifference(heard.calls, ["clear"])
  }

  @Test
  func `a code hears a press on one of its cells`() throws {
    let heard = Heard()
    let field = OneTimeCodeField(text: "12", length: 6).onAction { action, cell in
      heard.note(action.name, cell)
    }

    #expect(try deliver(act("focus", value: .integer(1)), to: field) == .handled)

    expectNoDifference(heard.calls, ["focus 1"])
  }

  @Test
  func `a pagination hears its more row`() throws {
    let heard = Heard()
    let pagination = Pagination(total: 90, pageSize: 10)
      .more()
      .onMore { heard.note("more") }

    #expect(try deliver(act("more"), to: pagination) == .handled)

    expectNoDifference(heard.calls, ["more"])
  }

  @Test
  func `a calendar hears a turn to another month`() throws {
    let heard = Heard()
    let calendar = CalendarView(.day("2026-01-15"))
      .onChange { _ in }
      .onMonth { heard.note($0) }

    let turn = act("month", value: .string("2026-02"))
    #expect(try deliver(turn, to: calendar) == .handled)

    expectNoDifference(heard.calls, ["2026-02"])
  }

  @Test
  func `a search panel hears a button of its bar`() throws {
    let heard = Heard()
    let sheet = SearchPanelControl(
      items: [SearchPanelRow("Ant", id: "ant")], selection: "ant"
    )
    .actions([SearchPanelButton("Delete", id: "delete")])
    .onAction { heard.note($0) }

    #expect(try deliver(act("delete"), to: sheet) == .handled)

    expectNoDifference(heard.calls, ["delete"])
  }

  @Test
  func `a kind's act handler takes no event of another type`() throws {
    let heard = Heard()
    let message = Message { Text("Done.") }
      .actions([IconAct("activate"), IconAct("select")])
      .onAction { heard.note($0.name) }
    let item = ItemEvent(surface: "s1", id: "main.0", item: .string("a"))

    #expect(message.receive(DescribedEvent(wire: .activate(item))) == .ignored)
    #expect(message.receive(DescribedEvent(wire: .select(item))) == .ignored)
    #expect(message.receive(DescribedEvent(wire: act("select"))) == .handled)

    expectNoDifference(heard.calls, ["select"])
  }

  @Test
  func `a search panel hears its own acts`() throws {
    let heard = Heard()
    let sheet = picker(heard)

    let events: [Event] = [
      act("clear"), act("close"), act("scope", value: .string("open")),
      act("tab", value: .string("tags")), act("strip", value: .string("dirty")),
      act("toggle", value: .string("dirty")), act("toggle", value: .string("src")),
      act("delete"),
    ]
    for event in events {
      #expect(try deliver(event, to: sheet) == .handled)
    }

    expectNoDifference(
      heard.calls,
      [
        "action clear", "close", "scope open", "tab tags", "toggle dirty",
        "toggle dirty", "toggle src", "action delete",
      ])
  }

  @Test
  func `a search panel that asks takes ok, cancel and the question's act`() throws {
    let heard = Heard()
    // The question's act is also an action's id: it answers the question first.
    let named = picker(heard).confirm(SearchPanelConfirm("Delete?", action: "delete"))
    let unnamed = picker(heard).confirm(SearchPanelConfirm("Delete?"))

    #expect(try deliver(act("ok"), to: named) == .handled)
    #expect(try deliver(act("cancel"), to: named) == .handled)
    #expect(try deliver(act("delete"), to: named) == .handled)
    #expect(try deliver(act("confirm"), to: unnamed) == .handled)

    expectNoDifference(
      heard.calls, ["action ok", "action cancel", "action ok", "action ok"])
  }

  @Test
  func `a search panel ignores an act that names nothing it holds`() throws {
    let heard = Heard()
    let sheet = picker(heard)

    let events: [Event] = [
      act("ok"), act("cancel"), act("confirm"), act("save"),
      act("scope", value: .string("shut")), act("tab"),
      act("strip", value: .string("main")), act("toggle", value: .string("main")),
    ]
    for event in events {
      #expect(try deliver(event, to: sheet) == .ignored)
    }

    expectNoDifference(heard.calls, [])
  }

  @Test
  func `a menu runs the enabled row a terminal names, open or not`() throws {
    let heard = Heard()

    for isOpen in [false, true] {
      // The space below the trigger is where the open menu goes.
      let menu = VStack {
        Menu("Run", items: rows)
          .open(isOpen)
          .onAction { id, _ in heard.note(id) }
          .onToggle { heard.note("open", $0) }
        Spacer()
      }
      #expect(try deliver(act("logs"), to: menu) == .handled)
      #expect(try deliver(act("copy"), to: menu) == .handled)
      for id in ["stop", "more", "gone"] {
        #expect(try deliver(act(id), to: menu) == .ignored)
      }
    }

    expectNoDifference(
      heard.calls, ["logs", "copy", "logs", "open false", "copy", "open false"])
  }

  @Test
  func `a menu bar runs the row a terminal names in the menu it names`() throws {
    let heard = Heard()

    for open in [nil, "file"] {
      let menuBar = MenuBar([
        MenuBarMenu("File", id: "file", items: rows),
        MenuBarMenu("Edit", id: "edit", items: [MenuItem(act: "undo", label: "Undo")]),
      ])
      .open(Binding(get: { open }, set: { heard.note("open", $0 ?? "nil") }))
      .onAction { heard.note($0) }
      #expect(try deliver(act("logs", item: "file"), to: menuBar) == .handled)
      #expect(try deliver(act("undo", item: "edit"), to: menuBar) == .handled)
      for event in [
        act("logs"), act("logs", item: "edit"), act("stop", item: "file"),
      ] {
        #expect(try deliver(event, to: menuBar) == .ignored)
      }
    }

    expectNoDifference(
      heard.calls, ["logs", "undo", "logs", "open nil", "undo"])
  }

  @Test
  func `a field's button named cut leaves the selected text`() throws {
    let heard = Heard()
    let buttons = [EditorButton("cut", text: "Cut")]
    let editor = Editor(text: "Ahoy").buttons(buttons)
      .onChange { heard.note("change", $0) }
      .onAction { heard.note($0.name) }
    let input = Input(text: "Ahoy").buttons(buttons)
      .onChange { heard.note("change", $0) }
      .onAction { heard.note($0.name) }

    try cutSelected(in: editor, role: "editor")
    try cutSelected(in: input, role: "input")

    expectNoDifference(heard.calls, ["cut", "cut"])
  }

  @Test
  func `a message hears its button named change`() throws {
    let heard = Heard()
    let message = Message { Text("Done.") }
      .actions([IconAct("change")])
      .onAction { heard.note($0.name) }

    #expect(try deliver(act("change"), to: message) == .handled)

    expectNoDifference(heard.calls, ["change"])
  }

  private func picker(_ heard: Heard) -> SearchPanelControl<EmptyView> {
    SearchPanelControl(
      items: [
        SearchPanelRow("src", id: "src").depth(0).open(),
        SearchPanelRow("main", id: "main").depth(1),
      ],
      selection: "main"
    )
    .scopes([
      SearchPanelScopeRecord("All", id: "all"),
      SearchPanelScopeRecord("Open", id: "open"),
    ])
    .tabs([
      SearchPanelTabRecord("Files", id: "files"),
      SearchPanelTabRecord("Tags", id: "tags"),
    ])
    .layout(.tree)
    .strip(SearchPanelStrip(items: [SearchPanelStripItem("Dirty", id: "dirty")]))
    .actions([SearchPanelButton("Delete", id: "delete")])
    .onAction { heard.note("action", $0) }
    .onClose { heard.note("close") }
    .onScope { heard.note("scope", $0) }
    .onTab { heard.note("tab", $0) }
    .onToggle { heard.note("toggle", $0) }
  }

  /// Selects all of the field `view`, then presses its button named `cut`.
  private func cutSelected(in view: some View, role: String) throws {
    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 20))
    graph.layoutIfNeeded()
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == role })
    let selection = DescribedEvent(name: "select", value: .name("textStart"))
    #expect(
      try Step.deliver(
        selection, to: node.identity, graph: graph, isolation: MainActor.shared)
        == .handled)
    graph.layoutIfNeeded()
    let surface = SurfaceWalk().view(of: graph.describedNodes())
    #expect(
      try surface.deliver(
        act("cut"), to: "main.0", graph: graph, isolation: MainActor.shared)
        == .handled)
  }

  private func act(
    _ act: String, value: TernWire.JSONValue? = nil, item: String? = nil
  ) -> Event {
    .action(
      ActionEvent(surface: "s1", id: "main.0", act: act, value: value, item: item))
  }

  /// Sends `event` to `view` as the terminal's event for the node the frame numbered it.
  private func deliver(_ event: Event, to view: some View) throws -> EventDisposition {
    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 20))
    graph.layoutIfNeeded()
    let surface = SurfaceWalk().view(of: graph.describedNodes())
    return try surface.deliver(
      event, to: "main.0", graph: graph, isolation: MainActor.shared)
  }
}
