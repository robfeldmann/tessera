import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let enter = listKey(.enter)
private let yes = listKey("y")
private let escape = listKey(.escape)
private let up = listKey(.up)
private let down = listKey(.down)
/// The key of the action that asks a question.
private let ask = InputEvent.key(Key(code: .character("d"), modifiers: .control))

private func chord(_ code: KeyCode, _ modifiers: Modifiers) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func type(_ text: String) -> [InputEvent] {
  text.map { listKey($0) }
}

private func wheel(_ direction: MouseScrollDirection, column: Int, row: Int) -> InputEvent
{
  .mouse(
    MouseEvent(
      kind: .scroll(direction), position: TerminalPosition(column: column, row: row)))
}

/// A press at `column` and `row` of the screen, and its release there.
private func click(column: Int, row: Int) -> [InputEvent] {
  let position = TerminalPosition(column: column, row: row)
  return [
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
  ]
}

/// A picker over a line of text, the program holding what the picker shows and what it was
/// told.
@MainActor
private final class SearchPanelApp: @MainActor Application {
  typealias Change = (SearchPanelControl<EmptyView>, SearchPanelApp) ->
    SearchPanelControl<EmptyView>

  private let change: Change
  /// Whether the program takes the rows a person selects and the answers to its question.
  var answers = true
  var selection: String?
  var query: String?
  /// The rows the program says are left for a query, by the query.
  var matches: [String: [String]] = [:]
  var isShown = true
  var isConfirming = false
  var activation = RowActivation.secondPress
  var isBold = false
  /// The words of the program once a row other than the first is selected.
  var laterWording = Wording()
  private(set) var reports: [String] = []
  /// The keys the picker left to the program.
  private(set) var passed: [InputEvent] = []
  var ids: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("page")
      Button("Behind") { self.reports.append("behind") }
      if isShown {
        change(
          SearchPanelControl(items: items, selection: selection)
            .size(.md).query(query).placeholder("Find…")
            .onEdit {
              self.reports.append("edit \($0) \($1)")
              if self.query != nil {
                self.query = $0
              }
            }
            .onSelect {
              self.reports.append("select \($0)")
              if self.answers {
                self.selection = $0
              }
            }
            .onActivate { self.reports.append("activate \($0)") }
            .onAction {
              self.reports.append("action \($0)")
              if self.answers, ["cancel", "ok", "remove"].contains($0) {
                self.isConfirming = $0 == "remove"
              }
            }
            .onClose { self.reports.append("close") },
          self)
      }
      Spacer()
    }.rowActivates(on: activation).bold(isBold)
      .wording(selection == "ant" ? Wording() : laterWording)
  }

  private var items: [SearchPanelRow] {
    let shown = query.flatMap { matches[$0] } ?? ids
    return shown.map { SearchPanelRow(Spans(stringLiteral: $0), id: $0) }
  }

  init(
    _ ids: [String] = ["ant", "bee", "cat"], selection: String? = "ant",
    _ change: @escaping Change = { picker, _ in picker }
  ) {
    self.ids = ids
    self.selection = selection
    self.change = change
  }

  func apply(_ event: InputEvent) {
    if case .key = event {
      passed.append(event)
    }
  }
}

private let cancelAndUse = [
  SearchPanelButton("Cancel", id: "cancel").keyboardShortcut("esc"),
  SearchPanelButton("Use", id: "use").keyboardShortcut("enter").primary(),
]

/// Ids `r0`, `r1` and on, `count` of them.
private func many(_ count: Int) -> [String] {
  (0..<count).map { "r\($0)" }
}

/// The screen `app` shows after `events`, 40 by 14 unless `size` says another.
@MainActor
private func show(
  _ app: SearchPanelApp, size: TerminalSize = TerminalSize(columns: 40, rows: 14),
  _ events: [InputEvent] = []
) async throws -> ScreenGrid {
  try await listScreen(of: { app }, columns: size.columns, rows: size.rows, keys: events)
}

/// The screen of `app` when `change` was made to it between `keys` and `last`.
@MainActor
private func screens(
  of app: SearchPanelApp, _ keys: [InputEvent],
  then change: @escaping @MainActor () -> Void, _ last: [InputEvent] = []
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { app }
  var screen: ScreenGrid?
  try await registry.withHeadlessHost(
    "view", at: .custom(TerminalSize(columns: 40, rows: 14)), terminal: listProbe
  ) { host in
    for key in keys {
      try await host.send(key, queued: [])
    }
    change()
    try await host.send(.resize(TerminalSize(columns: 41, rows: 14)), queued: [])
    for key in last {
      try await host.send(key, queued: [])
    }
    screen = host.screen
  }
  return try #require(screen)
}

