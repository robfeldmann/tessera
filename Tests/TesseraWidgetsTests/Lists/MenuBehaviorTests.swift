import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// An app with a menu at its top right, which records what the menu reports and every
/// event the menu leaves to it.
@MainActor
private final class MenuApp: @MainActor Application {
  static var sample: [MenuItem] {
    [
      .header("Deployment"),
      MenuItem(act: "logs", label: "Open logs").keyboardShortcut("cmd", "l"),
      MenuItem(act: "follow", label: "Tail output").checked(),
      .separator,
      MenuItem(act: "pin", label: "Bookmark").disabled(reason: "Needs a sidebar"),
      MenuItem(act: "export", label: "Export")
        .submenu([
          MenuItem(act: "json", label: "JSON"), MenuItem(act: "csv", label: "CSV"),
        ]),
      MenuItem(act: "size", label: "Size").radio("sort"),
    ]
  }

  var items: [MenuItem]
  var programOpen = false
  var active: String?
  var disabled = false
  var disablesContent = false
  /// What the program does when the window takes a number of rows.
  var onResize: [Int: (MenuApp) -> Void] = [:]
  var toggles: [Bool] = []
  var acted: [String] = []
  /// The names of the menu's reports, in the order they came.
  var reports: [String] = []
  var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 0) {
        Spacer()
        Menu("More", items: items)
          .keyboardShortcut("m")
          .align(.end)
          .open(programOpen)
          .active(active)
          .disabled(disabled)
          .onToggle { [self] isOpen in
            reports.append("toggle")
            toggles.append(isOpen)
          }
          .onAction { [self] id, checked in
            reports.append("action")
            acted.append(checked.map { "\(id) \($0)" } ?? id)
          }
          .disabledAround(disablesContent)
      }
      Spacer()
    }
  }

  init(_ items: [MenuItem] = MenuApp.sample) {
    self.items = items
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event {
      onResize[size.rows]?(self)
      return
    }
    applied.append(event)
  }
}

/// The screen rows of the sample menu, open: the trigger is row 0 and the ring row 1.
private enum Row {
  static let header = 2
  static let logs = 3
  static let follow = 4
  static let pin = 6
  static let export = 8
  static let size = 9
}

/// A column inside the menu, and one inside the submenu to its left.
private enum Column {
  static let menu = 72
  static let submenu = 52
  static let trigger = 75
}

@MainActor
private func screen(
  _ app: MenuApp, _ events: [InputEvent], rows: Int = 16
) async throws -> [String] {
  try await listScreen(of: { app }, columns: 80, rows: rows, keys: events)
    .rows.map { $0.map { String($0.cell.character) }.joined() }
}

@MainActor
private func screen(narrow app: MenuApp, _ events: [InputEvent]) async throws -> [String]
{
  try await listScreen(of: { app }, columns: 26, rows: 16, keys: events)
    .rows.map { $0.map { String($0.cell.character) }.joined() }
}

/// The text of the lit rows, outermost menu last, as the screen has them.
private func lit(_ rows: [String]) -> [String] {
  rows.flatMap { row in
    row.split(separator: "│▌", omittingEmptySubsequences: false).dropFirst().map {
      $0.prefix { $0 != "│" && $0 != "█" }.trimmingCharacters(in: .whitespaces)
    }
  }
}

private func isOpen(_ rows: [String]) -> Bool {
  rows.contains { $0.contains("╭") }
}

/// Where `text` starts on the screen `rows` draws.
private func spot(of text: String, in rows: [String]) -> (column: Int, row: Int)? {
  rows.enumerated().lazy.compactMap { row, line in
    line.range(of: text).map { range in
      (line.distance(from: line.startIndex, to: range.lowerBound), row)
    }
  }.first
}

/// A menu whose first row opens a submenu, whose first row opens another.
@MainActor private let nested: [MenuItem] = [
  MenuItem(act: "export", label: "Export").submenu([
    MenuItem(act: "format", label: "Format").submenu([
      MenuItem(act: "tabs"), MenuItem(act: "spaces"),
    ]),
    MenuItem(act: "csv"),
  ]),
  MenuItem(act: "size"),
]

private let open = listKey("m")

private func resize(_ columns: Int = 80, _ rows: Int = 16) -> InputEvent {
  .resize(TerminalSize(columns: columns, rows: rows))
}

