import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// One picker, the program holding its value and what it was told.
@MainActor
private final class PickerApp: @MainActor Application {
  var options: [Choice<String>]
  var selection: String?
  var isSearchable = false
  var style = PickerStyle.automatic
  var label: String?
  var placeholder: String?
  var isDisabled = false
  var reason: String?
  /// Whether the picker stands on the last row of the screen.
  var isAtBottom = false
  var isInField = false
  /// Whether the program holds `open`, and mirrors into it what the picker reports.
  var holdsOpen = false
  var isOpen = false
  var mirrorsOpen = true
  var active: String?
  /// The query the program holds, mirrored from what the picker reports; `nil` when it
  /// holds none.
  var query: String?
  var total: Int?
  var size: ControlSize?
  var width: Int?
  /// Whether a line of text stands under the picker.
  var isFollowed = false
  /// Whether a bar stands beside the picker, on the right of it.
  var isBarred = false
  var asks = false
  var disablesContent = false
  /// What the program does on each resize to more than 12 rows, in turn; disabling the
  /// select when it has nothing else to do.
  var changes: [(PickerApp) -> Void] = []
  /// Whether the program sets `selection` to what the picker asks for.
  var answers = true
  private(set) var reports: [String] = []
  /// The presses no view took.
  private(set) var presses = 0

  private var control: some View {
    var control = Picker(label, selection: selection) {
      for option in options {
        option
      }
    }
    .searchable(isSearchable)
    .disabled(isDisabled)
    if let reason {
      control = control.disabled(reason: reason)
    }
    if let placeholder {
      control = control.placeholder(placeholder)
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
    if let query {
      control = control.query(query)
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
      .onEdit {
        self.reports.append("edit \($0) \($1)")
        if self.query != nil {
          self.query = $0
        }
      }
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
      } else if isBarred {
        HStack(alignment: .top, spacing: 0) {
          control
          Text("|")
        }
      } else {
        control.disabledAround(disablesContent)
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
    .pickerStyle(style)
  }

  init(
    _ options: [Choice<String>] = ["alpha", "beta", "gamma"].map { Text($0).tag($0) },
    selection: String? = "beta"
  ) {
    self.options = options
    self.selection = selection
  }

  func apply(_ event: InputEvent) {
    switch event {
    // The one input an open menu leaves to the program, which disables the picker.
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

/// The values of a picker whose options come and go: none of a text, one with a text of its
/// own, and texts themselves.
private enum Plain: CaseIterable {
  case alpha, beta, delta, gamma
}

private enum Raw: String, CaseIterable {
  case alpha, beta, delta, gamma
}

private let texts = ["alpha", "beta", "delta", "gamma"]

/// What happens while the menu shows to the option it opens on: the one `active` names, or
/// else the chosen one.
private enum ActiveCase: CaseIterable {
  /// It arrives before the person has moved the cursor.
  case arrives
  /// It arrives after the person has moved the cursor.
  case arrivesAfterMove
  /// The chosen one arrives before the person has moved the cursor.
  case chosenArrives
  /// The chosen one arrives after the person has moved the cursor.
  case chosenArrivesAfterMove
  /// It goes away with the cursor on another.
  case leavesElsewhere
  /// It goes away with the cursor on it.
  case leavesUnderCursor
}

/// An open picker of four values, whose program takes one option away or adds one on a
/// resize.
@MainActor
private final class ActiveApp<Value: Hashable>: @MainActor Application {
  private let values: [Value]
  private let selection: Int
  private let active: Int?
  private let changing: Int
  private var isWhole: Bool

  var body: some View {
    let shown = values.indices.filter { isWhole || $0 != changing }
    VStack(alignment: .leading, spacing: 0) {
      let picker = Picker(selection: values[selection]) {
        for value in shown {
          Text(texts[value]).tag(values[value])
        }
      }.onChange { _ in }
      if let active {
        picker.active(values[active])
      } else {
        picker
      }
      Spacer()
    }
  }

  init(
    _ values: [Value], selection: Int, active: Int?, changing: Int, isWhole: Bool
  ) {
    self.values = values
    self.selection = selection
    self.active = active
    self.changing = changing
    self.isWhole = isWhole
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event, size.rows > 12 {
      isWhole.toggle()
    }
  }
}

/// A person whose messages change while the picker shows them.
private struct Person: Hashable {
  let name: String
  var unread = 0
}

/// A picker of four people that highlights the second, who gets a message on a resize. On
/// the next one the options turn round and, when `renames` is set, take other labels and so
/// are sent as other texts.
@MainActor
private final class PeopleApp: @MainActor Application {
  private let renames: Bool
  private var isTurned = false
  private var people = texts.map { Person(name: $0) }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Picker(selection: people[0]) {
        for person in (isTurned ? people.reversed() : people) {
          Text(renames && isTurned ? "new \(person.name)" : person.name).tag(person)
        }
      }.onChange { _ in }.active(people[1])
      Spacer()
    }
  }

  init(renames: Bool) {
    self.renames = renames
  }

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event, size.rows > 12 {
      if people[1].unread == 0 {
        people[1].unread = 1
      } else {
        isTurned = true
      }
    }
  }
}

/// A picker of two accounts that have one name.
@MainActor
private final class TwinsApp: @MainActor Application {
  private(set) var selection = 1
  private(set) var asked: [Int] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Picker(selection: selection) {
        Text("Work").tag(1)
        Text("Work").tag(2)
      }.onChange {
        self.asked.append($0)
        self.selection = $0
      }
      Spacer()
    }
  }