// The sheet of a `SearchPanelApp` is 40 columns wide from row 2: the query on row 3, the rows
// from row 5.

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel keys` {
  @Test
  func `the query takes the style the picker inherits`() async throws {
    let app = SearchPanelApp()
    app.isBold = true
    let screen = try await show(app, [listKey("q")])

    // The first `q` is the query's; the line that finds no row repeats it.
    #expect(styles(of: "q", in: screen).first?.contains("bold") == true)
  }

  @Test
  func `a number column is measured again when the program's marks change`() async throws
  {
    let app = SearchPanelApp { picker, _ in
      var picker = picker
      picker.items = [
        SearchPanelRow("ant", id: "ant").facts(["n": 1.25]),
        SearchPanelRow("bee", id: "bee").facts(["n": 42.5]),
      ]
      return picker.columns([SearchPanelColumnRecord(id: "n", head: "n", format: .num)])
    }
    app.laterWording.decimalSeparator = " dot "
    let screen = try await show(app, [down])

    let drawn = screen.textRows.joined(separator: "\n")
    #expect(drawn.contains("1 dot 3"))
    #expect(drawn.contains("42 dot 5"))
  }

  @Test
  func `an arrow reports the next row and stops at the ends`() async throws {
    let app = SearchPanelApp()
    _ = try await show(app, [up, down, down, down])

    #expect(app.reports == ["select bee", "select cat"])
  }

  @Test
  func `an arrow skips headers and stops on a disabled row`() async throws {
    let app = SearchPanelApp(["ant", "bee", "cat"]) { picker, _ in
      var picker = picker
      picker.items = [
        SearchPanelRow("ant", id: "ant"), SearchPanelRow("bee", id: "bee").disabled(),
        SearchPanelRow("cat", id: "cat"),
      ]
      return picker.order([
        .group("a", label: "A"), "ant", .group("b", label: "B"), "bee", "cat",
      ])
    }
    _ = try await show(app, [down, enter, down, enter])

    #expect(app.reports == ["select bee", "select cat", "activate cat"])
  }

  @Test
  func `arrows go on from the row last reported while the program has not answered`()
    async throws
  {
    let app = SearchPanelApp()
    app.answers = false
    let screen = try await show(app, [down, down, enter])

    #expect(app.reports == ["select bee", "select cat", "activate cat"])
    #expect(screen.textRows[5].contains("▌ ant"))
  }

  @Test
  func `a page key moves by the rows in sight, and Control with End to the last`()
    async throws
  {
    let app = SearchPanelApp(many(40), selection: "r0")
    _ = try await show(
      app,
      [
        listKey(.pageDown), chord(.end, .control), listKey(.pageUp),
        chord(.home, .control),
      ])

    // Rows 5 to 11 of the screen, over the ring and the row of the page under it.
    #expect(app.reports == ["select r7", "select r39", "select r32", "select r0"])
  }

  @Test
  func `End goes to the last row only where no query takes it`() async throws {
    let typing = SearchPanelApp()
    _ = try await show(typing, [listKey(.end)])
    #expect(typing.reports.isEmpty)

    let plain = SearchPanelApp { picker, _ in
      var picker = picker
      picker.placeholder = nil
      return picker
    }
    _ = try await show(plain, [listKey(.end), listKey(.home)])
    #expect(plain.reports == ["select cat", "select ant"])
  }

  @Test
  func `Enter activates the selected row`() async throws {
    let app = SearchPanelApp()
    _ = try await show(app, [down, enter])

    #expect(app.reports == ["select bee", "activate bee"])
  }

  @Test
  func `an action bound to Enter is reported in place of the row, not on a disabled one`()
    async throws
  {
    let app = SearchPanelApp { picker, _ in
      var picker = picker
      picker.items = [
        SearchPanelRow("ant", id: "ant"), SearchPanelRow("bee", id: "bee").disabled(),
      ]
      return picker.actions(cancelAndUse)
    }
    _ = try await show(app, [enter, down, enter])

    #expect(app.reports == ["action use", "select bee"])
  }

  @Test
  func `Enter does nothing to a row that is loading and still retries an error`()
    async throws
  {
    let loading = SearchPanelApp { picker, _ in
      picker.state(.loading).actions(cancelAndUse)
    }
    _ = try await show(loading, [enter])
    #expect(loading.reports.isEmpty)

    let failed = SearchPanelApp { picker, _ in
      picker.state(.failed).actions([
        SearchPanelButton("Retry", id: "retry").keyboardShortcut("enter").primary()
      ])
    }
    _ = try await show(failed, [enter])
    #expect(failed.reports == ["action retry"])
  }

  @Test
  func `a letter is an action's key only where no query takes it`() async throws {
    let add = [
      SearchPanelButton("Add", id: "add").keyboardShortcut("n"),
      SearchPanelButton("Sync", id: "sync").keyboardShortcut("ctrl", "s"),
    ]
    let keys = [listKey("n"), chord(.character("s"), .control)]
    let typing = SearchPanelApp { picker, _ in picker.actions(add) }
    _ = try await show(typing, keys)
    #expect(typing.reports == ["edit n 1", "action sync"])

    let plain = SearchPanelApp { picker, _ in
      var picker = picker.actions(add)
      picker.placeholder = nil
      return picker
    }
    _ = try await show(plain, keys)
    #expect(plain.reports == ["action add", "action sync"])
  }

  @Test
  func `the sheet keeps every key but Control-C from the page and the program`()
    async throws
  {
    let app = SearchPanelApp()
    _ = try await show(
      app,
      [
        listKey(.tab), listKey(.function(5)), chord(.character("x"), .alt),
        chord(.character("c"), .control),
      ])

    #expect(app.reports.isEmpty)
    #expect(app.passed == [chord(.character("c"), .control)])
  }

  @Test
  func `Escape closes the sheet at once and says so`() async throws {
    let app = SearchPanelApp()
    let screen = try await show(app, [escape])
    #expect(app.reports == ["close"])
    #expect(!screen.textRows.contains { $0.contains("ant") })

    let bound = SearchPanelApp { picker, _ in picker.actions(cancelAndUse) }
    let closed = try await show(bound, [escape])
    #expect(bound.reports == ["action cancel"])
    #expect(!closed.textRows.contains { $0.contains("ant") })
  }

  @Test
  func `a question takes its own keys and keeps every other key`() async throws {
    let app = SearchPanelApp { picker, app in
      app.isConfirming ? picker.confirm(SearchPanelConfirm("Remove?")) : picker
    }
    app.isConfirming = true
    app.answers = false
    let screen = try await show(app, [down, listKey("x"), yes, escape])

    #expect(app.reports == ["select ant", "action ok", "action cancel"])
    #expect(screen.textRows[5].contains("Remove?"))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel question` {
  /// A picker that asks about the row that is selected as it opens.
  private func asking(_ ids: [String], selection: String?) -> SearchPanelApp {
    let app = SearchPanelApp(ids, selection: selection) { picker, app in
      app.isConfirming ? picker.confirm(SearchPanelConfirm("Remove?")) : picker
    }
    app.isConfirming = true
    return app
  }

  /// A picker whose `ctrl-d` asks about the selected row, and whose `ctrl-r` does not.
  private func remover(
    _ ids: [String], selection: String, namesRow: Bool = true
  ) -> SearchPanelApp {
    SearchPanelApp(ids, selection: selection) { picker, app in
      let row = namesRow ? app.selection ?? "" : "it"
      let rows = app.query == nil ? picker : picker.total(9)
      let picker = rows.actions([
        SearchPanelButton("Remove", id: "remove").keyboardShortcut("ctrl", "d"),
        SearchPanelButton("Refresh", id: "refresh").keyboardShortcut("ctrl", "r"),
      ])
      return app.isConfirming
        ? picker.confirm(SearchPanelConfirm("Remove \(row)?")) : picker
    }
  }

  @Test
  func `a question whose row goes is cancelled before the next event`() async throws {
    let moves = [
      (down, ["select dog", "activate dog"]), (enter, ["activate cat", "activate cat"]),
    ]
    for namesRow in [true, false] {
      for (first, reports) in moves {
        let app = remover(
          ["ant", "bee", "cat", "dog"], selection: "bee", namesRow: namesRow)
        let screen = try await screens(
          of: app, [ask], then: { app.ids = ["ant", "cat", "dog"] }, [first, enter])
        #expect(!screen.textRows.contains { $0.contains("Remove ") && $0.contains("?") })
        #expect(
          app.reports == ["action remove", "action cancel", "select cat"] + reports)
      }
    }

    let empty = asking([], selection: nil)
    _ = try await show(empty, [escape])
    #expect(empty.reports == ["action cancel", "close"])
  }

  @Test
  func `only the action that asks asks again when a row went`() async throws {
    for (key, then, reports) in [
      (chord(.character("r"), .control), enter, ["action refresh", "activate cat"]),
      (ask, yes, ["action remove", "select cat", "action ok"]),
    ] {
      let app = remover(["ant", "bee", "cat"], selection: "bee", namesRow: false)
      _ = try await screens(
        of: app, [ask], then: { app.ids = ["ant", "cat"] }, [key, then])
      #expect(app.reports == ["action remove", "action cancel", "select cat"] + reports)
    }
  }

  @Test
  func `a program that has not taken the cancel yet gets no answer for another row`()
    async throws
  {
    let app = asking(["ant", "bee", "cat", "dog"], selection: "bee")
    app.answers = false
    let screen = try await screens(
      of: app, [], then: { app.ids = ["ant", "cat", "dog"] }, [down, enter])
    #expect(!screen.textRows.contains { $0.contains("Remove?") })
    #expect(
      app.reports == ["action cancel", "select cat", "select dog", "activate dog"])
  }

  @Test
  func `a question ends the wait for the rows of a query`() async throws {
    let app = remover(["ant", "bee", "cat", "dog"], selection: "cat")
    app.query = ""
    _ = try await screens(
      of: app, type("x") + [ask], then: { app.ids = ["ant", "bee", "cat"] }, [yes])
    #expect(app.reports == ["edit x 1", "action remove", "select cat", "action ok"])
    #expect(app.selection == "cat")
  }

  @Test
  func `a question about a row out of sight scrolls to it`() async throws {
    let app = remover(many(40), selection: "r0")
    let away = Array(repeating: wheel(.down, column: 9, row: 6), count: 4)
    let screen = try await show(app, away + [ask])
    #expect(screen.textRows.contains { $0.contains("Remove r0?") })
  }

  @Test
  func `Enter answers only a question in sight`() async throws {
    let app = asking(many(40), selection: "r0")
    let away = Array(repeating: wheel(.down, column: 9, row: 6), count: 4)
    let screen = try await show(app, away + [enter])
    #expect(!screen.textRows.contains { $0.contains("Remove?") })
    #expect(app.reports.isEmpty)

    let back = Array(repeating: wheel(.up, column: 9, row: 6), count: 4)
    _ = try await show(app, away + back + [enter])
    #expect(app.reports == ["action cancel"])
  }

  @Test
  func `a question stays on its row while others are pressed`() async throws {
    let app = asking(["ant", "bee", "cat"], selection: "bee")
    let screen = try await show(app, click(column: 9, row: 7))
    #expect(app.reports.isEmpty)
    #expect(screen.textRows[6].contains("Remove?"))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel query` {
  @Test
  func `a sheet that matches by itself lists the matches and selects the first`()
    async throws
  {
    let app = SearchPanelApp(["ant", "bee", "Beetle"])
    let screen = try await show(app, type("bE"))

    #expect(app.reports == ["edit b 1", "select bee", "edit bE 2"])
    #expect(screen.textRows[3].contains("2 of 3"))
    #expect(screen.textRows[5].contains("▌ bee"))
    #expect(screen.textRows[6].contains("Beetle"))
  }

  @Test
  func `a sheet that matches by itself selects by the query as it is typed`()
    async throws
  {
    let app = SearchPanelApp(["ant", "bee", "cat"])
    app.query = ""
    _ = try await show(app, type("c"))

    #expect(app.reports == ["edit c 1", "select cat"])
  }

  @Test
  func `a paste goes into the query`() async throws {
    let app = SearchPanelApp()
    _ = try await show(app, [.paste("be")])

    #expect(app.reports == ["edit be 2", "select bee"])
  }

  @Test
  func `a sheet the program matches for lists what it is sent, its first row selected`()
    async throws
  {
    let app = SearchPanelApp { picker, _ in picker.total(9) }
    app.query = ""
    app.matches = ["c": ["cat", "ant"]]
    let screen = try await show(app, type("c"))
    #expect(app.reports == ["edit c 1"])
    #expect(screen.textRows[3].contains("2 of 9"))
    #expect(screen.textRows[5].contains("▌ cat"))

    // What was selected in place of the program's is reported with the next event.
    app.query = ""
    app.selection = "ant"
    _ = try await show(app, type("c") + [enter])
    #expect(app.reports.suffix(3) == ["edit c 1", "select cat", "activate cat"])
  }

  @Test
  func `the row an arrow moves to is drawn in place of the first match`() async throws {
    let app = SearchPanelApp(selection: "bee") { picker, _ in picker.total(9) }
    app.query = ""
    app.matches = ["e": ["eel", "bee", "hen"]]
    let screen = try await show(app, type("e") + [down])

    #expect(app.reports == ["edit e 1", "select eel", "select bee"])
    #expect(screen.textRows[6].contains("▌ bee"))
    #expect(!screen.textRows[5].contains("▌"))
  }

  @Test
  func `rows that come once a query is answered leave the selection`() async throws {
    let app = SearchPanelApp(selection: "cat") { picker, _ in picker.total(9) }
    app.query = ""
    let live = try await screens(
      of: app, type("x")
    ) { app.matches = ["x": ["ant", "bee", "cat", "dog"]] }
    #expect(live.textRows[7].contains("▌ cat"))

    // A program that asks elsewhere says the query first and the rows after it.
    app.query = ""
    app.matches = [:]
    let late = try await screens(
      of: app, type("x")
    ) { app.matches = ["x": ["cow", "cat"]] }
    #expect(late.textRows[5].contains("▌ cow"))
  }

  @Test
  func `the first match stays selected when the program's row comes after it`()
    async throws
  {
    let app = SearchPanelApp(selection: "bee") { picker, _ in picker.total(9) }
    app.query = ""
    app.matches = ["e": ["eel"]]
    let screen = try await screens(
      of: app, type("e")
    ) { app.matches = ["e": ["eel", "bee"]] }
    #expect(screen.textRows[5].contains("▌ eel"))
    #expect(!screen.textRows[6].contains("▌"))
  }

  @Test
  func `the sheet keeps its height while the query leaves fewer rows`() async throws {
    let app = SearchPanelApp(many(5), selection: "r0")
    let before = try await show(app)
    let after = try await show(app, type("r3"))

    let bottom = before.textRows.firstIndex { $0.contains("╰") }
    #expect(bottom == 10)
    #expect(after.textRows.firstIndex { $0.contains("╰") } == bottom)
  }

  @Test
  func `Clear search empties the query and says so`() async throws {
    let app = SearchPanelApp()
    let screen = try await show(app, type("zz"))
    let row = try #require(screen.textRows.firstIndex { $0.contains("Clear search") })
    let column = try #require(
      Array(screen.textRows[row]).firstIndex(of: "C"))
    let cleared = try await show(app, type("zz") + click(column: column, row: row))

    #expect(app.reports.suffix(2) == ["action clear", "edit  0"])
    #expect(cleared.textRows[5].contains("ant"))
  }

  @Test
  func `undo takes back what was typed into the query, and Clear search`() async throws {
    let undo = InputEvent.key(
      Key(code: .character("z"), modifiers: [.control, .shift]))
    let app = SearchPanelApp()
    let screen = try await show(app, type("zz"))
    let row = try #require(screen.textRows.firstIndex { $0.contains("Clear search") })
    let column = try #require(
      Array(screen.textRows[row]).firstIndex(of: "C"))
    _ = try await show(
      app, type("zz") + click(column: column, row: row) + [undo, undo, undo])

    #expect(app.reports.suffix(4) == ["action clear", "edit  0", "edit zz 2", "edit  0"])
    // A sheet takes every key, so the one with nothing to take back goes no further.
    #expect(app.passed.isEmpty)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel rows` {
  @Test
  func `the row after one that went is selected, and the last when none is after it`()
    async throws
  {
    let app = SearchPanelApp(selection: "bee")
    app.query = ""
    app.matches = ["": ["ant", "bee", "cat"]]
    let screen = try await screens(
      of: app, [],
      then: { app.matches = ["": ["ant", "cat"]] }, [down])
    #expect(screen.textRows[6].contains("▌ cat"))
    #expect(app.reports == ["select cat"])
  }

  @Test
  func `the next match is selected when a row goes under the sheet's own query`()
    async throws
  {
    let app = SearchPanelApp(["ant", "bee", "bat"])
    let screen = try await screens(
      of: app, type("b"), then: { app.ids = ["ant", "bat"] }, [enter])
    #expect(screen.textRows[5].contains("▌ bat"))
    #expect(app.reports == ["edit b 1", "select bee", "select bat", "activate bat"])
  }

  @Test
  func `a low sheet stays where it is while a query leaves fewer rows`() async throws {
    let app = SearchPanelApp(["ant", "bee", "bat", "cow", "dog"])
    let size = TerminalSize(columns: 40, rows: 8)
    let open = try await show(app, size: size)
    let typed = try await show(app, size: size, type("cow"))
    #expect(
      open.textRows.map { $0.contains("esc") }
        == typed.textRows.map { $0.contains("esc") })
  }

  @Test
  func `a low window gives up the heads and the page around the sheet before a row`()
    async throws
  {
    let app = SearchPanelApp { picker, _ in
      picker.size(.lg).order([.group("pets", label: "Pets"), "ant", "bee", "cat"])
    }
    for (rows, showsHead, top) in [(10, true, 1), (9, false, 1), (7, false, 0)] {
      let screen = try await show(app, size: TerminalSize(columns: 40, rows: rows))
      #expect(app.ids.allSatisfy { id in screen.textRows.contains { $0.contains(id) } })
      #expect(screen.textRows.contains { $0.contains("Pets") } == showsHead)
      #expect(screen.textRows.firstIndex { $0.contains("esc") } == top)
    }
  }

  @Test
  func `the selected row stays on its line when rows come over it`() async throws {
    let app = SearchPanelApp(selection: "r20")
    app.query = ""
    app.matches = ["": many(40)]
    let line = { (screen: ScreenGrid) in
      screen.textRows.firstIndex { $0.contains("▌ r20") }
    }
    let before = try await show(app)
    let after = try await screens(
      of: app, []
    ) { app.matches = ["": ["new", "newer"] + many(40)] }

    #expect(line(before) != nil)
    #expect(line(after) == line(before))
  }

  @Test
  func `another picker after a closed one is open`() async throws {
    let app = SearchPanelApp()
    let closed = try await screens(of: app, [escape]) { app.selection = "bee" }
    #expect(!closed.textRows.contains { $0.contains("ant") })

    app.isShown = false
    let shown = try await screens(of: app, []) { app.isShown = true }
    #expect(shown.textRows.contains { $0.contains("ant") })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel pointer` {
  @Test
  func `a press selects a row and the second press activates it`() async throws {
    let app = SearchPanelApp()
    _ = try await show(app, click(column: 9, row: 6))
    #expect(app.reports == ["select bee"])

    var picker = SearchPanelControl(items: [
      SearchPanelRow("ant", id: "ant"), SearchPanelRow("bee", id: "bee"),
    ])
    picker.reconcile(&picker.viewState, isFocused: false)
    let press = PointerEvent(
      kind: .press(.left), position: TerminalPosition(column: 9, row: 2),
      size: TerminalSize(columns: 40, rows: 5), clickCount: 2, charset: .unicode)
    #expect(
      SearchPanelRing(picker.face, preview: EmptyView()).describedEvent(for: press)
        == SearchPanelEvent.activate("bee").described)
  }

  @Test
  func `a press that activates does what Enter does`() async throws {
    /// What a press on the second row and another on it report.
    func reports(_ actions: [SearchPanelButton]) -> [String] {
      var reports: [String] = []
      let picker = SearchPanelControl(
        items: [SearchPanelRow("ant", id: "ant"), SearchPanelRow("bee", id: "bee")],
        selection: "ant"
      )
      .actions(actions).onSelect { reports.append("select \($0)") }
      .onActivate { reports.append("activate \($0)") }
      .onAction { reports.append("action \($0)") }
      var state = SearchPanelViewState()
      picker.reconcile(&state, isFocused: true)
      for event in [SearchPanelEvent.select("bee"), .activate("bee")] {
        _ = picker.receive(event.described, state: &state)
      }
      return reports
    }
    #expect(reports([]) == ["select bee", "activate bee"])
    #expect(reports(cancelAndUse) == ["select bee", "action use"])
    #expect(
      reports([SearchPanelButton("Use", id: "use").keyboardShortcut("enter").disabled()])
        == ["select bee"])
    #expect(
      reports([
        SearchPanelButton("Pause", id: "pause").keyboardShortcut("enter").disabled(),
        SearchPanelButton("Run", id: "run").keyboardShortcut("enter"),
      ]) == ["select bee", "action run"])

    let phone = SearchPanelApp { picker, _ in picker.actions(cancelAndUse) }
    phone.activation = .firstPress
    _ = try await show(phone, click(column: 9, row: 6))
    #expect(phone.reports == ["select bee", "action use"])
  }

  @Test
  func `on a phone the release of the first press activates, on the same row only`()
    async throws
  {
    let app = SearchPanelApp()
    app.activation = .firstPress
    _ = try await show(app, click(column: 9, row: 6))
    #expect(app.reports == ["select bee", "activate bee"])

    let slid = SearchPanelApp()
    slid.activation = .firstPress
    let keys = [click(column: 9, row: 6)[0], click(column: 9, row: 7)[1]]
    _ = try await show(slid, keys)
    #expect(slid.reports == ["select bee"])
  }

  @Test
  func `a press on a disabled row selects it and never activates it`() async throws {
    let app = SearchPanelApp { picker, _ in
      var picker = picker
      picker.items = [
        SearchPanelRow("ant", id: "ant"), SearchPanelRow("bee", id: "bee").disabled(),
      ]
      return picker
    }
    _ = try await show(app, click(column: 9, row: 6) + click(column: 9, row: 6))

    #expect(app.reports == ["select bee"])
  }

  @Test
  func `the wheel scrolls the rows and leaves the selection`() async throws {
    let app = SearchPanelApp(many(40), selection: "r0")
    let screen = try await show(app, [wheel(.down, column: 9, row: 6)])
    #expect(app.reports.isEmpty)
    #expect(screen.textRows[5].contains("r3"))

    let outside = try await show(app, [wheel(.down, column: 9, row: 0)])
    #expect(outside.textRows[5].contains("r0"))
  }

  @Test
  func `a button acts when it is let go where it was pressed`() async throws {
    let app = SearchPanelApp { picker, _ in picker.actions(cancelAndUse) }
    let screen = try await show(app)
    let row = try #require(screen.textRows.firstIndex { $0.contains("Use") })
    let use = try #require(Array(screen.textRows[row]).firstIndex(of: "U"))
    _ = try await show(app, click(column: use, row: row))
    #expect(app.reports == ["action use"])

    _ = try await show(
      app, [click(column: use, row: row)[0], click(column: use, row: row - 1)[1]])
    #expect(app.reports == ["action use"])
  }

  @Test
  func `a press outside closes the sheet and goes no further`() async throws {
    let app = SearchPanelApp()
    let screen = try await show(app, click(column: 3, row: 1))

    #expect(app.reports == ["close"])
    #expect(!screen.textRows.contains { $0.contains("ant") })
  }

  @Test
  func `esc in the head closes the sheet`() async throws {
    let app = SearchPanelApp { picker, _ in picker.title("Pets") }
    let screen = try await show(app)
    let column = try #require(screen.textRows[2].range(of: "esc")).lowerBound
    let offset = screen.textRows[2].distance(
      from: screen.textRows[2].startIndex, to: column)
    _ = try await show(app, click(column: offset, row: 2))

    #expect(app.reports == ["close"])
  }

  @Test
  func `the head shows esc where no button that works does`() async throws {
    for (isDisabled, count) in [(false, 0), (true, 1)] {
      let app = SearchPanelApp { picker, _ in
        var close = SearchPanelButton("Leave", id: "leave").keyboardShortcut("esc")
        if isDisabled {
          close = close.disabled(reason: "Saving")
        }
        return picker.title("Pets").actions([close])
      }
      let screen = try await show(app)
      #expect(screen.textRows[2].components(separatedBy: "esc").count - 1 == count)
    }
  }

  @Test
  func `a press in the query puts the caret there`() async throws {
    let app = SearchPanelApp()
    app.query = "ant"
    let screen = try await show(app, click(column: 3, row: 3))

    #expect(screen.cursor == TerminalPosition(column: 3, row: 3))
  }
}