/// `count` rows numbered from one, each with a detail under it when `isDetailed`.
private func numbered(_ count: Int, isDetailed: Bool = false) -> [MenuItem] {
  (1...count).map { index in
    let item = MenuItem(
      act: ActionName(stringLiteral: String(index)), label: "Row \(index)")
    return isDetailed ? item.detail("Detail \(index)") : item
  }
}

private func click(_ column: Int, _ row: Int) -> [InputEvent] {
  [
    listClick(column: column, row: row),
    .mouse(
      MouseEvent(
        kind: .release(.left), position: TerminalPosition(column: column, row: row))),
  ]
}

private func move(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

private func wheel(
  _ direction: MouseScrollDirection, _ column: Int, _ row: Int
) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .scroll(direction), position: TerminalPosition(column: column, row: row)))
}

@Suite
@MainActor
struct MenuKeyTests {
  @Test
  func `the trigger's key opens and closes the menu and says so`() async throws {
    let app = MenuApp()
    let opened = try await screen(app, [open])
    #expect(isOpen(opened))
    #expect(lit(opened) == ["Open logs    ⌘l"])
    #expect(app.toggles == [true])

    let other = MenuApp()
    let closed = try await screen(other, [open, open])
    #expect(!isOpen(closed))
    #expect(other.toggles == [true, false])
  }