  func apply(_ event: InputEvent) {}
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
  _ app: some Application, _ events: [InputEvent], columns: Int = 30, rows: Int = 12,
  profile: TerminalProfile = listProbe
) async throws -> [String] {
  try await listScreen(
    of: { app }, columns: columns, rows: rows, profile: profile, keys: events
  ).rows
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
  // The menu's current row, not the focused field's `▌`.
  rows.first { $0.contains("│▌") }.map {
    $0.filter { !"│▌✔█".contains($0) }
      .trimmingCharacters(in: .whitespaces)
  }
}

@Suite
@MainActor
struct PickerTests {
  @Test
  func `enter opens the menu with the cursor on the value`() async throws {
    let app = PickerApp()
    let rows = try await screen(app, [tab, enter])
    #expect(current(rows) == "beta")
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `space and the down arrow open the menu too`() async throws {
    for key in [listKey(" "), down] {
      let app = PickerApp()
      let rows = try await screen(app, [tab, key])
      #expect(isOpen(rows))
      #expect(app.reports == ["toggle true"])
    }
  }

  @Test
  func `choosing reports the value and closes the menu`() async throws {
    let app = PickerApp()
    let rows = try await screen(app, [tab, enter, down, enter])
    #expect(app.reports == ["toggle true", "change gamma", "toggle false"])
    #expect(!isOpen(rows))
    #expect(rows[0].contains("gamma"))
  }

  @Test
  func `the trigger keeps the program's value until it answers`() async throws {
    let app = PickerApp()
    app.answers = false
    let rows = try await screen(app, [tab, enter, down, enter])
    #expect(app.reports.contains("change gamma"))
    #expect(rows[0].contains("beta"))
  }

  @Test
  func `options that share a label are still told apart`() async throws {
    let app = TwinsApp()
    _ = try await screen(app, [tab, enter, down, enter, enter, enter])
    #expect(app.asked == [2])
    #expect(app.selection == 2)
  }

  @Test
  func `choosing the current value reports no change`() async throws {
    let app = PickerApp()
    _ = try await screen(app, [tab, enter, enter])
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `escape closes the menu without choosing`() async throws {
    let app = PickerApp()
    let rows = try await screen(app, [tab, enter, down, escape])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `the arrows pass a disabled option and go round the ends`() async throws {
    let options: [Choice<String>] = [
      Text("alpha").tag("alpha"), Text("beta").tag("beta").disabled(),
      Text("gamma").tag("gamma"),
    ]
    for key in [down, up] {
      let app = PickerApp(options, selection: "alpha")
      _ = try await screen(app, [tab, enter, key, enter])
      #expect(app.reports.contains("change gamma"))
    }
  }

  @Test
  func `a letter moves the cursor to the option that starts with it`() async throws {
    let app = PickerApp()
    let rows = try await screen(app, [tab, enter, listKey("g")])
    #expect(current(rows) == "gamma")
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a letter narrows an open searchable select and leaves a closed one shut`()
    async throws
  {
    let closed = PickerApp()
    closed.isSearchable = true
    let shut = try await screen(closed, [tab, listKey("g")])
    #expect(closed.reports.isEmpty)
    #expect(!isOpen(shut))

    let app = PickerApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, enter, listKey("g")])
    #expect(app.reports == ["toggle true", "edit g 1"])
    #expect(current(rows) == "gamma")
    #expect(!rows.contains { $0.contains("alpha") })
    #expect(rows[0].contains("1"))
  }

  @Test
  func `undo takes back what was typed into the query`() async throws {
    let undo = InputEvent.key(
      Key(code: .character("z"), modifiers: [.control, .shift]))
    let app = PickerApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, enter, listKey("g"), listKey("a"), undo])
    #expect(app.reports == ["toggle true", "edit g 1", "edit ga 2", "edit  0"])
    #expect(rows.contains { $0.contains("alpha") })
  }

  @Test
  func `a query that matches nothing says so and enter chooses nothing`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, enter, listKey("z"), enter])
    #expect(rows.contains { $0.contains("Nothing found") })
    #expect(app.reports == ["toggle true", "edit z 1"])
  }

  @Test
  func `a click opens the menu and a press on an option chooses it`() async throws {
    let app = PickerApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [press(column: 5, row: 4)])
    #expect(app.reports == ["toggle true", "change gamma", "toggle false"])
    #expect(!isOpen(rows))
  }

  @Test
  func `the cursor follows the pointer over the options`() async throws {
    let app = PickerApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [mouse(.move, column: 5, row: 2)])
    #expect(current(rows) == "alpha")
  }

  @Test
  func `a press outside closes the menu and goes no further`() async throws {
    let app = PickerApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + [press(column: 5, row: 10)])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
    #expect(app.presses == 0)
  }

  @Test
  func `a press on the trigger of an open select closes it`() async throws {
    let app = PickerApp()
    let rows = try await screen(
      app, click(column: 5, row: 0) + click(column: 5, row: 0))
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true", "toggle false"])
  }

  @Test
  func `a press on the label of its field opens the menu`() async throws {
    let app = PickerApp()
    app.isInField = true
    let rows = try await screen(app, click(column: 1, row: 0))
    #expect(isOpen(rows))
    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a select disabled while open closes without reporting`() async throws {
    let app = PickerApp()
    let resize = InputEvent.resize(TerminalSize(columns: 30, rows: 13))
    let rows = try await screen(app, [tab, enter, resize])
    #expect(!isOpen(rows))
    #expect(app.reports == ["toggle true"])
  }

  @Test(
    arguments: [
      TerminalProfile(colors: .truecolor, theme: .probe),
      TerminalProfile(colors: .ansi16, theme: .light),
      TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe),
      TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"]),
    ])
  func `a disabled select stands in the well of a disabled input`(
    profile: TerminalProfile
  ) async throws {
    func well<Control: View>(
      _ control: @escaping @MainActor () -> Control
    ) async throws -> [RenderedCell] {
      let screen = try await listScreen(
        of: { ListViewApp(control) }, columns: 10, rows: 1, profile: profile)
      // Both edges and a blank cell past the text.
      return [0, 5, 9].map { screen.rows[0][$0].cell }
    }
    let input = try await well { Input(text: "api").disabled() }
    let select = try await well {
      Picker(selection: "api") {
        Text("api").tag("api")
      }.disabled()
    }

    #expect(select == input)
  }

  @Test
  func `a disabled select does not open`() async throws {
    let app = PickerApp()
    app.isDisabled = true
    let rows = try await screen(app, [tab, enter] + click(column: 5, row: 0))
    #expect(!isOpen(rows))
    #expect(app.reports.isEmpty)
  }

  @Test(arguments: ["quiet", "sm"])
  func `a long reason wraps under a hugging select and does not widen it`(
    look: String
  ) async throws {
    let app = PickerApp()
    app.style = look == "quiet" ? .quietMenu : .automatic
    app.size = look == "sm" ? .sm : nil
    app.isDisabled = true
    app.isBarred = true
    let bare = try await screen(app, [])
    app.reason = "Locked by the plan"
    let rows = try await screen(app, [])

    #expect(bare[0].contains("|"))
    #expect(rows[0] == bare[0])
    let words = rows.dropFirst().flatMap { $0.split(separator: " ") }
    #expect(words == ["Locked", "by", "the", "plan"])
  }

  @Test(arguments: ["quiet", "sm"])
  func `a menu under a short hugging select keeps its count beside the query`(
    look: String
  ) async throws {
    let app = PickerApp([Text("eu").tag("eu"), Text("us").tag("us")], selection: "eu")
    app.isSearchable = true
    app.style = look == "quiet" ? .quietMenu : .automatic
    app.size = look == "sm" ? .sm : nil
    let rows = try await screen(app, [tab, enter], columns: 100)

    #expect(rows.dropFirst().contains { $0.contains("2") })
  }

  @Test
  func `the cursor goes to an active option that arrives after the list is replaced`()
    async throws
  {
    let app = PickerApp()
    app.isSearchable = true
    app.total = 24
    app.changes = [
      {
        $0.active = "beta"
        $0.options = [Text("x").tag("x")]
      },
      { $0.options = [Text("x").tag("x"), Text("beta").tag("beta")] },
    ]
    let rows = try await screen(app, [tab, enter, listKey("b"), change(1), change(2)])

    #expect(current(rows) == "beta")
  }

  @Test
  func `the first letter of a query puts the cursor on its first match`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    _ = try await screen(app, [tab, enter, listKey("a"), enter])

    #expect(app.reports.contains("change alpha"))
  }

  @Test(
    arguments: [
      "left alone", "replaced later", "replaced as it closes", "cleared as it closes",
    ])
  func `a query the program holds is reported dropped only while it is unchanged`(
    program: String
  ) async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.holdsOpen = true
    app.query = ""
    switch program {
    case "replaced later":
      app.changes = [{ $0.isOpen = false }, { $0.query = "al" }]
    case "replaced as it closes", "cleared as it closes":
      let next = program.hasPrefix("replaced") ? "al" : ""
      app.changes = [
        {
          $0.isOpen = false
          $0.query = next
        },
        { _ in },
      ]
    default:
      app.changes = [{ $0.isOpen = false }, { _ in }]
    }
    _ = try await screen(app, [tab, enter, listKey("g"), change(1), change(2), enter])

    let dropped = program == "left alone" ? ["edit  0"] : []
    #expect(
      app.reports == ["toggle true", "edit g 1"] + dropped + ["toggle true"])
  }

