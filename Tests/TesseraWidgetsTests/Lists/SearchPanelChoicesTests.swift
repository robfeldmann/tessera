import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

private enum Shelf: String, CaseIterable, Sendable {
  case all
  case fruit
  case tins

  var title: String {
    switch self {
    case .all: "Everything"
    case .fruit: "Fruit"
    case .tins: "Tins"
    }
  }
}

private let names = ["ant", "bee", "cat"]
private let left = listKey(.left)
private let right = listKey(.right)
private let up = listKey(.up)
private let down = listKey(.down)
private let tab = listKey(.tab)
private let enter = listKey(.enter)
private let escape = listKey(.escape)
private let yes = InputEvent.key(Key(code: .character("y")))
private let delete = InputEvent.key(Key(code: .character("d"), modifiers: .control))
private let question = "Delete bee?"

/// What a program holds of its panel, and what it was told.
@MainActor
@Observable
private final class Held {
  var names = TesseraWidgetsTests.names
  var disabled: String?
  var selected: String? = "bee"
  var isActionDisabled = false
  var isLoading = false
  var role: ButtonRole? = .destructive
  @ObservationIgnored var told: [String] = []
  @ObservationIgnored var asked: [Shelf] = []

  var panel: SearchPanel<String, EmptyView> {
    SearchPanel(
      items: names.map { name in
        SearchPanelItem(name, value: name).disabled(name == disabled)
      },
      selection: Binding {
        self.selected
      } set: {
        self.selected = $0
      }
    )
    .title("Animals").size(.lg)
    .state(isLoading ? .loading : .ready)
    .actions([
      SearchPanelAction(
        "Delete", role: role, confirm: { "Delete \($0)?" },
        action: { self.told.append("delete \($0)") }
      )
      .keyboardShortcut("ctrl", "d").disabled(isActionDisabled),
      SearchPanelAction("Rename the animal") { self.told.append("rename \($0)") }
        .keyboardShortcut("ctrl", "r"),
    ])
    .onActivate { self.told.append("open \($0)") }
    .onClose { self.told.append("close") }
  }

  /// A choice of a shelf that takes only what `isTaken` allows.
  func shelf(taking isTaken: @escaping (Shelf) -> Bool = { _ in true }) -> Binding<Shelf>
  {
    var held = Shelf.all
    return Binding {
      held
    } set: {
      self.asked.append($0)
      if isTaken($0) {
        held = $0
      }
    }
  }
}

private let scopes = Shelf.allCases.map { SearchPanelScope($0.title, value: $0) }
private let tabs = Shelf.allCases.map { SearchPanelTab($0.title, value: $0) }

/// Whether the key legend, the last of `lines`, lists `label`.
private func legend(_ lines: [String], lists label: String) -> Bool {
  lines.last?.contains(label) == true
}

// MARK: - Scopes and tabs

@MainActor
struct SearchPanelScopesTests {
  @Test
  func `the scope a person goes to is written`() async throws {
    let held = Held()
    let shelf = held.shelf()
    let page = ProgramPanelPage {
      held.panel.scopes(selection: shelf, items: scopes)
    }
    let lines = try await page.lines(columns: 120, [tab, down, down, up])
    #expect(held.asked == [.fruit, .tins, .fruit])
    #expect(lines.contains { $0.contains("Everything") })
    #expect(legend(lines, lists: "scope"))
  }

  @Test
  func `the tab a person goes to is written`() async throws {
    let held = Held()
    let shelf = held.shelf()
    let page = ProgramPanelPage { held.panel.tabs(selection: shelf, items: tabs) }
    let lines = try await page.lines(columns: 120, [tab, right, right, left])
    #expect(held.asked == [.fruit, .tins, .fruit])
    #expect(legend(lines, lists: "tab"))
  }