  @Test(
    arguments: [
      ([KeyCode.up], "Size"),
      ([.down], "✔ Tail output"),
      ([.down, .down], "Export"),
      ([.end], "Size"),
      ([.end, .down], "Open logs"),
      ([.end, .home], "Open logs"),
    ])
  func `the arrows go round the rows that can be chosen`(
    keys: [KeyCode], label: String
  ) async throws {
    let rows = try await screen(MenuApp(), [open] + keys.map { listKey($0) })
    let found = lit(rows)
    #expect(found.count == 1)
    #expect(found.first?.hasPrefix(label) == true, "\(found)")
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `choosing a command reports its id and closes the menu`(
    code: KeyCode
  ) async throws {
    let app = MenuApp()
    let rows = try await screen(app, [open, listKey(code)])
    #expect(app.acted == ["logs"])
    #expect(app.toggles == [true, false])
    #expect(!isOpen(rows))
  }

  @Test
  func `a check row reports its new value and keeps the program's`() async throws {
    let app = MenuApp()
    let rows = try await screen(app, [open, listKey(.down), listKey(.enter), open])
    #expect(app.acted == ["follow false"])
    #expect(rows[Row.follow].contains("✔ Tail output"))
  }

  @Test
  func `a radio row reports that it is on`() async throws {
    let app = MenuApp()
    _ = try await screen(app, [open, listKey(.end), listKey(.enter)])
    #expect(app.acted == ["size true"])
  }

  @Test
  func `right goes into a submenu and left comes back to its row`() async throws {
    let toExport = [open, listKey(.down), listKey(.down)]
    let app = MenuApp()
    let inside = try await screen(app, toExport + [listKey(.right)])
    #expect(lit(inside).contains("JSON"), "\(lit(inside))")

    let back = try await screen(MenuApp(), toExport + [listKey(.right), listKey(.left)])
    #expect(lit(back).count == 1)
    #expect(lit(back).first?.hasPrefix("Export") == true, "\(lit(back))")
    #expect(!back.contains { $0.contains("JSON") })

    let chosen = MenuApp()
    let closed = try await screen(chosen, toExport + [listKey(.enter), listKey(.enter)])
    #expect(chosen.acted == ["json"])
    #expect(!isOpen(closed))
  }

  @Test
  func `Escape closes the submenu that shows and then the menu`() async throws {
    let toExport = [open, listKey(.down), listKey(.down), listKey(.right)]
    let once = MenuApp()
    let first = try await screen(once, toExport + [listKey(.escape)])
    #expect(isOpen(first))
    #expect(!first.contains { $0.contains("JSON") })
    #expect(once.toggles == [true])

    let twice = MenuApp()
    let second = try await screen(twice, toExport + [listKey(.escape), listKey(.escape)])
    #expect(!isOpen(second))
    #expect(twice.toggles == [true, false])
  }

  @Test
  func `a row's keys choose it while the menu is closed and while it is open`()
    async throws
  {
    let chord = InputEvent.key(Key(code: .character("l"), modifiers: .super))
    let shut = MenuApp()
    _ = try await screen(shut, [chord])
    #expect(shut.acted == ["logs"])
    #expect(shut.applied.isEmpty)

    let opened = MenuApp()
    _ = try await screen(opened, [open, chord])
    #expect(opened.acted == ["logs"])
  }

  @Test
  func `an open menu takes every other key`() async throws {
    let app = MenuApp()
    _ = try await screen(app, [open, listKey("q"), listKey(.tab), listKey(.left)])
    #expect(app.applied.isEmpty)
    #expect(app.toggles == [true])
  }

  @Test
  func `the program opens the menu at its active row and a person's close holds`()
    async throws
  {
    let app = MenuApp()
    app.programOpen = true
    app.active = "size"
    let rows = try await screen(app, [])
    #expect(lit(rows) == ["Size"])
    #expect(app.toggles.isEmpty)

    let closing = MenuApp()
    closing.programOpen = true
    let closed = try await screen(closing, [listKey(.escape)])
    #expect(!isOpen(closed))
    #expect(closing.toggles == [false])
  }

  @Test(arguments: [true, false])
  func `the page keys move a page in a menu that scrolls`(
    onSubmenuRow: Bool
  ) async throws {
    let items: [MenuItem] = (1...20).map { index in
      let item = MenuItem(
        act: ActionName(stringLiteral: String(index)), label: "Row \(index)")
      return onSubmenuRow && index == 1 ? item.submenu([MenuItem(act: "inner")]) : item
    }
    // Eight rows are in view.
    let rows = try await screen(
      MenuApp(items), [open, listKey(.pageDown)], rows: 11)
    #expect(lit(rows).last == "Row 9", "\(rows)")
  }

  @Test(arguments: [false, true])
  func `a submenu closes when the wheel scrolls its row away`(isInside: Bool) async throws
  {
    let items: [MenuItem] =
      [MenuItem(act: "export", label: "Export").submenu([MenuItem(act: "inner")])]
      + (2...20).map {
        MenuItem(act: ActionName(stringLiteral: String($0)), label: "Row \($0)")
      }
    let into = isInside ? [listKey(.right)] : []

    let rows = try await screen(
      MenuApp(items),
      [open] + into + [
        wheel(.down, Column.menu, 4), wheel(.up, Column.menu, 4),
      ], rows: 11)

    #expect(!rows.contains { $0.contains("Inner") }, "\(rows)")
    #expect(lit(rows) == ["Export  ▸"], "\(rows)")
  }

  @Test
  func `a menu with no rows never opens`() async throws {
    let app = MenuApp([])
    let rows = try await screen(app, [open] + click(Column.trigger, 0))
    #expect(!isOpen(rows))
    #expect(app.toggles.isEmpty)
  }

  @Test
  func `a menu with no row to choose opens with none lit`() async throws {
    let app = MenuApp([MenuItem(act: "a", label: "Alone").disabled()])
    let rows = try await screen(app, [open, listKey(.down), listKey(.enter)])
    #expect(isOpen(rows))
    #expect(lit(rows).isEmpty)
    #expect(app.acted.isEmpty)
  }
}

@Suite
@MainActor
struct MenuPointerTests {
  @Test
  func `a click on the trigger opens the menu and another closes it`() async throws {
    let app = MenuApp()
    let opened = try await screen(app, click(Column.trigger, 0))
    #expect(isOpen(opened))

    let other = MenuApp()
    let closed = try await screen(
      other, click(Column.trigger, 0) + click(Column.trigger, 0))
    #expect(!isOpen(closed))
    #expect(other.toggles == [true, false])
  }

  @Test
  func `a press on a row chooses it`() async throws {
    let app = MenuApp()
    let rows = try await screen(
      app, [open, listClick(column: Column.menu, row: Row.follow)])
    #expect(app.acted == ["follow false"])
    #expect(!isOpen(rows))
  }

  @Test(arguments: [Row.header, Row.pin, Row.pin + 1, 1])
  func `a press on a header, a disabled row or the ring does nothing`(
    row: Int
  ) async throws {
    let app = MenuApp()
    let rows = try await screen(app, [open] + click(Column.menu, row))
    #expect(isOpen(rows))
    #expect(app.acted.isEmpty)
    #expect(lit(rows).first?.hasPrefix("Open logs") == true)
  }

  @Test
  func `a press outside the menu closes it and goes no further`() async throws {
    let app = MenuApp()
    let rows = try await screen(app, [open] + click(5, 12))
    #expect(!isOpen(rows))
    #expect(app.toggles == [true, false])
    #expect(app.applied.isEmpty)
  }

