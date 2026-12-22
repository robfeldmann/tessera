import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One select, the program holding its value and what it was told.
@MainActor
private final class SelectApp: @MainActor Application {
  var options: [SelectOption]
  var selection: String?
  var isSearchable = false
  var variant: SelectVariant?
  var isDisabled = false
  var reason: String?
  /// Whether the select stands on the last row of the screen.
  var isAtBottom = false
  var isInField = false
  /// Whether the program sets `selection` to what the select asks for.
  var answers = true
  private(set) var reports: [String] = []
  /// The presses no view took.
  private(set) var presses = 0

  private var control: some View {
    var control = Select(options, selection: selection)
      .search(isSearchable)
      .disabled(isDisabled)
    if let variant {
      control = control.variant(variant)
    }
    if let reason {
      control = control.disabled(reason: reason)
    }
    return
      control
      .onChange {
        self.reports.append("change \($0)")
        if self.answers {
          self.selection = $0
        }
      }
      .onToggle { self.reports.append("toggle \($0)") }
      .onEdit { self.reports.append("edit \($0) \($1)") }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if isAtBottom {
        Spacer()
      }
      if isInField {
        Field("Region") { control }
      } else {
        control
      }
      if !isAtBottom {
        Spacer()
      }
    }
  }

  init(
    _ options: [SelectOption] = ["alpha", "beta", "gamma"],
    selection: String? = "beta"
  ) {
    self.options = options
    self.selection = selection
  }

  func apply(_ event: InputEvent) {
    switch event {
    // The one input an open menu leaves to the program, which disables the select.
    case .resize(let size) where size.rows > 12:
      isDisabled = true
    case .mouse(let mouse):
      if case .press = mouse.kind {
        presses += 1
      }
    default:
      break
    }
  }
}

private let tab = listKey(.tab)
private let enter = listKey(.enter)
private let escape = listKey(.escape)
private let up = listKey(.up)
private let down = listKey(.down)

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func press(column: Int, row: Int) -> InputEvent {
  mouse(.press(.left), column: column, row: row)
}

private func click(column: Int, row: Int) -> [InputEvent] {
  [press(column: column, row: row), mouse(.release(.left), column: column, row: row)]
}

/// The rows of the screen `app` shows after `events`.
@MainActor
private func screen(
  _ app: SelectApp, _ events: [InputEvent], columns: Int = 30, rows: Int = 12
) async throws -> [String] {
  try await listScreen(of: { app }, columns: columns, rows: rows, keys: events).rows
    .map { row in
      row.map { $0.isContinuation ? "" : String($0.cell.character) }.joined()
    }
}

/// Whether the menu shows on `rows`.
private func isOpen(_ rows: [String]) -> Bool {
  rows.contains { $0.contains("╭") }
}

/// The text of the row the cursor is on.
private func current(_ rows: [String]) -> String? {
  rows.first { $0.contains("▌") }.map {
    $0.filter { !"│▌✔█".contains($0) }
      .trimmingCharacters(in: .whitespaces)
  }
}