  @Test
  func `a scope or a tab that was refused can be asked for again`() async throws {
    let held = Held()
    let shelf = held.shelf { _ in false }
    let scoped = ProgramPanelPage {
      held.panel.scopes(selection: shelf, items: scopes)
    }
    _ = try await scoped.lines(columns: 120, [tab, down, down])
    #expect(held.asked == [.fruit, .fruit])
    held.asked = []
    let tabbed = ProgramPanelPage { held.panel.tabs(selection: shelf, items: tabs) }
    _ = try await tabbed.lines(columns: 120, [tab, right, right])
    #expect(held.asked == [.fruit, .fruit])
  }

  @Test
  func `the menu of scopes in a panel without a column for them writes one`() async throws
  {
    let held = Held()
    let shelf = held.shelf()
    let page = ProgramPanelPage {
      held.panel.scopes(selection: shelf, items: scopes)
    }
    let lines = try await page.lines([tab, enter, down, enter])
    #expect(held.asked == [.fruit])
    #expect(lines.contains { $0.contains("Animals") && $0.contains("Fruit") })
  }

  @Test
  func `a scope that is disabled is passed over`() async throws {
    let held = Held()
    let shelf = held.shelf()
    let page = ProgramPanelPage {
      held.panel.scopes(
        selection: shelf,
        items: Shelf.allCases.map {
          SearchPanelScope($0.title, value: $0).disabled($0 == .fruit)
        })
    }
    _ = try await page.lines(columns: 120, [tab, down])
    #expect(held.asked == [.tins])
  }

  @Test(arguments: [(2, down, 3), (2, up, 1), (4, up, 3), (4, down, nil), (0, up, nil)])
  func `from a scope that is disabled the arrows go to the nearest one`(
    current: Int, key: InputEvent, next: Int?
  ) async throws {
    let held = Held()
    var asked: [Int] = []
    let scope = Binding {
      current
    } set: {
      asked.append($0)
    }
    let page = ProgramPanelPage {
      held.panel.scopes(
        selection: scope,
        items: (0..<5).map {
          SearchPanelScope("Shelf \($0)", value: $0).disabled($0 == current)
        })
    }
    _ = try await page.lines(columns: 120, [tab, key])
    #expect(asked == (next.map { [$0] } ?? []))
  }

  @Test
  func `scopes and tabs with one label are told apart by their values`() async throws {
    let held = Held()
    let shelf = held.shelf()
    let page = ProgramPanelPage {
      held.panel.scopes(
        selection: shelf,
        items: Shelf.allCases.map { SearchPanelScope("Shelf", value: $0) }
      )
    }
    _ = try await page.lines(columns: 120, [tab, down, down])
    #expect(held.asked == [.fruit, .tins])
  }

  @Test
  func `the legend lists no switch that switches nothing`() async throws {
    let held = Held()
    let constant = Binding<Shelf>.constant(.all)
    let scoped = ProgramPanelPage {
      held.panel.scopes(selection: constant, items: scopes)
    }
    #expect(!legend(try await scoped.lines(columns: 120, [tab]), lists: "scope"))
    let shelf = held.shelf()
    let tabbed = ProgramPanelPage {
      held.panel.tabs(selection: shelf, items: [tabs[0]])
    }
    #expect(!legend(try await tabbed.lines(columns: 120, [tab]), lists: "tab"))
  }
}

// MARK: - The question

@MainActor
struct SearchPanelActionQuestionTests {
  private func screen(_ held: Held, columns: Int = 70, rows: Int = 16)
    -> StyledScreen
  {
    StyledScreen(columns: columns, rows: rows) { held.panel }
  }

  @Test
  func `y says yes about the row the question is about`() async throws {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    let lines = try await page.lines([delete])
    #expect(lines.contains { $0.contains(question) })
    #expect(held.told.isEmpty)
    let answered = try await page.lines([delete, yes])
    #expect(!answered.contains { $0.contains(question) })
    #expect(held.told == ["delete bee"])
  }

  @Test
  func `Enter keeps the row where the yes destroys it`() async throws {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    let lines = try await page.lines([delete, enter])
    #expect(!lines.contains { $0.contains(question) })
    #expect(held.told.isEmpty)
  }

  @Test
  func `Escape keeps the row and the panel`() async throws {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    let lines = try await page.lines([delete, escape])
    #expect(!lines.contains { $0.contains(question) })
    #expect(held.told.isEmpty)
  }

