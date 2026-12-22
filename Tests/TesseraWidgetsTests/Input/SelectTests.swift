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
  /// Whether the program holds `open`, and mirrors into it what the select reports.
  var holdsOpen = false
  var isOpen = false
  var mirrorsOpen = true
  var active: String?
  var total: Int?
  var size: ControlSize?
  var width: Int?
  /// Whether a line of text stands under the select.
  var isFollowed = false
  var asks = false
  var disablesContent = false
  /// What the program does on each resize to more than 12 rows, in turn; disabling the
  /// select when it has nothing else to do.
  var changes: [(SelectApp) -> Void] = []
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
    if holdsOpen {
      control = control.open(isOpen)
    }
    if let active {
      control = control.active(active)
    }
    if let total {
      control = control.total(total)
    }
    if let size {
      control = control.controlSize(size)
    }
    return
      control
      .onChange {
        self.reports.append("change \($0)")
        if self.answers {
          self.selection = $0
        }
      }
      .onToggle {
        self.reports.append("toggle \($0)")
        if self.mirrorsOpen {
          self.isOpen = $0
        }
      }
      .onEdit { self.reports.append("edit \($0) \($1)") }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if isAtBottom {
        Spacer()
      }
      if isInField {
        Field("Region") { control }
      } else if let width {
        control.frame(width: width)
      } else {
        control.disabledContent(disablesContent)
      }
      if isFollowed {
        Text("after")
      }
      if asks {
        Cover()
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
      if changes.isEmpty {
        isDisabled = true
      } else {
        changes.removeFirst()(self)
      }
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

/// A view that opens a layer over the page, which takes the focus.
private struct Cover: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "cover")
  }

  var body: some View {
    EmptyView()
      .layer(
        isOpen: true, policy: .exclusive, placement: .screen(.bottom),
        closeEvent: { _ in DescribedEvent(name: "closed") },
        content: { Button("Sure") })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// The input on which the program makes its `count`th change.
private func change(_ count: Int = 1) -> InputEvent {
  .resize(TerminalSize(columns: 30, rows: 12 + count))
}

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

  @Test
  func `a letter typed on a closed select whose open the program holds is the query`()
    async throws
  {
    let app = SelectApp()
    app.isSearchable = true
    app.holdsOpen = true
    let rows = try await screen(app, [tab, listKey("g")])

    #expect(app.reports == ["toggle true", "edit g 1"])
    #expect(current(rows) == "gamma")
  }

  @Test
  func `the program opening a menu a person has opened leaves the cursor`() async throws {
    let app = SelectApp()
    app.holdsOpen = true
    app.mirrorsOpen = false
    app.changes = [{ $0.isOpen = true }]
    let rows = try await screen(app, [tab, enter, down, change()])

    #expect(current(rows) == "gamma")
  }

  @Test
  func `the program opens and closes the menu without being told`() async throws {
    let app = SelectApp()
    app.holdsOpen = true
    app.isOpen = true
    app.changes = [{ $0.isOpen = false }]
    let opened = try await screen(app, [tab])
    let closed = try await screen(app, [change()])

    #expect(isOpen(opened))
    #expect(!isOpen(closed))
    #expect(app.reports.isEmpty)
  }

  @Test
  func `the cursor follows active, at the opening and as it changes`() async throws {
    let app = SelectApp()
    app.active = "gamma"
    app.changes = [{ $0.active = "alpha" }]
    let opened = try await screen(app, [tab, enter])
    #expect(current(opened) == "gamma")

    app.active = "gamma"
    app.changes = [{ $0.active = "alpha" }]
    let changed = try await screen(app, [tab, enter, change()])
    #expect(current(changed) == "alpha")
  }

  @Test(arguments: ["escape", "outside press", "choice"])
  func `closing on a query reports it empty`(closing: String) async throws {
    let app = SelectApp()
    app.isSearchable = true
    let events =
      switch closing {
      case "escape": [escape]
      case "choice": [enter]
      default: [press(column: 5, row: 10)]
      }
    _ = try await screen(app, [tab, listKey("g")] + events)

    let change = closing == "choice" ? ["change gamma"] : []
    #expect(
      app.reports
        == ["toggle true", "edit g 1"] + change + ["edit  0", "toggle false"])
  }

  @Test(arguments: ["disabled", "focus lost", "program close"])
  func `a menu closed without the person reopens on every option and no query`(
    closing: String
  ) async throws {
    let app = SelectApp()
    app.isSearchable = true
    let events: [InputEvent]
    switch closing {
    case "disabled":
      app.changes = [{ $0.isDisabled = true }, { $0.isDisabled = false }]
      events = [change(1), change(2), tab, enter]
    case "focus lost":
      app.changes = [{ $0.asks = true }, { $0.asks = false }]
      events = [change(1), change(2), enter]
    default:
      app.holdsOpen = true
      app.changes = [{ $0.isOpen = false }]
      events = [change(1), enter]
    }
    let rows = try await screen(app, [tab, listKey("g")] + events)

    #expect(
      app.reports == ["toggle true", "edit g 1", "edit  0", "toggle true"])
    #expect(rows[0].contains("3") && !rows[0].contains("g"))
    #expect(rows.contains { $0.contains("alpha") })
    #expect(rows.contains { $0.contains("gamma") })
  }

  @Test
  func `a menu closes when focus moves to a layer opened over it`() async throws {
    let app = SelectApp()
    app.changes = [{ $0.asks = true }]
    let rows = try await screen(app, [tab, enter, change()])

    #expect(!rows.contains { $0.contains("gamma") })
  }

  @Test
  func `disabling the content around an open menu closes it`() async throws {
    let app = SelectApp()
    app.changes = [{ $0.disablesContent = true }, { $0.disablesContent = false }]
    let rows = try await screen(app, [tab, enter, change(1), change(2)])

    #expect(!isOpen(rows))
  }

  @Test
  func `a press released off the trigger does not open the menu`() async throws {
    let app = SelectApp()
    let rows = try await screen(
      app,
      [press(column: 5, row: 0), mouse(.release(.left), column: 5, row: 5)])

    #expect(!isOpen(rows))
  }

  @Test
  func `a press on the query in the field places its caret`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    _ = try await screen(
      app,
      [tab, listKey("a"), listKey("l"), press(column: 2, row: 0), listKey("x")])

    #expect(app.reports.suffix(1) == ["edit axl 2"])
  }

  @Test
  func `space is part of a query`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    _ = try await screen(app, [tab, listKey("a"), listKey(" ")])

    #expect(app.reports == ["toggle true", "edit a 1", "edit a  2"])
  }

  @Test
  func `a query puts the cursor on its first match`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, enter, listKey("a")])

    #expect(current(rows) == "alpha")
  }

  @Test
  func `a letter typed again moves to the next option that starts with it`() async throws
  {
    let app = SelectApp(["ant", "ape", "bee"], selection: "bee")
    let rows = try await screen(app, [tab, enter, listKey("a"), listKey("a")])

    #expect(current(rows) == "ape")
  }

  @Test
  func `the cursor keeps its place when its option is disabled`() async throws {
    let app = SelectApp(["alpha", "beta", "gamma", "delta"])
    app.changes = [{ $0.options[2] = SelectOption("gamma").disabled() }]
    let rows = try await screen(app, [tab, enter, down, change()])

    #expect(current(rows) == "delta")
  }

  @Test
  func `the cursor goes to an active option that arrives after the menu opens`()
    async throws
  {
    let app = SelectApp()
    app.active = "delta"
    app.changes = [{ $0.options.append("delta") }]
    let rows = try await screen(app, [tab, enter, change()])

    #expect(current(rows) == "delta")
  }

  @Test
  func `an empty reason draws no line`() async throws {
    let app = SelectApp()
    app.reason = ""
    app.isFollowed = true
    let rows = try await screen(app, [])

    #expect(rows[1].hasPrefix("after"))
  }

  @Test
  func `a framed field too narrow for its count shows the query instead`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    app.total = 2_400
    app.width = 12
    let rows = try await screen(app, [tab, listKey("a"), listKey("s")])

    #expect(rows[0].contains("as"))
    #expect(!rows[0].contains("2400"))
  }

  @Test
  func `a small searchable select types its query at the head of its menu`() async throws
  {
    let app = SelectApp(["eu", "us"], selection: "eu")
    app.isSearchable = true
    app.size = .sm
    app.isFollowed = true
    let closed = try await screen(app, [])
    let rows = try await screen(app, [tab, enter, listKey("z"), listKey("q")])

    #expect(rows[0] == closed[0])
    #expect(rows.dropFirst().contains { $0.contains("zq") })
  }

  @Test
  func `no key chooses while no option shows`() async throws {
    let app = SelectApp()
    _ = try await screen(app, [tab, enter, down, enter, listKey(" ")], rows: 2)

    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a short window drops the query's head to show an option`() async throws {
    let app = SelectApp()
    app.isSearchable = true
    app.variant = .quiet
    let rows = try await screen(app, [tab, enter], rows: 4)

    #expect(current(rows) == "beta")
  }

  @Test
  func `a detail wider than a narrow menu leaves the ring whole`() async throws {
    var option = SelectOption("opus")
    option.detail = "$3 / $15"
    let app = SelectApp([option], selection: "opus")
    let rows = try await screen(app, [tab, enter], columns: 10)

    #expect(rows[2].hasPrefix("│"))
    #expect(rows[2].hasSuffix("│"))
    #expect(rows[2].contains("op…"))
  }
}
