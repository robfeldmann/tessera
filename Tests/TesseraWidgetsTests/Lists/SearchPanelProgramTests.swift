import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

private let enter = listKey(.enter)
private let escape = listKey(.escape)
private let down = listKey(.down)

private func type(_ text: String) -> [InputEvent] {
  text.map { listKey($0) }
}

private func control(_ letter: Character) -> InputEvent {
  .key(Key(code: .character(letter), modifiers: .control))
}

/// What a program does with the panel's selection.
private enum Holding: CaseIterable, Sendable {
  case binding
  case panel
  case value
}

/// A panel over the animals `names`, each known by the number it had at first.
@MainActor
private final class Zoo: @MainActor Application {
  var names: [(name: String, value: Int)]
  var holding = Holding.binding
  var chosen: Int?
  var isConstant = false
  var query = ""
  /// The text the rows are the matches of, when the program finds them.
  var matched: String?
  var isQueryHeld = false
  var isShown = true
  var hasLegend = false
  var actions: [SearchPanelAction<Int>] = []
  var change: (SearchPanel<Int, EmptyView>) -> SearchPanel<Int, EmptyView> = \.self
  var reports: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("page")
      if isShown {
        panel
      }
      Spacer()
      if hasLegend {
        KeyLegend()
      }
    }
  }

  private var panel: some View {
    let items = names.map { SearchPanelItem($0.name, value: $0.value) }
    var panel =
      switch holding {
      case .panel: SearchPanel(items: items)
      case .value: SearchPanel(items: items, selection: chosen)
      case .binding:
        SearchPanel(
          items: items,
          selection: isConstant
            ? .constant(chosen)
            : Binding {
              self.chosen
            } set: {
              self.chosen = $0
            })
      }
    if isQueryHeld {
      panel = panel.query(
        Binding {
          self.query
        } set: {
          self.query = $0
        })
    }
    if let matched {
      panel = panel.matched(to: matched)
    }
    return change(
      panel
        .actions(actions)
        .onEdit { self.reports.append("edit \($0)") }
        .onSelect {
          self.reports.append("select \($0)")
          if self.holding == .value {
            self.chosen = $0
          }
        }
        .onActivate { self.reports.append("open \($0)") }
        .onClose {
          self.reports.append("close")
          self.isShown = false
        })
  }

  init(_ names: String...) {
    self.names = names.enumerated().map { ($1, $0) }
  }

  func apply(_ event: InputEvent) {}
}

/// An application that is one view.
@MainActor
private final class Sheet<Body: View>: @MainActor Application {
  let body: Body

  init(body: Body) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

/// The key legend under the panel of `app` after `keys`.
@MainActor
private func legend(_ app: Zoo, _ keys: [InputEvent] = []) async throws -> String {
  app.hasLegend = true
  return try await listScreen(of: { app }, columns: 90, rows: 24, keys: keys).text(
    ofRow: 23)
}

/// The screen of `app` after `keys`, each followed by the frame it makes.
@MainActor
@discardableResult
private func run(_ app: Zoo, _ keys: [InputEvent] = []) async throws -> String {
  let screen = try await listScreen(of: { app }, columns: 40, rows: 14, keys: keys)
  return (0..<14).map(screen.text).joined(separator: "\n")
}

@MainActor
struct SearchPanelProgramTests {
  @Test(arguments: Holding.allCases)
  private func `the first row is selected and told`(holding: Holding) async throws {
    let app = Zoo("ant", "bee")
    app.holding = holding
    try await run(app)
    #expect(app.reports == ["select 0"])
    #expect(app.chosen == (holding == .panel ? nil : 0))
  }

  @Test(arguments: Holding.allCases)
  private func `keys move the selection and Enter opens it`(holding: Holding) async throws
  {
    let app = Zoo("ant", "bee", "cat")
    app.holding = holding
    try await run(app, [down, down, enter])
    #expect(app.reports == ["select 0", "select 1", "select 2", "open 2"])
  }