  @Test
  func `a select on the last row opens its menu above`() async throws {
    let app = PickerApp()
    app.isAtBottom = true
    let rows = try await screen(app, [tab, enter], rows: 8)
    #expect(rows[7].contains("beta"))
    #expect(rows[2].contains("╭"))
    #expect(rows[6].contains("╰"))
  }

  @Test
  func `a list longer than the screen shows the cursor`() async throws {
    let options = (1...20).map { Text("option \($0)").tag("option \($0)") }
    let app = PickerApp(options, selection: "option 15")
    let opened = try await screen(app, [tab, enter], rows: 8)
    #expect(current(opened) == "option 15")
    let moved = try await screen(
      PickerApp(options, selection: "option 15"),
      [tab, enter] + Array(repeating: down, count: 5), rows: 8)
    #expect(current(moved) == "option 20")
  }

  @Test
  func `wide characters are cut whole in a narrow menu`() async throws {
    let app = PickerApp([Text("東京リージョン東京リージョン").tag("東京リージョン東京リージョン")], selection: nil)
    let rows = try await screen(app, [tab, enter], columns: 16)
    #expect(current(rows)?.hasSuffix("…") == true)
    #expect(rows[2].hasSuffix("│"))
  }

  /// The query `al` starts two cells in, on the row under the ring, and in ASCII four cells
  /// on, after its icon.
  @Test(arguments: [(TerminalGlyphs.unicode, 3), (TerminalGlyphs.ascii, 7)])
  func `a press on the query at the head of a menu places its caret`(
    glyphs: TerminalGlyphs, column: Int
  ) async throws {
    let app = PickerApp(selection: "beta")
    app.isSearchable = true
    app.style = .quietMenu
    let profile = TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe)
    _ = try await screen(
      app,
      [
        tab, enter, listKey("a"), listKey("l"), press(column: column, row: 2),
        listKey("x"),
      ],
      profile: profile)
    #expect(app.reports.suffix(1) == ["edit axl 2"])
  }

  @Test
  func `a letter typed in a menu whose open the program holds is the query`()
    async throws
  {
    let app = PickerApp()
    app.isSearchable = true
    app.holdsOpen = true
    let rows = try await screen(app, [tab, enter, listKey("g")])

    #expect(app.reports == ["toggle true", "edit g 1"])
    #expect(current(rows) == "gamma")
  }

  @Test
  func `the program opening a menu a person has opened leaves the cursor`() async throws {
    let app = PickerApp()
    app.holdsOpen = true
    app.mirrorsOpen = false
    app.changes = [{ $0.isOpen = true }]
    let rows = try await screen(app, [tab, enter, down, change()])

    #expect(current(rows) == "gamma")
  }

  @Test
  func `the program opens and closes the menu without being told`() async throws {
    let app = PickerApp()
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
    let app = PickerApp()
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
    let app = PickerApp()
    app.isSearchable = true
    let events =
      switch closing {
      case "escape": [escape]
      case "choice": [enter]
      default: [press(column: 5, row: 10)]
      }
    _ = try await screen(app, [tab, enter, listKey("g")] + events)

    let change = closing == "choice" ? ["change gamma"] : []
    #expect(
      app.reports
        == ["toggle true", "edit g 1"] + change + ["edit  0", "toggle false"])
  }

  @Test(arguments: ["disabled", "focus lost", "program close"])
  func `a menu closed without the person reopens on every option and no query`(
    closing: String
  ) async throws {
    let app = PickerApp()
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
    let rows = try await screen(app, [tab, enter, listKey("g")] + events)

    #expect(
      app.reports == ["toggle true", "edit g 1", "edit  0", "toggle true"])
    #expect(rows[0].contains("3") && !rows[0].contains("g"))
    #expect(rows.contains { $0.contains("alpha") })
    #expect(rows.contains { $0.contains("gamma") })
  }

  @Test
  func `a menu closes when focus moves to a layer opened over it`() async throws {
    let app = PickerApp()
    app.changes = [{ $0.asks = true }]
    let rows = try await screen(app, [tab, enter, change()])

    #expect(!rows.contains { $0.contains("gamma") })
  }

  @Test
  func `disabled content closes a menu the program holds open under another layer`()
    async throws
  {
    let app = PickerApp()
    app.holdsOpen = true
    app.isOpen = true
    // The layer over the picker has the focus, so closing is not a matter of losing it.
    app.asks = true
    app.changes = [
      { $0.disablesContent = true },
      {
        $0.disablesContent = false
        $0.asks = false
      },
    ]
    let rows = try await screen(app, [change(1), change(2)])

    #expect(!isOpen(rows))
    #expect(app.reports.isEmpty)
  }

  @Test(arguments: [true, false])
  func `an open menu declares space, home and end only without a query`(
    isSearchable: Bool
  ) async throws {
    let app = PickerApp()
    app.isSearchable = isSearchable
    var registry = ApplicationRegistry()
    registry.register("view", viewports: [.desktop]) { app }
    var keys: [KeyPattern] = []
    try await registry.withHeadlessHost(
      "view", at: .custom(TerminalSize(columns: 30, rows: 12)), terminal: listProbe
    ) { host in
      try await host.send(tab, queued: [])
      try await host.send(enter, queued: [])
      keys = host.keyDeclarations.map(\.declaration.key)
    }

    #expect(keys.contains(KeyPattern(.up)))
    for key in [KeyPattern(.character(" ")), KeyPattern(.home), KeyPattern(.end)] {
      #expect(keys.contains(key) != isSearchable)
    }
  }

  @Test
  func `disabling the content around an open menu closes it`() async throws {
    let app = PickerApp()
    app.changes = [{ $0.disablesContent = true }, { $0.disablesContent = false }]
    let rows = try await screen(app, [tab, enter, change(1), change(2)])

    #expect(!isOpen(rows))
  }

  @Test
  func `a press released off the trigger does not open the menu`() async throws {
    let app = PickerApp()
    let rows = try await screen(
      app,
      [press(column: 5, row: 0), mouse(.release(.left), column: 5, row: 5)])

    #expect(!isOpen(rows))
  }

  @Test
  func `a press on the query in the field places its caret`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    _ = try await screen(
      app,
      [tab, enter, listKey("a"), listKey("l"), press(column: 2, row: 0), listKey("x")])

    #expect(app.reports.suffix(1) == ["edit axl 2"])
  }

  @Test(arguments: [
    (TerminalGlyphs.nerdFont, "▌Region  \u{F002} Type to search…      3▐"),
    (TerminalGlyphs.unicode, "▌Region  Type to search…        3▐"),
    (TerminalGlyphs.ascii, ">Region  [/] Type to search...  3<"),
  ])
  func `an open searched field keeps its label and hints at what to type`(
    glyphs: TerminalGlyphs, field: String
  ) async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Region"
    let profile = TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe)
    let rows = try await screen(app, [tab, enter], columns: 34, profile: profile)

    #expect(rows[0] == field)
  }

  @Test
  func `the program's placeholder is the hint of an empty query`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.placeholder = "Find a region"
    let rows = try await screen(app, [tab, enter])

    #expect(rows[0].hasPrefix("▌Find a region "))
  }

  /// As the field narrows the count gives way first, then the label, then the icon.
  @Test(arguments: [
    (22, "▌Region  \u{F002} al       1▐"),
    (21, "▌Region  \u{F002} al       ▐"),
    (20, "▌Region  \u{F002} al      ▐"),
    (19, "▌\u{F002} al            1▐"),
    (12, "▌\u{F002} al      ▐"),
    (11, "▌al       ▐"),
  ])
  func `a narrow searched field keeps the room of its query the longest`(
    columns: Int, field: String
  ) async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Region"
    let profile = TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe)
    let rows = try await screen(
      app, [tab, enter, listKey("a"), listKey("l")], columns: columns, profile: profile)

    #expect(rows[0] == field)
  }

  /// ASCII draws the icon as `[/]`, which goes after the label as the others do.
  @Test(arguments: [
    (24, ">Region  [/] al       1<"),
    (23, ">Region  [/] al       <"),
    (21, ">[/] al            1<"),
    (14, ">[/] al      <"),
    (13, ">al        1<"),
  ])
  func `a narrow searched field gives up its ASCII icon last`(
    columns: Int, field: String
  ) async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Region"
    let profile = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    let rows = try await screen(
      app, [tab, enter, listKey("a"), listKey("l")], columns: columns, profile: profile)

    #expect(rows[0] == field)
  }

  @Test
  func `a hint too long for its field ends in the cut mark`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Region"
    let profile = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    let rows = try await screen(app, [tab, enter], columns: 24, profile: profile)

    #expect(rows[0] == ">Region  [/] Type to~ 3<")
  }

  @Test
  func `the count comes back to a field too narrow for its label`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Deployment target region"
    app.total = 1_200
    let profile = TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe)
    let rows = try await screen(app, [tab, enter], columns: 34, profile: profile)

    #expect(rows[0] == "▌\u{F002} Type to search…      3 of 1200▐")
  }

  @Test
  func `a wide query scrolls to its caret beside the icon`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    let profile = TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe)
    let rows = try await screen(
      app, [tab, enter] + "東京大阪東".map { listKey($0) }, columns: 12, profile: profile)

    // The caret keeps a cell, and the character cut in half at the start leaves one blank.
    #expect(rows[0] == "▌\u{F002}  大阪東 ▐")
  }

  /// The query of a field labelled `Region` starts on the tenth cell, and in ASCII four
  /// cells on, after its icon.
  @Test(arguments: [
    (TerminalGlyphs.unicode, 2, "edit xal 1"),
    (TerminalGlyphs.unicode, 10, "edit axl 2"),
    (TerminalGlyphs.unicode, 20, "edit alx 3"),
    (TerminalGlyphs.ascii, 6, "edit xal 1"),
    (TerminalGlyphs.ascii, 14, "edit axl 2"),
    (TerminalGlyphs.ascii, 24, "edit alx 3"),
  ])
  func `a press on a searched field places the caret`(
    glyphs: TerminalGlyphs, column: Int, report: String
  ) async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.label = "Region"
    let profile = TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe)
    _ = try await screen(
      app,
      [
        tab, enter, listKey("a"), listKey("l"), press(column: column, row: 0),
        listKey("x"),
      ],
      profile: profile)

    #expect(app.reports.suffix(1) == [report])
  }

  @Test
  func `a query at the head of a menu has the icon and the hint`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.style = .quietMenu
    let profile = TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe)
    let rows = try await screen(app, [tab, enter], profile: profile)

    #expect(rows.contains { $0.contains("│ \u{F002} Type to search… ") })
  }

  @Test
  func `space is part of a query`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    _ = try await screen(app, [tab, enter, listKey("a"), listKey(" ")])

    #expect(app.reports == ["toggle true", "edit a 1", "edit a  2"])
  }

  @Test
  func `a query puts the cursor on its first match`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    let rows = try await screen(app, [tab, enter, listKey("a")])

    #expect(current(rows) == "alpha")
  }

  @Test
  func `a letter typed again moves to the next option that starts with it`() async throws
  {
    let app = PickerApp(
      [Text("ant").tag("ant"), Text("ape").tag("ape"), Text("bee").tag("bee")],
      selection: "bee")
    let rows = try await screen(app, [tab, enter, listKey("a"), listKey("a")])

    #expect(current(rows) == "ape")
  }

  @Test
  func `a digit of the number pad moves to the option that starts with it`() async throws
  {
    let app = PickerApp(
      [Text("1st").tag("1st"), Text("2nd").tag("2nd"), Text("3rd").tag("3rd")],
      selection: "1st")
    let digit = InputEvent.key(Key(code: .keypad(.three), modifiers: .numLock))
    let rows = try await screen(app, [tab, enter, digit])

    #expect(current(rows) == "3rd")
  }

  @Test
  func `the cursor keeps its place when its option is disabled`() async throws {
    let app = PickerApp([
      Text("alpha").tag("alpha"), Text("beta").tag("beta"), Text("gamma").tag("gamma"),
      Text("delta").tag("delta"),
    ])
    app.changes = [{ $0.options[2] = Text("gamma").tag("gamma").disabled() }]
    let rows = try await screen(app, [tab, enter, down, change()])

    #expect(current(rows) == "delta")
  }

  @Test(arguments: ActiveCase.allCases)
  private func `an option the menu opens on moves only an unmoved cursor`(
    _ active: ActiveCase
  ) async throws {
    try await expectCursor(in: active, of: Plain.allCases)
    try await expectCursor(in: active, of: Raw.allCases)
    try await expectCursor(in: active, of: texts)
  }

  private func expectCursor<Value: Hashable>(
    in active: ActiveCase, of values: [Value]
  ) async throws {
    let (option, isWhole, moves, expected): (Int, Bool, [InputEvent], String) =
      switch active {
      case .arrives, .chosenArrives: (3, false, [], "gamma")
      case .arrivesAfterMove, .chosenArrivesAfterMove: (3, false, [down, down], "delta")
      case .leavesElsewhere: (1, true, [down, down], "gamma")
      case .leavesUnderCursor: (2, true, [], "gamma")
      }
    let isChosen = active == .chosenArrives || active == .chosenArrivesAfterMove
    let app = ActiveApp(
      values, selection: isChosen ? option : 0, active: isChosen ? nil : option,
      changing: option, isWhole: isWhole)
    let rows = try await screen(app, [tab, enter] + moves + [change()])

    #expect(current(rows) == expected, "\(Value.self)")
  }

  @Test(arguments: [false, true])
  func `an active option with new contents leaves the cursor`(renames: Bool) async throws
  {
    let unmoved = try await screen(PeopleApp(renames: renames), [tab, enter, change()])
    let moved = try await screen(
      PeopleApp(renames: renames), [tab, enter, down, down, change()])

    #expect(current(unmoved) == "beta")
    #expect(current(moved) == "gamma")
  }

  @Test
  func `an unmoved cursor follows an active option with new contents to its new text`()
    async throws
  {
    let rows = try await screen(
      PeopleApp(renames: true), [tab, enter, change(1), change(2)])

    #expect(current(rows) == "new beta")
  }

  @Test
  func `an empty reason draws no line`() async throws {
    let app = PickerApp()
    app.reason = ""
    app.isFollowed = true
    let rows = try await screen(app, [])

    #expect(rows[1].hasPrefix("after"))
  }

  @Test
  func `a framed field too narrow for its count shows the query instead`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.total = 2_400
    app.width = 12
    let rows = try await screen(app, [tab, enter, listKey("a"), listKey("s")])

    #expect(rows[0].contains("as"))
    #expect(!rows[0].contains("2400"))
  }

  @Test
  func `a small searchable select types its query at the head of its menu`() async throws
  {
    let app = PickerApp([Text("eu").tag("eu"), Text("us").tag("us")], selection: "eu")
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
    let app = PickerApp()
    _ = try await screen(app, [tab, enter, down, enter, listKey(" ")], rows: 2)

    #expect(app.reports == ["toggle true"])
  }

  @Test
  func `a short window drops the query's head to show an option`() async throws {
    let app = PickerApp()
    app.isSearchable = true
    app.style = .quietMenu
    let rows = try await screen(app, [tab, enter], rows: 4)

    #expect(current(rows) == "beta")
  }

  @Test
  func `a detail wider than a narrow menu leaves the ring whole`() async throws {
    let option = Text("opus").tag("opus").hint("$3 / $15")
    let app = PickerApp([option], selection: "opus")
    let rows = try await screen(app, [tab, enter], columns: 10)

    #expect(rows[2].hasPrefix("│"))
    #expect(rows[2].hasSuffix("│"))
    #expect(rows[2].contains("op…"))
  }
}