  @Test
  func `the legend of a question lists its two answers`() async throws {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    let legend = try #require(try await page.lines(columns: 120, [delete]).last)
    #expect(
      legend.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        == "⏎/esc keep · ←→ move")
  }

  @Test
  func `no key but its two answers does anything while a question is open`() async throws
  {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    let rename = InputEvent.key(Key(code: .character("r"), modifiers: .control))
    let lines = try await page.lines([delete, down, rename])
    #expect(lines.contains { $0.contains(question) })
    #expect(held.selected == "bee")
    #expect(held.told.isEmpty)
  }

  @Test
  func `the button of an action and those of its question are clicked`() throws {
    let held = Held()
    let screen = screen(held)
    try screen.click("Delete")
    #expect(screen.text.contains(question))
    try screen.click("Keep")
    #expect(!screen.text.contains(question))
    #expect(held.told.isEmpty)
    try screen.click("Delete")
    screen.press(.character("y"))
    #expect(held.told == ["delete bee"])
  }

  @Test
  func `an action of the menu of a small panel asks too`() throws {
    let held = Held()
    let screen = screen(held, columns: 40, rows: 7)
    try screen.click("Actions")
    try screen.click("Delete")
    #expect(screen.text.contains(question))
    screen.press(.character("y"))
    #expect(held.told == ["delete bee"])
  }

  @Test
  func `an action that destroys nothing asks without the color of one that does`()
    async throws
  {
    let held = Held()
    let page = ProgramPanelPage { held.panel }
    // The first of these is the bar at the start of the question.
    func bar() async throws -> String? {
      styles(
        of: "▌",
        in: try await listScreen(of: { page }, columns: 70, rows: 16, keys: [delete])
      ).first
    }
    let danger = try #require(try await bar())
    held.role = nil
    #expect(try await bar() != danger)
  }

  @Test
  func `a click outside the panel keeps the row and the panel`() throws {
    let held = Held()
    let screen = StyledScreen(columns: 70, rows: 16) {
      VStack(alignment: .leading, spacing: 0) {
        Text("page")
        held.panel
      }
    }
    try screen.click("Delete")
    #expect(screen.text.contains(question))
    try screen.click("page")
    #expect(!screen.text.contains(question))
    #expect(held.told.isEmpty)
    try screen.click("page")
    #expect(held.told == ["close"])
  }

  @Test(arguments: [0, 1, 2, 3, 4])
  func `a question closes when what it is about changes`(change: Int) throws {
    let held = Held()
    let screen = screen(held)
    try screen.click("Delete")
    #expect(screen.text.contains(question))
    switch change {
    case 0: held.names = ["ant", "cat"]
    case 1: held.disabled = "bee"
    case 2: held.selected = "cat"
    case 3: held.isActionDisabled = true
    default: held.isLoading = true
    }
    #expect(!screen.text.contains("Delete bee?"))
    // Back as it was, the question is not.
    (held.names, held.disabled, held.isActionDisabled) = (names, nil, false)
    held.isLoading = false
    #expect(!screen.text.contains("?"))
    #expect(held.told.isEmpty)
  }

  @Test(arguments: [true, false])
  func `a question closes when another action takes the label of its own`(
    isFirstGone: Bool
  ) throws {
    let held = Held()
    var told: [String] = []
    let list = SearchPanelAction<String>(
      "Remove", confirm: { "Off the list, \($0)?" }, action: { told.append("list \($0)") }
    )
    let disk = SearchPanelAction<String>(
      "Remove", confirm: { "Off the disk, \($0)?" }, action: { told.append("disk \($0)") }
    )
    let screen = StyledScreen(columns: 70, rows: 16) {
      held.panel.actions(
        held.isActionDisabled ? (isFirstGone ? [disk] : [disk, list]) : [list, disk])
    }
    try screen.click("Remove")
    #expect(screen.text.contains("Off the list, bee?"))
    held.isActionDisabled = true
    #expect(!screen.text.contains("Off the"))
    screen.press(.enter)
    #expect(told.isEmpty)
  }
}