  @Test
  func `rows with one label are told apart by their values`() async throws {
    let app = Zoo("ant", "ant", "ant")
    try await run(app, [down, enter])
    #expect(app.reports.last == "open 1")
  }

  @Test
  func `typing selects the first match`() async throws {
    let app = Zoo("ant", "bee", "cat")
    try await run(app, type("ca") + [enter])
    #expect(app.reports.last == "open 2")
  }

  @Test
  func `the program is told at once of the row in the place of one that went`()
    async throws
  {
    let app = Zoo("ant", "bee", "cat")
    app.chosen = 1
    app.actions = [
      SearchPanelAction("Delete") { value in app.names.removeAll { $0.value == value } }
        .keyboardShortcut("ctrl", "d")
    ]
    try await run(app, [control("d")])
    #expect(app.reports == ["select 2"])
    #expect(app.chosen == 2)
  }

  @Test
  func `a constant selection neither moves nor opens`() async throws {
    let app = Zoo("ant", "bee")
    app.chosen = 1
    app.isConstant = true
    try await run(app, [listKey(.up), enter])
    #expect(app.reports.isEmpty)
  }

  @Test
  func `an action without a row works where there is none`() async throws {
    let app = Zoo()
    app.actions = [
      SearchPanelAction("Open") { app.reports.append("open \($0)") }
        .keyboardShortcut("ctrl", "o"),
      SearchPanelAction("New") { app.reports.append("new") }.keyboardShortcut("enter"),
    ]
    try await run(app, [control("o"), enter])
    #expect(app.reports == ["new"])
  }

  @Test
  func `an action named as an act of the panel is not that act`() async throws {
    let app = Zoo("ant")
    app.actions = [
      SearchPanelAction("clear") { app.reports.append("mine") }
        .keyboardShortcut("ctrl", "l")
    ]
    try await run(app, [control("l")])
    #expect(app.reports == ["select 0", "mine"])
  }

  @Test
  func `Escape closes a panel whose own Escape needs a row it lacks`() async throws {
    let app = Zoo()
    app.actions = [SearchPanelAction("Leave") { _ in }.keyboardShortcut("esc")]
    try await run(app, [escape])
    #expect(app.reports == ["close"])
  }

  @Test
  func `rows of an earlier search cannot be opened`() async throws {
    let app = Zoo("ant", "bee")
    app.isQueryHeld = true
    app.matched = ""
    try await run(app, type("b") + [down, enter])
    #expect(app.reports == ["select 0", "edit b"])
  }

  @Test
  func `the first row is selected when the rows are those of the search`() async throws {
    let app = Zoo("ant", "bee")
    app.isQueryHeld = true
    app.matched = ""
    app.change = { panel in
      panel.onEdit { text in
        app.names = [("bat", 7), ("ant", 0)]
        app.matched = text
      }
    }
    try await run(app, type("a") + [enter])
    #expect(app.reports == ["select 0", "select 7", "open 7"])
  }

  @Test
  func `a program writes the search field`() async throws {
    let app = Zoo("ant", "bee")
    app.isQueryHeld = true
    app.change = { panel in panel.onEdit { app.query = $0.uppercased() } }
    let screen = try await run(app, type("be"))
    #expect(app.query == "BE")
    #expect(screen.contains("BE"))
    #expect(app.chosen == 1)
  }

  @Test
  func `a constant search takes no typing`() async throws {
    let app = Zoo("ant", "bee")
    app.change = { $0.query(.constant("be")) }
    let screen = try await run(app, type("x"))
    #expect(!screen.contains("bex"))
    #expect(screen.contains("bee"))
    #expect(app.reports == ["select 1"])
  }

  @Test(arguments: [SearchPanelState.loading, .failed])
  func `the search field takes typing without rows`(state: SearchPanelState) async throws
  {
    let app = Zoo("ant", "bat")
    app.isQueryHeld = true
    app.matched = ""
    var shown = state
    app.change = { panel in
      panel.state(shown).onEdit { text in
        if text == "bat" {
          (shown, app.names, app.matched) = (.ready, [("bat", 1)], text)
        }
      }
    }
    let screen = try await run(app, type("bat") + [enter])
    #expect(app.query == "bat")
    #expect(screen.contains("bat"))
    #expect(app.reports.last == "open 1")
  }