  @Test
  func `the cursor follows the pointer and opens the submenu it lands on`() async throws {
    let app = MenuApp()
    let over = try await screen(app, [open, move(Column.menu, Row.export)])
    #expect(lit(over).first?.hasPrefix("Export") == true)
    #expect(over.contains { $0.contains("JSON") })

    let off = try await screen(
      MenuApp(),
      [open, move(Column.menu, Row.export), move(Column.menu, Row.size)])
    #expect(lit(off) == ["Size"])
    #expect(!off.contains { $0.contains("JSON") })

    let disabled = try await screen(MenuApp(), [open, move(Column.menu, Row.pin)])
    #expect(lit(disabled).first?.hasPrefix("Open logs") == true)
  }

  @Test
  func `a press on a submenu row goes into its submenu and again closes it`()
    async throws
  {
    let press = listClick(column: Column.menu, row: Row.export)
    let inside = try await screen(MenuApp(), [open, press])
    #expect(lit(inside).contains("JSON"), "\(inside)")

    let shut = try await screen(MenuApp(), [open, press, press])
    #expect(!shut.contains { $0.contains("JSON") })
    #expect(isOpen(shut))
  }

  @Test
  func `a press on a submenu's row chooses it`() async throws {
    let app = MenuApp()
    let over = try await screen(app, [open, move(Column.menu, Row.export)])
    let row = try #require(over.firstIndex { $0.contains("CSV") })
    let other = MenuApp()
    let closed = try await screen(
      other,
      [
        open, move(Column.menu, Row.export),
        listClick(column: Column.submenu, row: row),
      ])
    #expect(other.acted == ["csv"], "\(closed)")
    #expect(!isOpen(closed))
  }

  @Test
  func `the pointer and a press reach the rows of a submenu`() async throws {
    let events = [open, move(Column.menu, Row.export)]
    let shown = try await screen(MenuApp(), events)
    let csv = try #require(spot(of: "CSV", in: shown))

    let over = try await screen(MenuApp(), events + [move(csv.column, csv.row)])
    let app = MenuApp()
    let pressed = try await screen(
      app, events + click(csv.column, csv.row))

    #expect(lit(over).contains("CSV"), "\(over)")
    #expect(app.acted == ["csv"], "\(pressed)")
    #expect(!isOpen(pressed))
  }

  @Test
  func `the pointer and a press reach the rows of a submenu of a submenu`() async throws {
    var events = [open]
    var rows = try await screen(MenuApp(nested), events)
    for text in ["Export", "Format", "Spaces"] {
      let target = try #require(spot(of: text, in: rows), "\(rows)")
      events.append(move(target.column, target.row))
      rows = try await screen(MenuApp(nested), events)
    }
    let spaces = try #require(spot(of: "Spaces", in: rows))

    let app = MenuApp(nested)
    let pressed = try await screen(app, events + click(spaces.column, spaces.row))

    #expect(lit(rows).contains("Spaces"), "\(rows)")
    #expect(app.acted == ["spaces"], "\(pressed)")
    #expect(!isOpen(pressed))
  }

  @Test
  func `the wheel scrolls the menu and leaves the cursor`() async throws {
    let items: [MenuItem] = (1...20).map {
      MenuItem(act: ActionName(stringLiteral: String($0)), label: "Row \($0)")
    }
    let app = MenuApp(items)
    let rows = try await screen(
      app, [open, wheel(.down, Column.menu, 4)], rows: 11)
    #expect(rows[2].contains("Row 4"), "\(rows)")
    #expect(lit(rows).isEmpty)

    let outside = try await screen(
      MenuApp(items), [open, wheel(.down, 5, 4)], rows: 11)
    #expect(outside[2].contains("Row 1"))
  }

  @Test
  func `a disabled menu does not open`() async throws {
    let rows = try await listScreen(
      of: {
        ListViewApp {
          Menu("More", items: [MenuItem(act: "one")]).keyboardShortcut("m").disabled()
        }
      }, columns: 40, rows: 6,
      keys: [listKey("m")] + click(2, 0)
    ).rows.map { $0.map { String($0.cell.character) }.joined() }
    #expect(!isOpen(rows))
  }