@Suite
@MainActor
struct SelectTests {
  @Test
  func `enter opens the menu with the cursor on the value`() async throws {
    let app = SelectApp()
    let rows = try await screen(app, [tab, enter])
    #expect(current(rows) == "beta")
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `space and the down arrow open the menu too`() async throws {
    for key in [listKey(" "), down] {
      let app = SelectApp()
      let rows = try await screen(app, [tab, key])
      #expect(isOpen(rows))
      #expect(app.reports == ["toggle true"])
    }
  }

  @Test
  func `choosing reports the value and closes the menu`() async throws {
    let app = SelectApp()
    let rows = try await screen(app, [tab, enter, down, enter])
    #expect(app.reports == ["toggle true", "change gamma", "toggle false"])
    #expect(!isOpen(rows))
    #expect(rows[0].contains("gamma"))
  }

  @Test
  func `the trigger keeps the program's value until it answers`() async throws {
    let app = SelectApp()
    app.answers = false
    let rows = try await screen(app, [tab, enter, down, enter])
    #expect(app.reports.contains("change gamma"))
    #expect(rows[0].contains("beta"))
  }

  @Test
  func `choosing the current value reports no change`() async throws {
    let app = SelectApp()
    _ = try await screen(app, [tab, enter, enter])
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `escape closes the menu without choosing`() async throws {
    let app = SelectApp()
    let rows = try await screen(app, [tab, enter, down, escape])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `the arrows pass a disabled option and go round the ends`() async throws {
    let options: [SelectOption] = [
      "alpha", SelectOption("beta").disabled(), "gamma",
    ]
    for key in [down, up] {
      let app = SelectApp(options, selection: "alpha")
      _ = try await screen(app, [tab, enter, key, enter])
      #expect(app.reports.contains("change gamma"))
    }
  }

  @Test
  func `a letter moves the cursor to the option that starts with it`() async throws {
    let app = SelectApp()
    let rows = try await screen(app, [tab, enter, listKey("g")])
    #expect(current(rows) == "gamma")
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a letter opens a searchable select with it as the query`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, listKey("g")])
    #expect(app.reports == ["toggle true", "edit g 1"])
    #expect(current(rows) == "gamma")
    #expect(!rows.contains { $0.contains("alpha") })
    #expect(rows[0].contains("1"))
  }

  @Test
  func `a query that matches nothing says so and enter chooses nothing`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, listKey("z"), enter])
    #expect(rows.contains { $0.contains("Nothing found") })
    #expect(app.reports == ["toggle true", "edit z 1"])
  }

  @Test
  func `a click opens the menu and a press on an option chooses it`() async throws {
    let app = SelectApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [press(column: 5, row: 4)])
    #expect(app.reports == ["toggle true", "change gamma", "toggle false"])
    #expect(!isOpen(rows))
  }

  @Test
  func `the cursor follows the pointer over the options`() async throws {
    let app = SelectApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [mouse(.move, column: 5, row: 2)])
    #expect(current(rows) == "alpha")
  }

  @Test
  func `a press outside closes the menu and goes no further`() async throws {
    let app = SelectApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [press(column: 5, row: 10)])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
    #expect(app.presses == 0)
  }

  @Test
  func `a press on the trigger of an open select closes it`() async throws {
    let app = SelectApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + click(column: 5, row: 0))
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `a press on the label of its field opens the menu`() async throws {
    let app = SelectApp()
    app.isInField = true
    let rows = try await screen(app, click(column: 1, row: 0))
    #expect(isOpen(rows))
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a select disabled while open closes without reporting`() async throws {
    let app = SelectApp()
    let resize = InputEvent.resize(TerminalSize(columns: 30, rows: 13))
    let rows = try await screen(app, [tab, enter, resize])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a disabled select does not open`() async throws {
    let app = SelectApp()
    app.isDisabled = true
    let rows = try await screen(app, [tab, enter] + click(column: 5, row: 0))
    #expect(!isOpen(rows))
    #expect(app.reports.isEmpty)
  }

  @Test
  func `a quiet select draws the reason it is disabled in full`() async throws {
    let app = SelectApp()
    app.variant = .quiet
    app.reason = "Locked by the plan"
    let rows = try await screen(app, [])
    #expect(rows[1].contains("Locked by the plan"))
  }

  @Test
  func `a select on the last row opens its menu above`() async throws {
    let app = SelectApp()
    app.isAtBottom = true
    let rows = try await screen(app, [tab, enter], rows: 8)
    #expect(rows[7].contains("beta"))
    #expect(rows[2].contains("╭"))
    #expect(rows[6].contains("╰"))
  }

  @Test
  func `a list longer than the screen shows the cursor`() async throws {
    let options = (1...20).map { SelectOption("option \($0)") }
    let app = SelectApp(options, selection: "option 15")
    let opened = try await screen(app, [tab, enter], rows: 8)
    #expect(current(opened) == "option 15")
    let moved = try await screen(
      SelectApp(options, selection: "option 15"),
      [tab, enter] + Array(repeating: down, count: 5), rows: 8)
    #expect(current(moved) == "option 20")
  }

  @Test
  func `wide characters are cut whole in a narrow menu`() async throws {
    let app = SelectApp(["東京リージョン東京リージョン"], selection: nil)
    let rows = try await screen(app, [tab, enter], columns: 16)
    #expect(current(rows)?.hasSuffix("…") == true)
    #expect(rows[2].hasSuffix("│"))
  }

  @Test
  func `a press on the query at the head of a menu places its caret`() async throws {
    let app = SelectApp(selection: "beta")
    app.isSearchable = true
    app.variant = .quiet
    // The query `al` starts two cells in, on the row under the ring.
    _ = try await screen(
      app, [tab, listKey("a"), listKey("l"), press(column: 3, row: 2), listKey("x")])
    #expect(app.reports.suffix(1) == ["edit axl 2"])
  }
}