  @Test
  func `letters typed while a search loads are kept`() async throws {
    let app = Zoo("ant", "bat")
    app.isQueryHeld = true
    app.matched = ""
    var state = SearchPanelState.ready
    app.change = { panel in panel.state(state).onEdit { _ in state = .loading } }
    try await run(app, type("bat"))
    #expect(app.query == "bat")
  }

  @Test(arguments: [false, true])
  func `a binding that refuses text has the last word`(isMatched: Bool) async throws {
    let app = Zoo("ant", "bat")
    app.change = { panel in
      let panel = panel.query(
        Binding {
          app.query
        } set: {
          app.query = String($0.prefix(2))
        })
      return isMatched ? panel.matched(to: app.query) : panel
    }
    let screen = try await run(app, type("bax") + [enter])
    #expect(!screen.contains("bax"))
    #expect(app.reports.last?.hasPrefix("open") == true)
  }

  @Test
  func `the legend lists the keys that act`() async throws {
    let working = try await legend(Zoo("ant", "bee"))
    #expect(working.contains("move") && working.contains("choose"))
  }

  @Test
  func `the legend lists no row keys over a constant selection`() async throws {
    let app = Zoo("ant", "bee")
    app.chosen = 0
    app.isConstant = true
    let line = try await legend(app)
    #expect(!line.contains("move") && !line.contains("choose"))
  }

  @Test
  func `the legend lists no row keys over the rows of an earlier search`() async throws {
    let app = Zoo("ant", "bee")
    app.isQueryHeld = true
    app.matched = ""
    let line = try await legend(app, type("b"))
    #expect(!line.contains("move") && !line.contains("choose"))
  }

  @Test
  func `the legend lists no Enter that chooses nothing`() async throws {
    let isDisabled = Zoo("ant", "bee")
    isDisabled.change = { _ in
      SearchPanel(items: [
        SearchPanelItem("ant", value: 0).disabled(), SearchPanelItem("bee", value: 1),
      ]).onActivate { _ in }
    }
    let hasNoAction = Zoo("ant", "bee")
    hasNoAction.change = { _ in
      SearchPanel(items: [
        SearchPanelItem("ant", value: 0), SearchPanelItem("bee", value: 1),
      ])
    }
    for app in [isDisabled, hasNoAction] {
      let line = try await legend(app)
      #expect(line.contains("move") && !line.contains("choose"))
    }
  }

  @Test
  func `an action on a row is dimmed over the rows of an earlier search`() async throws {
    let app = Zoo("ant", "bee")
    app.isQueryHeld = true
    app.matched = ""
    app.actions = [
      SearchPanelAction("Feed") { _ in app.reports.append("feed") }
        .keyboardShortcut("ctrl", "f"),
      SearchPanelAction("Add") { app.reports.append("add") }
        .keyboardShortcut("ctrl", "a"),
    ]
    let ready = try await listScreen(of: { app }, columns: 60, rows: 14)
    #expect(styles(of: "F", in: ready) == styles(of: "A", in: ready))
    let behind = try await listScreen(
      of: { app }, columns: 60, rows: 14,
      keys: type("b") + [control("f"), control("a")])
    #expect(styles(of: "F", in: behind) != styles(of: "A", in: behind))
    #expect(styles(of: "A", in: behind) == styles(of: "A", in: ready))
    #expect(app.reports == ["select 0", "edit b", "add"])
  }

  @Test
  func `a preview stands beside the rows unless it is hidden`() async throws {
    let panel = SearchPanel(items: [SearchPanelItem("ant", value: 0)]) {
      Text("six legs")
    }
    .size(.lg)
    for (panel, isShown) in [(panel, true), (panel.preview(.none), false)] {
      let screen = try await listScreen(
        of: { Sheet(body: panel) }, columns: 120, rows: 24)
      #expect(
        (0..<24).contains { screen.text(ofRow: $0).contains("six legs") } == isShown)
    }
  }
}
