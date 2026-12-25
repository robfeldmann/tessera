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
  @Test
  func `a table hears a row's button, the bar's, its picks and a sort`() throws {
    let heard = Heard()
    let table = Table(
      columns: [TableColumn("name", head: "Name", grow: 1, sortable: true)],
      rows: [
        TableRow("r1", cells: ["name": "one"]), TableRow("r2", cells: ["name": "two"]),
      ]
    )
    .multi()
    .onAction { act, rows in heard.note(act.name, rows) }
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
    let editor = Editor("Ahoy")
      .buttons([EditorButton("send", text: "Send")])
      .onAction { heard.note($0.name) }

    #expect(try deliver(act("send"), to: editor) == .handled)

    expectNoDifference(heard.calls, ["send"])
  }

  @Test
  func `an input hears its clear button`() throws {
    let heard = Heard()
    let input = Input("Ahoy").clear().onAction { heard.note($0.name) }

    #expect(try deliver(act("clear"), to: input) == .handled)

    expectNoDifference(heard.calls, ["clear"])
  }

  @Test
  func `a code hears a press on one of its cells`() throws {
    let heard = Heard()
    let otp = Otp("12", length: 6).onAction { act, cell in heard.note(act.name, cell) }

    #expect(try deliver(act("focus", value: .integer(1)), to: otp) == .handled)

    expectNoDifference(heard.calls, ["focus 1"])
  }

  @Test
  func `a pager hears its more row`() throws {
    let heard = Heard()
    let pager = Pager(total: 90, size: 10)
      .variant(.more)
      .onMore { heard.note("more") }

    #expect(try deliver(act("more"), to: pager) == .handled)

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
  func `a picker sheet hears a button of its bar`() throws {
    let heard = Heard()
    let sheet = PickerSheet(items: [PickerSheetItem("Ant", id: "ant")], selection: "ant")
      .actions([PickerSheetAction("Delete", id: "delete")])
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