  @Test
  func `a press on the label of a menu's field opens it`() async throws {
    let rows = try await listScreen(
      of: {
        ListViewApp { Field("View") { Menu("More", items: [MenuItem(act: "one")]) } }
      },
      columns: 40, rows: 8, keys: click(0, 0)
    ).rows.map { $0.map { String($0.cell.character) }.joined() }
    #expect(rows[0].hasPrefix("View"), "\(rows)")
    #expect(isOpen(rows), "\(rows)")
  }
}

/// How the program takes a menu away: it disables it, disables the content around it, or
/// empties it.
private enum Removal: CaseIterable {
  case disabled
  case disabledContent
  case emptied
}

@Suite
@MainActor
struct MenuRuleTests {
  @Test
  func `nothing inside a disabled submenu row can be chosen by key or active`()
    async throws
  {
    let items: [MenuItem] = [
      MenuItem(act: "other"),
      MenuItem(act: "share", label: "Share")
        .submenu([MenuItem(act: "copy", label: "Copy").keyboardShortcut("c")])
        .disabled(),
    ]
    let app = MenuApp(items)
    let rows = try await screen(app, [open, listKey("c")])
    #expect(app.acted.isEmpty)
    #expect(isOpen(rows))

    let named = MenuApp(items)
    named.active = "copy"
    let opened = try await screen(named, [open])
    #expect(!opened.contains { $0.contains("Copy") }, "\(opened)")
    #expect(lit(opened) == ["Other"], "\(opened)")
  }

  @Test
  func `a disabled row's keys do nothing`() async throws {
    let app = MenuApp([
      MenuItem(act: "other"),
      MenuItem(act: "pin", label: "Pin").keyboardShortcut("p").disabled(),
    ])
    let rows = try await screen(app, [open, listKey("p")])
    #expect(app.acted.isEmpty)
    #expect(isOpen(rows))
  }

  @Test
  func `the action is reported before the toggle that closes`() async throws {
    let app = MenuApp()
    _ = try await screen(app, [open, listKey(.enter)])
    #expect(app.reports == ["toggle", "action", "toggle"])
  }

  @Test(arguments: [1, 2])
  func `the page keys move a page in a submenu that scrolls`(depth: Int) async throws {
    var inner = numbered(20)
    if depth == 2 {
      inner = [MenuItem(act: "more", label: "More").submenu(inner)]
    }
    let items = [MenuItem(act: "export", label: "Export").submenu(inner)]
    let into = [open] + Array(repeating: listKey(.right), count: depth)

    // The submenu has the whole window: nine rows are in view.
    let down = try await screen(MenuApp(items), into + [listKey(.pageDown)], rows: 11)
    // The submenu starts above its item, so its lit row can be above that one.
    #expect(lit(down).contains("Row 10"), "\(down)")

    let back = try await screen(
      MenuApp(items), into + [listKey(.pageDown), listKey(.pageUp)], rows: 11)
    #expect(lit(back).contains("Row 1"), "\(back)")
  }

  // The menu hangs under its trigger, so it has eight rows in view and the submenu nine.
  @Test(arguments: [(0, "Row 8"), (1, "Row 9")])
  func `the page keys page a ring whose lit row shows a submenu`(
    depth: Int, landing: String
  ) async throws {
    var items =
      [
        MenuItem(act: "more", label: "More").submenu([
          MenuItem(act: "last", label: "Last")
        ])
      ]
      + numbered(20)
    if depth == 1 {
      items = [MenuItem(act: "export", label: "Export").submenu(items)]
    }
    let into = [open] + Array(repeating: listKey(.right), count: depth)

    // A page from "More", the first row, lands as many rows below it.
    let down = try await screen(MenuApp(items), into + [listKey(.pageDown)], rows: 11)
    #expect(lit(down).contains(landing), "\(down)")
  }

