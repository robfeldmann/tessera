import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let enter = listKey(.enter)
private let escape = listKey(.escape)
private let up = listKey(.up)
private let down = listKey(.down)
private let left = listKey(.left)
private let right = listKey(.right)
private let tab = listKey(.tab)
private let shiftTab = InputEvent.key(Key(code: .tab, modifiers: .shift))
private let space = listKey(" ")

private let wide = TerminalSize(columns: 120, rows: 22)
private let narrow = TerminalSize(columns: 80, rows: 22)

/// A picker whose preview holds two views.
@MainActor
private final class TwoViewPreviewApp: @MainActor Application {
  var body: some View {
    SearchPanelControl(items: [SearchPanelRow("ant", id: "ant")], selection: "ant") {
      TextRows("the title")
      TextRows("the body")
    }
    .preview(.side)
  }

  func apply(_ event: InputEvent) {}
}

/// A picker with every part around its rows, the program taking what it is told.
@MainActor
private final class PartsApp: @MainActor Application {
  typealias Shown = SearchPanelControl<TupleView<TextRows>>
  typealias Change = (Shown, PartsApp) -> Shown

  private let change: Change
  var selection: String? = "ant"
  var scope: String? = "week"
  var tab: String? = "new"
  var isSlowOn = false
  var isLibraryOpen = true
  /// The number each tab of ``countedTabs()`` shows.
  var tabCount = 9
  /// How many tabs ``countedTabs()`` has.
  var tabTotal = 6
  /// The scope of ``switchableScopes()`` that the program has turned off.
  var disabledScope: String?
  /// The tab the program no longer has among them.
  var removedTab: String?
  /// The chips of ``sixChips(on:)`` the program turns on.
  var chipsOn: Set<String> = []
  /// The lines of the preview, more than any sheet here shows of it.
  var previewLines = 20
  /// Whether the program takes the folder a person opens or closes.
  var programAnswersFolds = false
  /// Whether the program takes the scope, the tab and the chips a person chooses.
  var answers = true
  private(set) var reports: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("page")
      change(
        SearchPanelControl(
          items: ["ant", "bee", "cat"].map {
            SearchPanelRow(Spans(stringLiteral: $0), id: $0)
          },
          selection: selection
        ) {
          TextRows(
            (0..<previewLines).map { "line \($0)" }.joined(separator: "\n"))
        }
        .size(.lg).placeholder("Find…").preview(.side)
        .scopes([
          SearchPanelScopeRecord("Today", id: "today"),
          SearchPanelScopeRecord("Week", id: "week"),
          SearchPanelScopeRecord("Team", id: "team").disabled(reason: "Needs a team"),
          SearchPanelScopeRecord("Ever", id: "ever"),
        ])
        .scope(scope)
        .tabs([
          SearchPanelTabRecord("New", id: "new"),
          SearchPanelTabRecord("Star", id: "star"),
        ])
        .tab(tab)
        .strip(
          SearchPanelStrip(
            label: "Filters",
            items: [
              SearchPanelStripItem("Error", id: "error"),
              isSlowOn
                ? SearchPanelStripItem("Slow", id: "slow").on()
                : SearchPanelStripItem("Slow", id: "slow"),
            ])
        )
        .onEdit { text, _ in self.reports.append("edit \(text)") }
        .onSelect {
          self.reports.append("select \($0)")
          self.selection = $0
        }
        .onActivate { self.reports.append("activate \($0)") }
        .onScope {
          self.reports.append("scope \($0)")
          self.scope = self.answers ? $0 : self.scope
        }
        .onTab {
          self.reports.append("tab \($0)")
          self.tab = self.answers ? $0 : self.tab
        }
        .onToggle {
          self.reports.append("toggle \($0)")
          self.isSlowOn = self.answers ? !self.isSlowOn : self.isSlowOn
          if self.programAnswersFolds {
            self.isLibraryOpen.toggle()
          }
        }
        .onClose { self.reports.append("close") },
        self)
      Spacer()
    }
  }

  init(_ change: @escaping Change = { picker, _ in picker }) {
    self.change = change
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func show(
  _ app: PartsApp, size: TerminalSize = wide, profile: TerminalProfile = listProbe,
  _ events: [InputEvent] = []
) async throws -> ScreenGrid {
  try await listScreen(
    of: { app }, columns: size.columns, rows: size.rows, profile: profile, keys: events)
}

/// Where `text` first stands on `screen`.
private func place(of text: String, in screen: ScreenGrid) throws -> TerminalPosition {
  for (row, line) in screen.textRows.enumerated() {
    if let range = line.range(of: text) {
      return TerminalPosition(
        column: line.distance(from: line.startIndex, to: range.lowerBound), row: row)
    }
  }
  Issue.record("no \(text) on the screen")
  throw CancellationError()
}

/// Where `text` stands on the lowest row of `screen` that has it, as the strip's mark does
/// under the query's own.
private func lowestPlace(of text: String, in screen: ScreenGrid) throws
  -> TerminalPosition
{
  for (row, line) in screen.textRows.enumerated().reversed() {
    if let range = line.range(of: text) {
      return TerminalPosition(
        column: line.distance(from: line.startIndex, to: range.lowerBound), row: row)
    }
  }
  Issue.record("no \(text) on the screen")
  throw CancellationError()
}

/// A press on `text` as `app` shows it at `size` after `events`, and its release.
@MainActor
private func click(
  _ text: String, in app: PartsApp, size: TerminalSize = wide,
  after events: [InputEvent] = [], lowest: Bool = false
) async throws -> [InputEvent] {
  let screen = try await show(app, size: size, events)
  let position =
    try lowest
    ? lowestPlace(of: text, in: screen) : place(of: text, in: screen)
  return [
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
  ]
}

/// `name` after a status mark.
private func marked(_ name: String) -> Spans {
  Spans([TextSpan("●", ascii: "*"), TextSpan(" \(name)")])
}

/// A tab, a scope, a chip and a fact, each named after a status mark.
private func markedParts(_ picker: PartsApp.Shown, _: PartsApp) -> PartsApp.Shown {
  picker.preview(.none)
    .tabs([SearchPanelTabRecord(marked("New"), id: "new")])
    .scopes([SearchPanelScopeRecord(marked("Week"), id: "week")])
    .strip(SearchPanelStrip(items: [SearchPanelStripItem(marked("Slow"), id: "slow")]))
    .columns([SearchPanelColumnRecord(id: "state", head: "State")])
    .itemsAdd([
      SearchPanelRow("dog", id: "dog").facts(["state": .text(marked("up"))])
    ])
}

/// The screen `app` shows at `size` after `events`, as one text, and the names of the menu
/// rows in sight.
@MainActor
private func openMenu(
  _ app: PartsApp, size: TerminalSize, profile: TerminalProfile, _ events: [InputEvent]
) async throws -> (screen: String, names: [String]) {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { app }
  let shot = Shot()
  var names: [String] = []
  try await registry.withHeadlessHost(
    "view", at: .custom(size), terminal: profile
  ) { host in
    for event in events {
      try await host.send(event, queued: [])
    }
    shot.screen = host.screen
    names = host.projection.parts.filter { $0.role == "menuRow" }.compactMap(\.label)
  }
  return (try #require(shot.screen).textRows.joined(separator: "\n"), names)
}

/// The strip with six chips, those of `on` on.
private func sixChips(on: Set<String> = []) -> PartsApp.Change {
  { picker, _ in
    let items = ["Alpha", "Bravo", "Cargo", "Delta", "Echo", "Foxtrot"].map {
      let item = SearchPanelStripItem($0, id: $0.lowercased())
      return on.contains(item.id) ? item.on() : item
    }
    return picker.strip(SearchPanelStrip(label: "Filters", items: items))
  }
}

/// Tabs, each with the program's count in its label.
@MainActor
private func countedTabs() -> PartsApp.Change {
  { picker, app in
    picker.tabs(
      (0..<app.tabTotal).filter { "t\($0)" != app.removedTab }.map {
        SearchPanelTabRecord("Tab\($0) \(app.tabCount)", id: "t\($0)")
      })
  }
}

/// Three scopes, one of which the program can turn off.
@MainActor
private func switchableScopes() -> PartsApp.Change {
  { picker, app in
    picker.scopes(
      ["today", "week", "ever"].map { id in
        let scope = SearchPanelScopeRecord(id.capitalized, id: id)
        return id == app.disabledScope ? scope.disabled(reason: "Off") : scope
      })
  }
}

/// The screen a host's closure saw, handed out of it.
@MainActor
private final class Shot {
  var screen: ScreenGrid?
}

/// The screen `app` shows at `size` after `events`, the program's `change` to its data,
/// and `then`.
@MainActor
private func show(
  _ app: PartsApp, size: TerminalSize, _ events: [InputEvent],
  then: [InputEvent] = [], change: @escaping @MainActor () -> Void
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) { app }
  let shot = Shot()
  try await registry.withHeadlessHost(
    "view", at: .custom(size), terminal: listProbe
  ) { host in
    for event in events {
      try await host.send(event, queued: [])
    }
    change()
    // Any event draws the program's data anew.
    for event in [.focusGained] + then {
      try await host.send(event, queued: [])
    }
    shot.screen = host.screen
  }
  return try #require(shot.screen)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel parts` {
  @Test
  func `Tab goes from the rows through the scopes, tabs, strip and preview and round`()
    async throws
  {
    let app = PartsApp()
    let screen = try await show(
      app, [tab, up, tab, right, tab, space, tab, down, down, tab, down])
    #expect(app.reports == ["scope today", "tab star", "toggle error", "select bee"])
    // The preview scrolled, and starts again with another row.
    #expect(screen.textRows.contains { $0.contains("line 0") })

    let back = PartsApp()
    let scrolled = try await show(back, [shiftTab, down, down])
    #expect(back.reports.isEmpty)
    #expect(!scrolled.textRows.contains { $0.contains("line 1 ") })
    #expect(scrolled.textRows.contains { $0.contains("line 2 ") })
  }

  @Test
  func `Tab passes over the parts that are not there`() async throws {
    let app = PartsApp { picker, _ in
      picker.scopes([]).tabs([]).preview(.none)
    }
    _ = try await show(app, [tab, right, space, tab, down])

    #expect(app.reports == ["toggle slow", "select bee"])
  }

  @Test
  func `the rows take every key of a part a smaller window leaves out`() async throws {
    let app = PartsApp { picker, _ in
      picker.scopes([]).tabs([]).preview(.none)
        .actions([SearchPanelButton("Copy", id: "copy").keyboardShortcut("c")])
    }
    let low = InputEvent.resize(TerminalSize(columns: 60, rows: 6))
    let keys = [listKey("b"), listKey("e"), tab, low]
    let size = TerminalSize(columns: 60, rows: 16)
    let left = try await show(
      app, size: size, keys + [listKey(.backspace), listKey(" "), listKey("c")])
    #expect(app.reports.suffix(3) == ["edit b", "edit b ", "edit b c"])
    #expect(!left.textRows.contains { $0.contains("Error") })
  }

  @Test
  func `an action's own Tab is the action's`() async throws {
    let app = PartsApp { picker, app in
      picker.actions([SearchPanelButton("Next", id: "next").keyboardShortcut("tab")])
        .onAction { _ in app.selection = "cat" }
    }
    _ = try await show(app, [tab, down, up])

    #expect(app.reports == ["select bee"])
  }

  @Test
  func `a letter goes to the query from any part and focus to the rows`() async throws {
    let app = PartsApp()
    _ = try await show(app, [tab, tab, tab, listKey("b"), listKey(" ")])

    #expect(app.reports == ["edit b", "select bee", "edit b "])
  }

  @Test
  func `arrows in the scopes pass over a disabled one and stop at the ends`()
    async throws
  {
    let app = PartsApp()
    _ = try await show(app, [tab, down, down, up, up, up])

    #expect(app.reports == ["scope ever", "scope week", "scope today"])
  }

  @Test
  func `scope, tab and chip show what the program says`() async throws {
    let app = PartsApp()
    app.answers = false
    let before = try await show(app, [tab, tab, tab, right])
    let after = try await show(app, [tab, up, tab, right, tab, right, space])

    #expect(app.reports == ["scope today", "tab star", "toggle slow"])
    #expect(try after.styledGridText() == before.styledGridText())
  }

  @Test
  func `a press chooses a scope, a tab and a chip and gives the part focus`()
    async throws
  {
    let app = PartsApp()
    _ = try await show(app, try await click("Today", in: app) + [down])
    #expect(app.reports == ["scope today", "scope week"])

    let tabs = PartsApp()
    _ = try await show(tabs, try await click("Star", in: tabs) + [left])
    #expect(tabs.reports == ["tab star", "tab new"])

    let strip = PartsApp()
    _ = try await show(strip, try await click("Slow", in: strip) + [left, enter])
    #expect(strip.reports == ["toggle slow", "toggle error"])

    let disabled = PartsApp()
    _ = try await show(disabled, try await click("Team", in: disabled))
    #expect(disabled.reports.isEmpty)
  }

  @Test
  func `a focused tab and chip stand between heavy bars, apart from their caps`()
    async throws
  {
    func rows(_ events: [InputEvent]) async throws -> [String] {
      let app = PartsApp()
      return try await listScreen(
        of: { app }, columns: wide.columns, rows: wide.rows,
        profile: TerminalProfile(colors: .none), keys: events
      ).textRows
    }

    #expect(try await rows([tab, tab]).contains { $0.contains("┃New┃") })
    #expect(try await rows([tab, tab, tab]).contains { $0.contains("┃Error┃") })
  }

  @Test
  func `a focused scope control keeps its fill under both edges`() async throws {
    let app = PartsApp()
    let screen = try await show(app, size: narrow, [tab])
    let start = try place(of: "┃Week ▾┃", in: screen)
    let cells = screen.rows[start.row][start.column..<start.column + 8].map(\.cell)

    #expect(cells[0].background != .default)
    #expect(cells.allSatisfy { $0.background == cells[1].background })
  }

  @Test
  func `a chip wider than the strip is cut`() async throws {
    let app = PartsApp { picker, _ in
      picker.scopes([]).tabs([]).strip(
        SearchPanelStrip(
          label: "Filters",
          items: [
            SearchPanelStripItem("E", id: "e"),
            SearchPanelStripItem("A very long chip label", id: "long"),
          ]))
    }
    let screen = try await show(
      app, size: TerminalSize(columns: 24, rows: 16), [tab, right, listKey(" ")])
    #expect(app.reports == ["toggle long"])
    #expect(screen.textRows.contains { $0.contains("Filters") && $0.contains("A ve") })
    #expect(screen.textRows.contains { $0.contains("Filters") && $0.contains("…") })
  }

  @Test
  func `a preview of two views stacks them`() async throws {
    let screen = try await listScreen(
      of: { TwoViewPreviewApp() }, columns: wide.columns, rows: wide.rows)
    let title = try place(of: "the title", in: screen)

    #expect(
      try place(of: "the body", in: screen)
        == TerminalPosition(column: title.column, row: title.row + 1))
  }

  @Test
  func `the wheel scrolls the preview under the pointer`() async throws {
    let app = PartsApp()
    let position = try place(of: "line 1 ", in: try await show(app))
    let screen = try await show(
      app, [.mouse(MouseEvent(kind: .scroll(.down), position: position))])

    #expect(app.reports.isEmpty)
    #expect(!screen.textRows.contains { $0.contains("line 0 ") })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel scopes in the head` {
  @Test
  func `Enter opens the scopes as a menu, whose choice is the scope`() async throws {
    let app = PartsApp()
    let open = try await show(app, size: narrow, [tab, enter])
    #expect(open.textRows.contains { $0.contains("Today") })

    let closed = try await show(app, size: narrow, [tab, enter, up, enter])
    #expect(app.reports == ["scope today"])
    #expect(!closed.textRows.contains { $0.contains("Ever") })
    #expect(closed.textRows[1].contains("Today ▾"))
  }

  @Test
  func `Escape and a press outside close the menu and leave the sheet`() async throws {
    let app = PartsApp()
    let outside = InputEvent.mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 60, row: 10)))
    for event in [escape, outside] {
      let screen = try await show(app, size: narrow, [tab, down, event])
      #expect(!screen.textRows.contains { $0.contains("Ever") })
      #expect(screen.textRows.contains { $0.contains("▌ ant") })
    }
    #expect(app.reports.isEmpty)
  }

  @Test
  func `the menu closes when the scopes get a column or go`() async throws {
    let app = PartsApp()
    let screen = try await show(
      app, size: narrow, [tab, enter, .resize(wide), listKey("b")])
    #expect(!screen.textRows.contains { $0.contains("Week ▾") })
    #expect(screen.textRows.filter { $0.contains("Ever") }.count == 1)
    #expect(app.reports.first == "edit b")
  }

  @Test
  func `a press opens the menu and another chooses in it`() async throws {
    let app = PartsApp()
    let open = try await click("Week ▾", in: app, size: narrow)
    let choose = try await click("Ever", in: app, size: narrow, after: open)
    _ = try await show(app, size: narrow, open + choose)

    #expect(app.reports == ["scope ever"])
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel tabs with no room` {
  private static let names = ["Alpha", "Bravo", "Charlie", "Delta", "Echo"]

  private func app() -> PartsApp {
    PartsApp { picker, _ in
      picker.tabs(
        Self.names.map { SearchPanelTabRecord(Spans(stringLiteral: $0), id: $0) })
    }
  }

  @Test
  func `More lists the tabs left out`() async throws {
    let app = app()
    app.tab = "Alpha"
    let size = TerminalSize(columns: 34, rows: 22)
    let open = try await click("More", in: app, size: size)
    let choose = try await click("Echo", in: app, size: size, after: open)
    _ = try await show(app, size: size, open + choose)

    #expect(app.reports == ["tab Echo"])
  }

  @Test
  func `arrows reach the tabs left out, and the one chosen is in sight`() async throws {
    let app = app()
    app.tab = "Alpha"
    let screen = try await show(
      app, size: TerminalSize(columns: 34, rows: 22),
      [tab, tab, right, right, right, right, right])

    #expect(app.reports == ["tab Bravo", "tab Charlie", "tab Delta", "tab Echo"])
    #expect(screen.textRows.contains { $0.contains("Echo") })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel layouts` {
  /// `src` holds `lib`, which holds `main`; `docs` is closed over `guide`.
  private func tree() -> PartsApp {
    let app = PartsApp { picker, app in
      var picker = picker.scopes([]).tabs([]).strip(nil).preview(.none).layout(.tree)
      picker.items = [
        SearchPanelRow("src", id: "src").depth(0).open(),
        SearchPanelRow("lib", id: "lib").depth(1).open(app.isLibraryOpen),
        SearchPanelRow("main", id: "main").depth(2),
        SearchPanelRow("docs", id: "docs").depth(0).open(false),
        SearchPanelRow("guide", id: "guide").depth(1),
      ]
      return picker
    }
    app.selection = "src"
    return app
  }

  @Test
  func `right opens a folder or goes into it, left closes it or goes to its parent`()
    async throws
  {
    let app = tree()
    app.selection = "docs"
    let open = try await show(app, [right, right, left])
    #expect(app.reports == ["toggle docs", "select guide", "select docs"])
    #expect(open.textRows.contains { $0.contains("guide") })

    let closing = tree()
    closing.selection = "main"
    let closed = try await show(closing, [left, left])
    #expect(closing.reports == ["select lib", "toggle lib"])
    #expect(!closed.textRows.contains { $0.contains("main") })
  }

  @Test
  func `a press on the mark of a folder leaves the selection, or takes it to the folder`()
    async throws
  {
    let app = tree()
    let press = try await click("▾ lib", in: app)
    let screen = try await show(app, press)
    #expect(app.reports == ["toggle lib"])
    #expect(!screen.textRows.contains { $0.contains("main") })
    #expect(screen.textRows.contains { $0.contains("▌ ▾ src") })

    // The selected row is in the folder that closes over it.
    let inside = tree()
    inside.selection = "main"
    _ = try await show(inside, press)
    #expect(inside.reports == ["toggle lib", "select lib"])
  }

  @Test
  func `a folder a person closed opens when the program sends another value`()
    async throws
  {
    let app = tree()
    let press = try await click("▾ lib", in: app)
    app.programAnswersFolds = true
    let screen = try await show(app, press + press)

    #expect(app.reports == ["toggle lib", "toggle lib"])
    #expect(screen.textRows.contains { $0.contains("main") })
  }

  @Test
  func `a query finds a row in a closed folder and shows where it is`() async throws {
    let app = tree()
    let screen = try await show(
      app, ["g", "u", "i"].map { (letter: Character) in listKey(letter) })

    #expect(app.reports == ["edit g", "select guide", "edit gu", "edit gui"])
    #expect(screen.textRows.contains { $0.contains("docs") })
    #expect(!screen.textRows.contains { $0.contains("src") })
  }

  @Test
  func `a press on either line of a card selects it`() async throws {
    let app = PartsApp { picker, _ in
      var picker = picker.scopes([]).tabs([]).strip(nil).preview(.none).layout(.cards)
      picker.items = ["ant", "bee"].map {
        SearchPanelRow(Spans(stringLiteral: $0), id: $0).detail("about \($0)")
      }
      return picker
    }
    _ = try await show(app, try await click("about bee", in: app) + [up])

    #expect(app.reports == ["select bee", "select ant"])
  }

  @Test
  func `a card's mark shows the initials of the first and last words`() async throws {
    let app = PartsApp { picker, _ in
      var picker = picker.scopes([]).tabs([]).strip(nil).preview(.none).layout(.cards)
      picker.items = [
        SearchPanelRow("ant", id: "ant").mark(SearchPanelMark("Ivy Moe"))
      ]
      return picker
    }
    let shown = try await show(app)

    #expect(shown.textRows.contains { $0.contains("IM") })
    #expect(!shown.textRows.contains { $0.contains("IV") })
  }
}

/// A size that leaves out some of the parts around the rows, and the keys that reach the
/// control in the head from the rows.
private struct ShortSheet: Sendable, CustomTestStringConvertible {
  let size: TerminalSize
  let toControl: [InputEvent]

  var testDescription: String { "\(size.columns)x\(size.rows)" }

  init(_ columns: Int, _ rows: Int, _ toControl: [InputEvent] = [tab]) {
    size = TerminalSize(columns: columns, rows: rows)
    self.toControl = toControl
  }
}

/// How the cell where `text` starts is drawn.
private func style(of text: String, in screen: ScreenGrid) throws -> String {
  let position = try place(of: text, in: screen)
  let cell = screen.rows[position.row][position.column].cell
  return ScreenGrid.style(of: cell, palette: screen.palette)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `SearchPanel focus and parts with no room` {
  @Test(arguments: [
    ShortSheet(60, 7), ShortSheet(60, 11), ShortSheet(60, 16), ShortSheet(40, 9),
    ShortSheet(120, 8), ShortSheet(120, 22), ShortSheet(40, 22), ShortSheet(40, 14),
    ShortSheet(30, 16), ShortSheet(24, 16),
  ])
  fileprivate func `every tab and chip is reached by the pointer at every size`(
    sheet: ShortSheet
  ) async throws {
    for (label, report) in [("Star", "tab star"), ("Foxtrot", "toggle foxtrot")] {
      let app = PartsApp(sixChips())
      let shown = try await show(app, size: sheet.size)
      var events: [InputEvent] = []
      if !shown.textRows.contains(where: { $0.contains(label) }) {
        // The strip's mark stands for the chips it has no room for, and the head's
        // control for the parts with no row.
        let hasStrip = shown.textRows.contains { $0.contains("Alpha") }
        events = try await click(
          hasStrip && label == "Foxtrot" ? "…" : "▾", in: app, size: sheet.size,
          lowest: hasStrip && label == "Foxtrot")
        // A menu that does not fit scrolls under the keys.
        while try await show(app, size: sheet.size, events).textRows.allSatisfy({
          !$0.contains(label)
        }), events.count < 24 {
          events.append(listKey(.down))
        }
      }
      events += try await click(label, in: app, size: sheet.size, after: events)
      _ = try await show(app, size: sheet.size, events)

      #expect(app.reports.contains(report))
    }
  }

  @Test(arguments: [
    ShortSheet(40, 22), ShortSheet(24, 16), ShortSheet(40, 14),
  ])
  fileprivate func `the strip's mark counts the chips on that it has no room for`(
    sheet: ShortSheet
  ) async throws {
    // With scopes the head has a control of its own, without them it has none.
    for hasScopes in [true, false] {
      let app = PartsApp { picker, app in
        let chips = sixChips(on: ["foxtrot"])(picker, app)
        return hasScopes ? chips : chips.scopes([])
      }
      let shown = try await show(app, size: sheet.size)
      #expect(shown.textRows.contains { $0.contains("… +1") })
      #expect(shown.textRows.contains { $0.contains("▾") } == hasScopes)

      let open = try await click("…", in: app, size: sheet.size, lowest: true)
      let choose =
        open
        + (try await click("Echo", in: app, size: sheet.size, after: open))
      _ = try await show(app, size: sheet.size, choose)
      #expect(app.reports == ["toggle echo"])
    }
  }

  @Test
  func `Right from the last chip reaches the strip's mark, and Enter opens it`()
    async throws
  {
    let size = TerminalSize(columns: 40, rows: 22)
    let toMark = [tab] + Array(repeating: right, count: 6)
    let setUp: () -> PartsApp = {
      PartsApp { picker, app in
        sixChips(on: ["alpha"])(picker, app).scopes([]).tabs([])
      }
    }
    let marked = try await show(setUp(), size: size, toMark)
    #expect(marked.textRows.contains { $0.contains("┃… +1┃") })

    let chosen = setUp()
    _ = try await show(chosen, size: size, toMark + [enter, enter])
    #expect(chosen.reports == ["toggle alpha"])

    let back = setUp()
    _ = try await show(back, size: size, toMark + [right, left, space])
    #expect(back.reports == ["toggle foxtrot"])
  }

  @Test
  func `an open menu closes when a resize changes what it holds`() async throws {
    let low = TerminalSize(columns: 60, rows: 9)
    let scopes = [tab, enter]
    #expect(
      try await show(PartsApp(), size: low, scopes).textRows.contains {
        $0.contains("Today")
      })
    let grown = try await show(
      PartsApp(), size: low, scopes + [.resize(TerminalSize(columns: 60, rows: 22))])
    #expect(!grown.textRows.contains { $0.contains("Today") })

    let shrunk = try await show(
      PartsApp(), size: TerminalSize(columns: 120, rows: 9),
      [tab, tab, enter, .resize(low)])
    #expect(!shrunk.textRows.contains { $0.contains("Error") })

    let app = PartsApp(sixChips())
    let small = TerminalSize(columns: 40, rows: 22)
    let open = try await click("…", in: app, size: small, lowest: true)
    let wider = try await show(app, size: small, open + [.resize(wide)])
    #expect(wider.textRows.count { $0.contains("Foxtrot") } == 1)
  }

  @Test
  func `an open More stays when the tab numbers grow, on the tab it was on`()
    async throws
  {
    let size = TerminalSize(columns: 40, rows: 22)
    let setUp: () -> PartsApp = {
      let app = PartsApp(countedTabs())
      app.tab = "t0"
      return app
    }
    let shown = try await show(setUp(), size: size)
    let first = try #require(
      (0..<6).first { place in
        !shown.textRows.contains { $0.contains("Tab\(place) 9") }
      })
    let open = try await click("More", in: setUp(), size: size)

    let app = setUp()
    let grown = try await show(app, size: size, open) { app.tabCount = 100 }
    for place in 0..<6 {
      #expect(grown.textRows.contains { $0.contains("Tab\(place) 100") })
    }

    let chosen = setUp()
    _ = try await show(
      chosen, size: size, open, then: [enter]
    ) { chosen.tabCount = 100 }
    #expect(chosen.reports == ["tab t\(first)"])
  }

  @Test
  func `an open strip menu stays when all chips are turned on`() async throws {
    let size = TerminalSize(columns: 40, rows: 22)
    let all = ["alpha", "bravo", "cargo", "delta", "echo", "foxtrot"]
    let setUp: () -> PartsApp = {
      PartsApp { picker, app in sixChips(on: app.chipsOn)(picker, app) }
    }
    let shown = try await show(setUp(), size: size)
    let first = try #require(
      all.first { chip in
        !shown.textRows.contains { $0.lowercased().contains(chip) }
      })
    let open = try await click("…", in: setUp(), size: size, lowest: true)

    let app = setUp()
    let on = try await show(app, size: size, open) { app.chipsOn = Set(all) }
    for chip in all {
      #expect(on.textRows.contains { $0.lowercased().contains(chip) })
    }

    let chosen = setUp()
    _ = try await show(
      chosen, size: size, open, then: [enter]
    ) { chosen.chipsOn = Set(all) }
    #expect(chosen.reports == ["toggle \(first)"])
  }

  @Test
  func `the highlighted row of a menu goes to its neighbour when the program removes it`()
    async throws
  {
    let size = TerminalSize(columns: 40, rows: 22)
    let setUp: () -> PartsApp = {
      let app = PartsApp(countedTabs())
      app.tab = "t0"
      return app
    }
    let shown = try await show(setUp(), size: size)
    let first = try #require(
      (0..<4).first { place in
        !shown.textRows.contains { $0.contains("Tab\(place) 9") }
      })
    let open = try await click("More", in: setUp(), size: size)

    let app = setUp()
    _ = try await show(
      app, size: size, open + [down], then: [enter]
    ) { app.removedTab = "t\(first + 1)" }
    #expect(app.reports == ["tab t\(first + 2)"])
  }

  @Test
  func
    `the highlighted row of a menu goes to its neighbour when the program disables it`()
    async throws
  {
    let app = PartsApp(switchableScopes())
    _ = try await show(
      app, size: TerminalSize(columns: 60, rows: 22), [tab, enter], then: [enter]
    ) { app.disabledScope = "week" }
    #expect(app.reports == ["scope ever"])
  }

  @Test
  func `an open menu stays where the wheel left it when its rows change`() async throws {
    let size = TerminalSize(columns: 40, rows: 22)
    let setUp: () -> PartsApp = {
      let app = PartsApp(countedTabs())
      app.tab = "t0"
      app.tabTotal = 40
      return app
    }
    func tabs(on screen: ScreenGrid, counting count: Int) -> [Int] {
      (0..<40).filter { place in
        screen.textRows.contains { $0.contains("Tab\(place) \(count)") }
      }
    }
    let open = try await click("More", in: setUp(), size: size)
    let opened = try await show(setUp(), size: size, open)
    let position = try lowestPlace(of: "Tab", in: opened)
    let wheel = Array(
      repeating: InputEvent.mouse(
        MouseEvent(kind: .scroll(.down), position: position)),
      count: 5)
    let scrolled = try await show(setUp(), size: size, open + wheel)
    let top = try #require(tabs(on: opened, counting: 9).last)
    let kept = try #require(tabs(on: scrolled, counting: 9).last) - 3
    #expect(kept > top)

    let app = setUp()
    let grown = try await show(app, size: size, open + wheel) { app.tabCount = 100 }
    #expect(tabs(on: grown, counting: 100).contains(kept))
  }

  @Test
  func `Left from the strip's mark goes to the last chip shown`() async throws {
    let size = TerminalSize(columns: 40, rows: 22)
    let app = PartsApp(sixChips())
    let shown = try await show(app, size: size)
    let strip = try #require(shown.textRows.last { $0.contains("Alpha") })
    let last = try #require(
      ["Alpha", "Bravo", "Cargo", "Delta", "Echo", "Foxtrot"].last {
        strip.contains($0)
      })
    #expect(last != "Alpha")

    let open = try await click("…", in: app, size: size, lowest: true)
    _ = try await show(app, size: size, open + [escape, left, space])
    #expect(app.reports == ["toggle \(last.lowercased())"])
  }

  @Test
  func `focus stays on the control in the head when a resize changes what it holds`()
    async throws
  {
    let low = InputEvent.resize(TerminalSize(columns: 60, rows: 9))
    let size = TerminalSize(columns: 120, rows: 9)
    let narrowed = try await show(PartsApp(), size: size, [tab, tab, low])
    #expect(narrowed.textRows.contains { $0.contains("┃Week") })

    let back = try await show(PartsApp(), size: size, [tab, tab, low, .resize(size)])
    #expect(back.textRows.contains { $0.contains("┃Filter") })

    let app = PartsApp()
    _ = try await show(app, size: size, [tab, tab, low, enter, listKey(.end), enter])
    #expect(app.reports == ["toggle slow"])
  }

  @Test
  func `in sixteen colours the chosen tab and a chip that is on are filled`()
    async throws
  {
    let app = PartsApp()
    app.isSlowOn = true
    let screen = try await show(
      app, profile: TerminalProfile(colors: .ansi16, theme: .dark))

    #expect(try style(of: "New", in: screen).contains("reverse"))
    #expect(try style(of: "✔ Slow", in: screen).contains("reverse"))
    #expect(try !style(of: "Star", in: screen).contains("reverse"))
    #expect(try !style(of: "Error", in: screen).contains("reverse"))
    #expect(!screen.textRows.contains { $0.contains("[New]") })
  }

  @Test(arguments: [ShortSheet(60, 7), ShortSheet(40, 9)])
  fileprivate func `a tab and a chip with no row are chosen from the head by keys`(
    sheet: ShortSheet
  ) async throws {
    let end = listKey(.end)
    let app = PartsApp()
    _ = try await show(app, size: sheet.size, sheet.toControl + [enter, end, enter])
    #expect(app.reports == ["toggle slow"])

    let other = PartsApp()
    _ = try await show(
      other, size: sheet.size, sheet.toControl + [enter, end, up, up, enter])
    #expect(other.reports == ["tab star"])
  }

  @Test
  func `the control in the head counts the chips that are on while the strip has no row`()
    async throws
  {
    let app = PartsApp()
    app.isSlowOn = true
    let short = try await show(app, size: TerminalSize(columns: 60, rows: 9))
    #expect(short.textRows.contains { $0.contains("Week +1 ▾") })

    let high = try await show(app, size: TerminalSize(columns: 60, rows: 16))
    #expect(high.textRows.contains { $0.contains("Week ▾") })
  }

  @Test
  func `Tab passes over a preview that shows all it holds`() async throws {
    let app = PartsApp()
    app.previewLines = 2
    _ = try await show(app, [tab, tab, tab, tab, down])

    #expect(app.reports == ["select bee"])
  }

  @Test(arguments: [listProbe, listNoColour])
  func `the preview's thumb is heavy only while the preview has focus`(
    profile: TerminalProfile
  ) async throws {
    let app = PartsApp()
    func shown(_ keys: [InputEvent]) async throws -> ScreenGrid {
      try await listScreen(
        of: { app }, columns: wide.columns, rows: wide.rows, profile: profile, keys: keys)
    }
    let rows = try await shown([])
    #expect(styles(of: "┃", in: rows).isEmpty == false)
    #expect(styles(of: "█", in: rows).isEmpty)

    let preview = try await shown([shiftTab])
    #expect(styles(of: "█", in: preview).isEmpty == false)
    #expect(styles(of: "┃", in: preview).isEmpty)
  }

  @Test
  func `the chosen tab is filled in the accent only while the tabs have focus`()
    async throws
  {
    let rows = try await show(PartsApp())
    #expect(try style(of: "New", in: rows) == "fg=primary bg=selection.inactive bold")

    let tabs = try await show(PartsApp(), [tab, tab])
    #expect(try style(of: "New", in: tabs).contains("accent"))
  }

  @Test
  func `an ASCII terminal shows a mark's ASCII form in every part, and no name has it`()
    async throws
  {
    let ascii = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    let wideScreen = try await show(PartsApp(markedParts), profile: ascii)
    let text = wideScreen.textRows.joined(separator: "\n")
    for drawn in ["* New", "* Week", "* Slow", "* up"] {
      #expect(text.contains(drawn))
    }
    #expect(!text.contains("●"))

    // A window with no room for the parts has them in the menu of its control, which the
    // cursor scrolls to its last row.
    let size = TerminalSize(columns: 60, rows: 16)
    let keys = [tab, .resize(TerminalSize(columns: 60, rows: 7)), enter]
    let top = try await openMenu(
      PartsApp(markedParts), size: size, profile: ascii, keys)
    let end = try await openMenu(
      PartsApp(markedParts), size: size, profile: ascii, keys + [down, down])
    for drawn in ["* New", "* Week", "* Slow"] {
      #expect((top.screen + end.screen).contains(drawn))
    }
    #expect(!(top.screen + end.screen).contains("●"))
    #expect(Set(top.names + end.names) == ["New", "Week", "Slow"])
  }

  @Test
  func `a label and a fact have the cells their keycaps are drawn in`() async throws {
    let app = PartsApp { picker, _ in
      picker.preview(.none)
        .columns([SearchPanelColumnRecord(id: "key", head: "K")])
        .itemsAdd([
          SearchPanelRow(Spans([TextSpan("q", tokens: [.key])]), id: "dog")
            .facts(["key": .text(Spans([TextSpan("x", tokens: [.key])]))])
        ])
    }
    let screen = try await show(app)

    let row = try #require(screen.textRows.first { $0.contains(" Q ") })
    #expect(row.contains(" X "))
    #expect(!row.contains("…"))
  }

  @Test(arguments: ["Star", "Slow", "Week ▾", "More", "… +1"])
  func `a part under the pointer is underlined`(label: String) async throws {
    let app =
      switch label {
      case "More":
        PartsApp { picker, _ in
          picker.tabs(
            ["New", "Starred", "Archived", "Everything", "Recent"].map {
              SearchPanelTabRecord($0, id: $0.lowercased())
            })
        }
      case "… +1": PartsApp(sixChips(on: ["foxtrot"]))
      default: PartsApp()
      }
    let size = TerminalSize(columns: label == "Week ▾" ? 80 : 40, rows: 22)
    let shown = label == "Star" || label == "Slow" ? wide : size
    let resting = try await show(app, size: shown)
    #expect(try !style(of: label, in: resting).contains("underline"))

    let move = InputEvent.mouse(
      MouseEvent(kind: .move, position: try place(of: label, in: resting)))
    let hovered = try await show(app, size: shown, [move])
    #expect(try style(of: label, in: hovered).contains("underline"))
  }
}
