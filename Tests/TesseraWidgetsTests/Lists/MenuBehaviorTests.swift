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
      MenuItem("logs", label: "Open logs").keyboardShortcut("cmd", "l"),
      MenuItem("follow", label: "Tail output").checked(),
      "-",
      MenuItem("pin", label: "Bookmark").disabled(reason: "Needs a sidebar"),
      MenuItem("export", label: "Export")
        .submenu([MenuItem("json", label: "JSON"), MenuItem("csv", label: "CSV")]),
      MenuItem("size", label: "Size").radio("sort"),
    ]
  }

  var items: [MenuItem]
  var programOpen = false
  var active: String?
  var toggles: [Bool] = []
  var acted: [String] = []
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
          .onToggle { [self] isOpen in toggles.append(isOpen) }
          .onAction { [self] id, checked in
            acted.append(checked.map { "\(id) \($0)" } ?? id)
          }
      }
      Spacer()
    }
  }

  init(_ items: [MenuItem] = MenuApp.sample) {
    self.items = items
  }

  func apply(_ event: InputEvent) {
    if case .resize = event {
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
private let nested: [MenuItem] = [
  MenuItem("export", label: "Export").submenu([
    MenuItem("format", label: "Format").submenu(["tabs", "spaces"]),
    "csv",
  ]),
  "size",
]

private let open = listKey("m")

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
  func `a row's keys choose it while the menu is open and not while it is closed`()
    async throws
  {
    let chord = InputEvent.key(Key(code: .character("l"), modifiers: .super))
    let shut = MenuApp()
    _ = try await screen(shut, [chord])
    #expect(shut.acted.isEmpty)
    #expect(shut.applied == [chord])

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
      let item = MenuItem(Act(stringLiteral: String(index)), label: "Row \(index)")
      return onSubmenuRow && index == 1 ? item.submenu(["inner"]) : item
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
      [MenuItem("export", label: "Export").submenu(["inner"])]
      + (2...20).map { MenuItem(Act(stringLiteral: String($0)), label: "Row \($0)") }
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
    let app = MenuApp([MenuItem("a", label: "Alone").disabled()])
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
      MenuItem(Act(stringLiteral: String($0)), label: "Row \($0)")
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
          Menu("More", items: ["one"]).keyboardShortcut("m").disabled()
        }
      }, columns: 40, rows: 6,
      keys: [listKey("m")] + click(2, 0)
    ).rows.map { $0.map { String($0.cell.character) }.joined() }
    #expect(!isOpen(rows))
  }
}