  @Test(arguments: [1, 2])
  func `an open submenu lists each page key once`(depth: Int) {
    var items = numbered(20)
    for level in 0..<depth {
      items = [
        MenuItem(act: ActionName(stringLiteral: "in-\(level)"), label: "In").submenu(
          items)
      ]
    }
    let app = MenuApp(items)
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 80, rows: 11))
    for event in [open] + Array(repeating: listKey(.right), count: depth) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(event)
      graph.update()
    }
    graph.layoutIfNeeded()

    let pages = DeclaredKey.legendKeys(from: graph.keyDeclarations())
      .filter { $0.declaration.label == "page" }
    #expect(pages.map(\.declaration.key) == [KeyPattern(.pageUp), KeyPattern(.pageDown)])
  }

  @Test
  func `a page counts rows of two lines once`() async throws {
    let rows = try await screen(
      MenuApp(numbered(20, isDetailed: true)), [open, listKey(.pageDown)], rows: 11)
    #expect(lit(rows).first == "Row 5", "\(rows)")
  }

  @Test
  func `a page stops at the last row and the first`() async throws {
    let items = numbered(20)
    let end = try await screen(
      MenuApp(items), [open, listKey(.end), listKey(.pageDown)], rows: 11)
    #expect(lit(end) == ["Row 20"], "\(end)")

    let home = try await screen(
      MenuApp(items), [open, listKey(.down), listKey(.pageUp)], rows: 11)
    #expect(lit(home) == ["Row 1"], "\(home)")
  }

  @Test
  func `the cursor comes back to the submenu's row with the pointer`() async throws {
    let toExport = [open, move(Column.menu, Row.export), listKey(.right)]
    let app = MenuApp()
    let over = try await screen(app, toExport + [move(Column.menu + 1, Row.export)])
    #expect(lit(over).count == 1, "\(lit(over))")
    #expect(lit(over).first?.hasPrefix("Export") == true, "\(lit(over))")

    let entered = MenuApp()
    let inside = try await screen(
      entered, toExport + [move(Column.menu + 1, Row.export), listKey(.enter)])
    #expect(entered.acted.isEmpty, "\(inside)")
    #expect(lit(inside).contains("JSON"), "\(lit(inside))")
  }

  @Test
  func `a submenu opens beside its own row among rows of one label`() async throws {
    let items = [
      MenuItem(act: "a", label: "Open").submenu([MenuItem(act: "here")]),
      MenuItem(act: "b", label: "Open").submenu([MenuItem(act: "there")]),
    ]
    let rows = try await screen(MenuApp(items), [open, listKey(.down)])
    let second = try #require(rows.lastIndex { $0.contains("Open") })
    #expect(rows[second].contains("There"), "\(rows)")
  }

  @Test
  func `a submenu over a narrow menu leaves both lines of its row in sight`() async throws
  {
    let items: [MenuItem] =
      numbered(4)
      + [
        MenuItem(act: "export", label: "Export").detail("As a file of yours")
          .submenu([MenuItem(act: "json"), MenuItem(act: "csv")])
      ]
    let rows = try await screen(
      narrow: MenuApp(items), [open, listKey(.end), listKey(.right)])
    #expect(rows.contains { $0.contains("Json") }, "\(rows)")
    #expect(rows.contains { $0.contains("As a file of yours") }, "\(rows)")
  }

  @Test
  func `the cursor goes to the next row when its submenu's row goes`() async throws {
    let app = MenuApp([
      MenuItem(act: "first"),
      MenuItem(act: "export", label: "Export").submenu([MenuItem(act: "inner")]),
      MenuItem(act: "third"),
    ])
    app.onResize[15] = { $0.items.remove(at: 1) }
    let rows = try await screen(
      app, [open, listKey(.down), listKey(.right), resize(80, 15)])
    #expect(lit(rows) == ["Third"], "\(rows)")
  }

  @Test
  func `the cursor goes to the next row when its row goes`() async throws {
    let app = MenuApp([
      MenuItem(act: "first"), MenuItem(act: "second"), MenuItem(act: "third"),
      MenuItem(act: "fourth"),
    ])
    app.onResize[15] = { $0.items.remove(at: 2) }
    let rows = try await screen(
      app, [open, listKey(.down), listKey(.down), resize(80, 15)])
    #expect(lit(rows) == ["Fourth"], "\(rows)")
  }

  @Test(arguments: [
    (KeyCode.home, [KeyCode](), "Row 1"),
    (.end, [.end], "Row 20"),
  ])
  func `a key that leaves the cursor where it is brings it into sight`(
    key: KeyCode, before: [KeyCode], label: String
  ) async throws {
    let direction: MouseScrollDirection = before.isEmpty ? .down : .up
    let rows = try await screen(
      MenuApp(numbered(20)),
      [open] + before.map { listKey($0) }
        + [wheel(direction, Column.menu, 4), wheel(direction, Column.menu, 4)]
        + [listKey(key)],
      rows: 11)
    #expect(lit(rows) == [label], "\(rows)")
  }

  @Test
  func `right on a row scrolled out of sight brings it back with its submenu`()
    async throws
  {
    var items = numbered(20)
    items[0] = MenuItem(act: "export", label: "Export").submenu([MenuItem(act: "inner")])
    let rows = try await screen(
      MenuApp(items), [open, wheel(.down, Column.menu, 4), listKey(.right)], rows: 11)
    #expect(lit(rows).contains("Inner"), "\(rows)")
  }

  @Test
  func `a smaller window keeps the cursor in sight`() async throws {
    let toTen = [open] + Array(repeating: listKey(.down), count: 9)
    let rows = try await screen(
      MenuApp(numbered(12)), toTen + [resize(80, 8)])
    #expect(lit(rows) == ["Row 10"], "\(rows)")
  }

  @Test
  func `a row of two lines comes into sight whole`() async throws {
    let rows = try await screen(
      MenuApp(numbered(20, isDetailed: true)),
      [open] + Array(repeating: listKey(.down), count: 4), rows: 11)
    #expect(rows.contains { $0.contains("Detail 5") }, "\(rows)")
  }

  @Test
  func `a window grown after scrolling keeps the last row at the foot`() async throws {
    let wheels = Array(repeating: wheel(.down, Column.menu, 4), count: 10)
    let rows = try await screen(
      MenuApp(numbered(20)),
      [open] + wheels + [resize(80, 16), wheel(.up, Column.menu, 4)], rows: 11)
    // Grown to thirteen rows of twenty, it starts at the eighth, and a step up shows
    // three more.
    #expect(rows[2].contains("Row 5 "), "\(rows)")
  }

  @Test(arguments: Removal.allCases, [true, false])
  private func
    `a menu disabled or emptied while open closes without a toggle and stays closed`(
      removal: Removal, isPrograms: Bool
    ) async throws
  {
    // The program takes the menu away at fifteen rows and gives it back at fourteen.
    func app() -> MenuApp {
      let app = MenuApp()
      app.programOpen = isPrograms
      app.onResize[15] = { app in
        switch removal {
        case .disabled: app.disabled = true
        case .disabledContent: app.disablesContent = true
        case .emptied: app.items = []
        }
      }
      app.onResize[14] = { app in
        app.disabled = false
        app.disablesContent = false
        app.items = MenuApp.sample
      }
      return app
    }
    let opening = isPrograms ? [] : [open]
    let toggles = isPrograms ? [] : [true]
    let away = opening + [resize(80, 15)]
    let back = away + [resize(80, 14)]

    let gone = app()
    #expect(!isOpen(try await screen(gone, away)))
    #expect(gone.toggles == toggles)

    let returned = app()
    let rows = try await screen(returned, back)
    #expect(!isOpen(rows), "\(rows)")
    #expect(returned.toggles == toggles)

    let again = app()
    #expect(isOpen(try await screen(again, back + [open])))
    #expect(again.toggles == toggles + [true])
  }

  @Test(arguments: [Removal.disabled, .disabledContent], [true, false])
  private func
    `a menu the program opens while disabled waits closed and shows once enabled`(
      removal: Removal, redraws: Bool
    ) async throws
  {
    // Disabled from the start, redrawn so at fifteen rows, and enabled at fourteen.
    func app() -> MenuApp {
      let app = MenuApp()
      app.programOpen = true
      app.disabled = removal == .disabled
      app.disablesContent = removal == .disabledContent
      app.onResize[15] = { $0.items.append(MenuItem(act: "new", label: "New")) }
      app.onResize[14] = { app in
        app.disabled = false
        app.disablesContent = false
      }
      return app
    }
    let away = redraws ? [resize(80, 15)] : []

    let waiting = app()
    let closed = try await screen(waiting, away)
    #expect(!isOpen(closed), "\(closed)")
    #expect(waiting.toggles.isEmpty)

    let enabled = app()
    let rows = try await screen(enabled, away + [resize(80, 14)])
    #expect(isOpen(rows), "\(rows)")
    #expect(enabled.toggles.isEmpty)
  }

  @Test
  func `a submenu row shows no key and takes none`() async throws {
    let app = MenuApp([
      MenuItem(act: "other"),
      MenuItem(act: "export", label: "Export").keyboardShortcut("e").submenu([
        MenuItem(act: "inner")
      ]),
    ])
    let rows = try await screen(app, [open, listKey("e")])
    let row = try #require(rows.first { $0.contains("Export") })
    #expect(row.contains(/Export +▸/), "\(row)")
    #expect(lit(rows) == ["Other"], "\(rows)")
  }
}
