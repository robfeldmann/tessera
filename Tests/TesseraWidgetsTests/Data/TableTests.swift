import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Looks) @testable import TesseraWidgets

// Its rows are told apart by their array alone, being not `Equatable`.
private struct Animal: Identifiable {
  let id: Int
  var name: String
  var weight = 1
}

private enum Trait { case age, name, weight }

/// How the program holds what is selected in the table.
private enum Holding {
  case binding, constant, none, picks, value
}

/// What a button of the table opens in its place.
private enum Opened {
  case buttons, field
}

/// A table of animals that notes what it is told.
@MainActor
private final class Menagerie: @MainActor Application {
  var animals: [Animal]
  var holding = Holding.binding
  var selected: Int?
  var picked: Set<Int> = []
  var sort: TableSort<Trait>?
  var isSortConstant = false
  /// Whether the program keeps its selection when it is asked for another.
  var refuses = false
  var isActivated = false
  var asleep: Set<Int> = []
  var isEven = true
  /// Whether a field stands under the table, for the focus to go to.
  var hasField = false
  var isPicksConstant = false
  var hasAge = false
  var unit = "kg"
  /// Whether the animals a button is pressed for leave the table.
  var eats = false
  var feedKey = "f"
  var isFeedDisabled = false
  var cookKeys = ["ctrl", "k"]
  /// What takes the place of the table once an animal is fed.
  var opens: Opened?
  var opened: Opened?
  var note = ""
  /// How often a cell was asked for.
  var cellCount = 0
  var reports: [String] = []

  @ViewBuilder var body: some View {
    switch opened {
    case .buttons:
      VStack(alignment: .leading, spacing: 0) {
        ForEach(0..<6, id: \.self) { row in
          Button("Take back all that was fed today") {
            self.reports.append("undo \(row)")
          }
        }
      }
    case .field: Input(text: Binding(get: { self.note }, set: { self.note = $0 }))
    case nil: page
    }
  }

  private var page: some View {
    VStack(alignment: .leading, spacing: 0) {
      isActivated ? table.onActivate { self.reports.append("open \($0)") } : table
      if hasField {
        Input(text: "")
      }
      Spacer()
      KeyLegend()
    }
  }

  private var table: Table<Animal, Int> {
    filled
      .sortOrder(
        isSortConstant
          ? .constant(sort)
          : Binding {
            self.sort
          } set: {
            self.sort = $0
            self.reports.append("sort \($0.map { "\($0.key) \($0.order)" } ?? "none")")
          }
      )
      .selectionBar(hint: "for supper") {
        if holding == .picks {
          Button("Cook") {
            self.reports.append("cook \(self.picked.sorted())")
            if self.eats {
              self.animals.removeAll { self.picked.contains($0.id) }
              self.picked = []
            }
          }
          .keyboardShortcut(cookKeys)
        }
      }
      .empty("All out")
      .rowDisabled { self.asleep.contains($0.id) }
      .onSelect {
        self.reports.append("select \($0)")
        if self.holding == .value, !self.refuses {
          self.selected = $0
        }
      }
  }

  private var filled: Table<Animal, Int> {
    switch holding {
    case .constant: Table(animals, selection: .constant(selected), columns: columns)
    case .none: Table(animals, columns: columns)
    case .value: Table(animals, selection: selected, columns: columns)
    case .binding:
      Table(
        animals,
        selection: Binding {
          self.selected
        } set: {
          self.selected = $0
        }, columns: columns)
    case .picks:
      Table(
        animals,
        selection: isPicksConstant
          ? .constant(picked)
          : Binding {
            self.picked
          } set: {
            self.picked = $0
            self.reports.append("pick \($0.sorted())")
          }, columns: columns)
    }
  }

  convenience init(_ names: String...) {
    self.init(names)
  }

  init(_ names: [String]) {
    animals = names.enumerated().map { Animal(id: $0, name: $1) }
  }

  @ColumnBuilder<TableColumn<Animal>>
  private func columns() -> [TableColumn<Animal>] {
    TableColumn("Animal") { animal in
      self.cellCount += 1
      return "\(animal.name)"
    }
    .grow().sortable(by: Trait.name)
    TableColumn("Weight") { "\($0.weight) \(self.unit)" }.trailing()
      .sortable(by: Trait.weight)
    if hasAge {
      TableColumn("Age") { _ in "1" }.sortable(by: Trait.age)
    }
    TableColumn("") { animal in
      .button(
        Button("Feed") {
          self.reports.append("feed \(animal.id)")
          self.opened = self.opens
          if self.eats {
            self.animals.removeAll { $0.id == animal.id }
          }
        }
        .keyboardShortcut(self.feedKey)
        .disabled(self.isFeedDisabled))
    }
  }

  func apply(_ event: InputEvent) {}
}

/// `app` on a screen, driven an event at a time.
@MainActor
private final class Stage {
  let app: Menagerie
  let graph: ViewGraph
  let size: TerminalSize
  private var time = Duration.zero
  /// How many events no view took.
  private(set) var ignored = 0

  var state: [String: DescriptionValue] {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "table" }?.viewState
      ?? [:]
  }

  var isFocused: Bool { graph.focusedIdentity != nil }

  init(_ app: Menagerie, columns: Int = 40, rows: Int = 14) {
    self.app = app
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: { app.body }, size: size)
    graph.layoutIfNeeded()
  }

  func send(_ events: InputEvent...) {
    for event in events {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.update()
      graph.layoutIfNeeded()
    }
  }

  func press(_ codes: KeyCode...) {
    for code in codes {
      send(.key(Key(code: code)))
    }
  }

  /// `kind` of the key `code`, `pause` after what came last.
  func key(
    _ code: KeyCode, _ kind: KeyEventKind = .press, after pause: Duration = .seconds(2)
  ) {
    send(.key(Key(code: code, kind: kind)), after: pause)
  }

  /// `count` quick clicks, long after what came last.
  func multipleClick(_ column: Int, _ row: Int, count: Int) {
    quickClicks(Array(repeating: (column, row), count: count))
  }

  /// A quick click on each of `cells`, the first `pause` after what came last.
  func quickClicks(
    _ cells: [(column: Int, row: Int)], after pause: Duration = .seconds(2)
  ) {
    for (index, cell) in cells.enumerated() {
      let position = TerminalPosition(column: cell.column, row: cell.row)
      send(
        .mouse(MouseEvent(kind: .press(.left), position: position)),
        after: index == 0 ? pause : .milliseconds(80))
      send(
        .mouse(MouseEvent(kind: .release(.left), position: position)),
        after: .milliseconds(40))
    }
  }

  private func send(_ event: InputEvent, after pause: Duration) {
    time += pause
    if graph.dispatch(event, at: time) == .ignored {
      ignored += 1
    }
    graph.update()
    graph.layoutIfNeeded()
  }

  func click(_ column: Int, _ row: Int, _ modifiers: Modifiers = []) {
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      send(
        .mouse(
          MouseEvent(
            kind: kind, position: TerminalPosition(column: column, row: row),
            modifiers: modifiers)))
    }
  }

  /// The program changes something, and the page is made again.
  func change(_ change: (Menagerie) -> Void) {
    change(app)
    graph.update()
    graph.layoutIfNeeded()
  }
}

extension ScreenGrid {
  /// Whether some row has `text`.
  fileprivate func shows(_ text: String) -> Bool {
    rows.indices.contains { self.text(ofRow: $0).contains(text) }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct TableTests {
  // MARK: One row

  @Test(arguments: [Holding.binding, .value])
  private func `keys and clicks select a row by its id`(holding: Holding) {
    let app = Menagerie("ant", "bee", "cat")
    app.holding = holding
    app.isActivated = true
    let stage = Stage(app)
    stage.press(.tab, .down, .enter)
    #expect(app.reports == ["select 0", "select 1", "open 1"])
    stage.click(4, 4)
    #expect(app.selected == 2)
  }

  @Test
  func `a program that keeps its selection has the last word`() {
    let app = Menagerie("ant", "bee")
    app.holding = .value
    app.refuses = true
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab, .down, .down)
    #expect(app.reports == ["select 1", "select 1"])
    #expect(stage.state["cursor"] == .string("0"))
  }

  @Test
  func `the row in the place of the selected one is told once when that one goes`() {
    let app = Menagerie("ant", "bee", "cat")
    app.selected = 1
    let stage = Stage(app)
    stage.press(.tab)
    stage.change { $0.animals.remove(at: 1) }
    stage.change { _ in }
    #expect(app.reports == ["select 2"])
    #expect(app.selected == 2)
    stage.change { $0.animals.removeLast() }
    #expect(app.reports == ["select 2", "select 0"])
  }

  @Test
  func `a program that keeps the id of a row that went is told once`() {
    let app = Menagerie("ant", "bee", "cat")
    app.holding = .value
    app.refuses = true
    app.selected = 1
    let stage = Stage(app)
    stage.press(.tab)
    stage.change { $0.animals.remove(at: 1) }
    for _ in 0..<3 {
      stage.change { _ in }
    }
    #expect(app.reports == ["select 2"])
  }

  @Test
  func `a selection stays on its row when the rows move`() {
    let app = Menagerie("ant", "bee", "cat")
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab)
    stage.change { $0.animals.reverse() }
    #expect(stage.state["selectedRow"] == .integer(2))
    stage.press(.up)
    #expect(app.reports == ["select 1"])
  }

  @Test
  func `a constant selection shows and nothing changes it`() {
    let app = Menagerie("ant", "bee")
    app.holding = .constant
    app.isActivated = true
    app.isSortConstant = true
    app.isFeedDisabled = true
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab, .down, .enter)
    stage.click(4, 3)
    #expect(app.reports.isEmpty)
    #expect(stage.state["cursor"] == .string("0"))
    #expect(!stage.isFocused)
  }

  @Test
  func `a disabled row is passed by, and its button is not pressed`() {
    let app = Menagerie("ant", "bee", "cat")
    app.asleep = [1]
    let stage = Stage(app)
    stage.press(.tab, .down)
    #expect(app.reports == ["select 0", "select 2"])
    stage.click(35, 3)
    #expect(app.reports == ["select 0", "select 2"])
  }

  @Test
  func `a button in a cell does its own action, by click and by key`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let stage = Stage(app)
    stage.click(35, 3)
    #expect(app.reports == ["feed 1"])
    stage.press(.character("f"))
    #expect(app.reports == ["feed 1", "feed 0"])
  }

  // MARK: Picks

  @Test
  func `Space picks the cursor's row and Escape lets go of all`() {
    let app = Menagerie("ant", "bee", "cat")
    app.holding = .picks
    let stage = Stage(app)
    stage.press(.tab, .down, .character(" "), .down, .character(" "))
    #expect(app.picked == [1, 2])
    stage.send(.key(Key(code: .character("k"), modifiers: .control)))
    #expect(app.reports.last == "cook [1, 2]")
    stage.press(.escape)
    #expect(app.picked.isEmpty)
  }

  @Test
  func `a click with Shift picks the rows from the one picked last`() {
    let app = Menagerie("ant", "bee", "cat", "dog")
    app.holding = .picks
    app.asleep = [2]
    let stage = Stage(app)
    stage.click(5, 2)
    stage.click(5, 5, .shift)
    #expect(app.picked == [0, 1, 3])
  }

  @Test
  func `picks whose rows are gone are kept until they are cleared`() async throws {
    let app = Menagerie("ant", "bee")
    app.holding = .picks
    app.picked = [0, 9]
    let stage = Stage(app)
    stage.press(.tab, .down, .character(" "))
    #expect(app.picked == [0, 1, 9])
    stage.press(.up, .character(" "))
    #expect(app.picked == [1, 9])
    app.picked = [9]
    let screen = try await listScreen(of: { app }, columns: 50, rows: 12)
    #expect(screen.shows("1 selected"))
    stage.change { _ in }
    stage.press(.escape)
    #expect(app.picked.isEmpty)
  }

  @Test
  func `the rest of a double click does not press the button it brought up`() {
    let app = Menagerie(Array(repeating: "ant", count: 20))
    app.holding = .picks
    let stage = Stage(app, rows: 10)
    for column in [2, 14, 34] {
      for count in 2...3 {
        app.reports = []
        stage.change { $0.picked = [] }
        for row in 6...8 {
          stage.multipleClick(column, row, count: count)
          #expect(!app.reports.contains { $0.hasPrefix("cook") }, "\(column) \(row)")
          #expect(!app.reports.contains("pick []"), "\(column) \(row)")
          stage.change { $0.picked = [] }
          app.reports = []
        }
      }
    }
  }

  @Test
  func `the rest of a click that slips does not press the button it brought up`() {
    let app = Menagerie(Array(repeating: "ant", count: 20))
    app.holding = .picks
    let stage = Stage(app, columns: 60, rows: 10)
    for column in 20..<36 {
      for slip in [-1, 1] {
        app.reports = []
        stage.change { $0.picked = [] }
        stage.quickClicks([(column, 8), (column + slip, 8), (column, 8)])
        #expect(!app.reports.contains { $0.hasPrefix("cook") }, "\(column) \(slip)")
      }
    }
  }

  // MARK: Acting once

  /// In a terminal that tells of no release a press is a repeat only when it comes sooner
  /// than a person presses a key twice.
  @Test(arguments: [(gap: 90, fed: 1), (gap: 120, fed: 2)])
  func `a second press of a key is told from a repeat by its time`(gap: Int, fed: Int) {
    let app = Menagerie("ant", "bee", "cat")
    app.eats = true
    app.selected = 0
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.character("f"))
    stage.key(.character("f"), after: .milliseconds(gap))
    #expect(app.reports.count { $0.hasPrefix("feed") } == fed)
  }

  @Test
  func `a held Escape clears the picks and goes no further`() {
    let app = Menagerie("ant", "bee")
    app.holding = .picks
    app.picked = [0]
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.escape)
    stage.key(.escape, .repeat, after: .milliseconds(500))
    stage.key(.escape, .repeat, after: .milliseconds(40))
    #expect(app.picked.isEmpty)
    #expect(stage.ignored == 0)
    stage.key(.escape)
    #expect(stage.ignored == 1)
  }

  @Test
  func `a letter typed twice in the field a button opened is there twice`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    app.opens = .field
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.character("f"))
    #expect(app.opened == .field)
    stage.key(.character("f"), after: .milliseconds(600))
    stage.key(.character("f"), after: .milliseconds(90))
    #expect(app.note == "ff")
  }

  @Test
  func `a held key feeds one animal after it was typed in a field`() {
    let app = Menagerie("ant", "bee", "cat")
    app.selected = 0
    app.eats = true
    app.hasField = true
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.character("f"))
    #expect(app.reports.isEmpty)
    stage.quickClicks([(2, 3)], after: .milliseconds(100))
    stage.key(.character("f"), after: .milliseconds(100))
    stage.key(.character("f"), after: .milliseconds(40))
    #expect(app.reports == ["select 1", "feed 1", "select 2"])
  }

  @Test
  func `a double click that slips feeds one animal and quick clicks apart feed two`() {
    let app = Menagerie("ant", "bee", "cat", "dog", "eel")
    app.selected = 0
    let stage = Stage(app)
    stage.quickClicks([(36, 2), (37, 2)])
    #expect(app.reports == ["feed 0"])
    stage.quickClicks([(36, 2), (36, 4)])
    #expect(app.reports == ["feed 0", "feed 0", "feed 2"])
  }

  @Test
  func `the rest of a click presses nothing in the view its button opened`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    app.opens = .buttons
    let stage = Stage(app)
    stage.multipleClick(33, 2, count: 3)
    #expect(app.reports == ["feed 0"])
    // A click of its own does press what is there.
    stage.multipleClick(33, 2, count: 1)
    #expect(app.reports.count == 2)
  }

  @Test
  func `the rest of a click that opened a row does not press a button beside it`() {
    let app = Menagerie("ant", "bee")
    app.holding = .none
    app.isActivated = true
    let stage = Stage(app)
    let button = 31
    stage.quickClicks([(button - 1, 2), (button - 1, 2), (button, 2)])
    #expect(app.reports == ["open 0"])
    stage.quickClicks([(button, 2)])
    #expect(app.reports == ["open 0", "feed 0"])
  }

  @Test
  func `a held key feeds one animal and a second press the next`() {
    for (repeats, gap) in [
      (KeyEventKind.repeat, Duration.milliseconds(500)), (.press, .milliseconds(40)),
    ] {
      let app = Menagerie("ant", "bee", "cat", "dog")
      app.eats = true
      app.selected = 0
      let stage = Stage(app)
      stage.key(.tab)
      stage.key(.character("f"))
      stage.key(.character("f"), repeats, after: gap)
      stage.key(.character("f"), repeats, after: .milliseconds(40))
      #expect(app.reports.filter { $0.hasPrefix("feed") } == ["feed 0"])
      stage.key(.character("f"))
      #expect(app.reports.filter { $0.hasPrefix("feed") } == ["feed 0", "feed 1"])
    }
  }

  @Test
  func `a held Enter opens one animal`() {
    let app = Menagerie("ant", "bee")
    app.isActivated = true
    app.selected = 0
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.enter)
    stage.key(.enter, .repeat, after: .milliseconds(400))
    stage.key(.enter, after: .milliseconds(40))
    #expect(app.reports == ["open 0"])
    stage.key(.enter)
    #expect(app.reports == ["open 0", "open 0"])
  }

  @Test
  func `a key held since before the table had it presses nothing`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let stage = Stage(app)
    stage.key(.tab)
    stage.key(.enter, .repeat)
    stage.key(.character("f"), .repeat)
    #expect(app.reports.isEmpty)
  }

  @Test
  func `a double click on a button feeds one animal`() {
    let app = Menagerie("ant", "bee", "cat", "dog")
    app.eats = true
    app.selected = 0
    let stage = Stage(app)
    let column = 36
    stage.multipleClick(column, 2, count: 3)
    #expect(app.reports == ["feed 0", "select 1"])
    stage.multipleClick(column, 2, count: 1)
    #expect(app.reports.filter { $0.hasPrefix("feed") } == ["feed 0", "feed 1"])
  }

  @Test
  func `a double click opens a row and its third press does nothing`() {
    let app = Menagerie("ant", "bee")
    app.holding = .none
    app.isActivated = true
    let stage = Stage(app)
    stage.multipleClick(5, 3, count: 4)
    #expect(app.reports == ["open 1"])
  }

  // MARK: Whose key it is

  @Test
  func `the buttons of a constant selection take their keys and clear nothing`()
    async throws
  {
    let app = Menagerie("ant", "bee")
    app.holding = .constant
    app.selected = 1
    let stage = Stage(app)
    stage.press(.tab, .character("f"))
    #expect(app.reports == ["feed 1"])
    app.isPicksConstant = true
    app.holding = .picks
    app.picked = [1]
    let bar = Stage(app)
    bar.press(.tab)
    bar.send(.key(Key(code: .character("k"), modifiers: .control)))
    #expect(app.reports == ["feed 1", "cook [1]"])
    let screen = try await listScreen(
      of: { app }, columns: 60, rows: 12, keys: [listKey(.tab)])
    #expect(screen.shows("Cook"))
    #expect(!screen.shows("Clear"))
  }

  @Test(arguments: ["j", "k", "g", "h", "l"] as [Character], [true, false])
  func `the letter of a button does not move`(letter: Character, isDisabled: Bool) {
    let app = Menagerie("ant", "bee", "cat")
    app.selected = 1
    app.feedKey = String(letter)
    app.isFeedDisabled = isDisabled
    let stage = Stage(app)
    stage.press(.tab, .character(letter))
    #expect(app.reports == (isDisabled ? [] : ["feed 1"]))
    #expect(app.selected == 1)
  }

  @Test
  func `a button of the bar shows no key that a button of the row takes`() async throws {
    let app = Menagerie("ant", "bee")
    app.holding = .picks
    app.picked = [0]
    app.cookKeys = ["f"]
    let stage = Stage(app)
    stage.press(.tab, .character("f"))
    #expect(app.reports == ["feed 0"])
    var screen = try await listScreen(
      of: { app }, columns: 70, rows: 12, keys: [listKey(.tab)])
    #expect(screen.shows("Cook") && !screen.shows("Cook  f"))
    app.isFeedDisabled = true
    screen = try await listScreen(
      of: { app }, columns: 70, rows: 12, keys: [listKey(.tab)])
    #expect(screen.shows("Cook  f"))
  }

  @Test
  func `a button of the bar keeps its key when the button of the row is not drawn`()
    async throws
  {
    let app = Menagerie("ant", "bee")
    app.holding = .picks
    app.picked = [0]
    app.cookKeys = ["f"]
    let stage = Stage(app, columns: 18)
    stage.press(.tab, .character("f"))
    #expect(app.reports == ["cook [0]"])
    let screen = try await listScreen(
      of: { app }, columns: 18, rows: 14, keys: [listKey(.tab)])
    #expect(screen.shows("Cook  f"))
  }

  @Test
  func `a button of the bar has its key while the keys are on a head`() async throws {
    let app = Menagerie("ant", "bee")
    app.holding = .picks
    app.picked = [0]
    app.cookKeys = ["f"]
    let stage = Stage(app, columns: 70)
    stage.press(.tab, .up, .character("f"))
    #expect(app.reports == ["cook [0]"])
    stage.press(.down, .character("f"))
    #expect(app.reports == ["cook [0]", "feed 0"])
    let screen = try await listScreen(
      of: { app }, columns: 70, rows: 14, keys: [listKey(.tab), listKey(.up)])
    #expect(screen.shows("Cook  f"))
  }

  // MARK: Reading

  @Test
  func `rows to activate have a cursor of the table's own`() {
    let app = Menagerie("ant", "bee")
    app.holding = .none
    app.isActivated = true
    let stage = Stage(app)
    stage.press(.tab, .down, .enter)
    #expect(app.reports == ["open 1"])
  }

  @Test
  func `the keys scroll rows that are only read`() {
    let app = Menagerie("a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l")
    app.holding = .none
    let stage = Stage(app, rows: 8)
    stage.press(.tab, .down, .down)
    #expect(stage.state["scroll"] == .integer(2))
    stage.press(.end)
    #expect(stage.state["scroll"] == .integer(7))
    #expect(app.reports.isEmpty)
  }

  // MARK: Sorting

  @Test
  func `Up from the first row reaches the heads and Enter sorts there`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab, .up)
    #expect(stage.state["head"] == .string("0"))
    stage.press(.right, .enter, .enter)
    #expect(app.reports == ["sort weight forward", "sort weight reverse"])
    // The keys are on the last head, and the program hears them past it.
    stage.press(.right, .up)
    #expect(stage.state["head"] == .string("1"))
    stage.press(.down)
    #expect(stage.state["head"] == nil)
    stage.press(.down)
    #expect(app.selected == 1)
  }

  @Test
  func `the keys go to the sorted head first, and back to the rows with the focus`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    app.sort = TableSort(.weight)
    let stage = Stage(app)
    stage.press(.tab, .up)
    #expect(stage.state["head"] == .string("1"))
    let table = stage.graph.focusedIdentity
    stage.change { $0.hasField = true }
    stage.press(.tab)
    #expect(stage.graph.focusedIdentity != table)
    #expect(stage.state["head"] == nil)
    stage.press(.tab)
    #expect(stage.graph.focusedIdentity == table)
    #expect(stage.state["head"] == nil)
    stage.press(.down)
    #expect(stage.state["head"] == nil)
    #expect(app.selected == 1)
  }

  @Test
  func `rows that all show and are only read leave the keys on the heads`() {
    let app = Menagerie("ant", "bee")
    app.holding = .none
    let stage = Stage(app)
    stage.press(.tab, .enter)
    #expect(app.reports == ["sort name forward"])
  }

  @Test
  func `a click on a title sorts and a constant sort is only shown`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let stage = Stage(app)
    stage.click(3, 0)
    #expect(app.reports == ["sort name forward"])
    stage.change { $0.isSortConstant = true }
    stage.click(3, 0)
    #expect(app.reports == ["sort name forward"])
  }

  @Test
  func `the keys go from head to head, one at a time`() {
    let app = Menagerie("ant", "bee")
    app.holding = .none
    app.hasAge = true
    let stage = Stage(app, columns: 60)
    stage.press(.tab, .right, .right)
    #expect(stage.state["head"] == .string("2"))
    stage.press(.left)
    #expect(stage.state["head"] == .string("1"))
  }

  @Test
  func `a click takes the keys along`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab, .up)
    #expect(stage.state["head"] == .string("0"))
    stage.click(28, 0)
    #expect(app.reports == ["sort weight forward"])
    #expect(stage.state["head"] == .string("1"))
    stage.click(4, 3)
    #expect(app.reports.last == "select 1")
    #expect(stage.state["head"] == nil)
  }

  @Test
  func `the keys are on the head that is drawn when theirs has no room`() {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    app.sort = TableSort(.weight)
    let stage = Stage(app)
    stage.press(.tab, .up)
    #expect(stage.state["head"] == .string("1"))
    stage.graph.resize(to: TerminalSize(columns: 9, rows: 14))
    stage.change { _ in }
    #expect(stage.state["head"] == .string("0"))
    stage.press(.enter)
    #expect(app.reports == ["sort name forward"])
  }

  // MARK: Rows that change

  @Test
  func `a pick follows its row when the rows change and the picks do not`() {
    let app = Menagerie("ant", "bee", "cat")
    app.holding = .picks
    app.picked = [2]
    let stage = Stage(app)
    stage.change { $0.animals.removeLast() }
    stage.press(.tab, .character(" "))
    #expect(app.reports == ["pick [1, 2]"])
    stage.change { $0.animals.append(Animal(id: 2, name: "cat")) }
    stage.press(.down, .down, .character(" "))
    #expect(app.reports == ["pick [1, 2]", "pick [1]"])
  }

  @Test
  func `the nearest row takes the place of the last`() {
    let app = Menagerie("ant", "bee", "cat", "dog")
    app.selected = 3
    let stage = Stage(app)
    stage.change { $0.animals.removeLast() }
    #expect(app.reports == ["select 2"])
  }

  @Test
  func `a key asks for the cells in view alone`() {
    let app = Menagerie(Array(repeating: "ant", count: 500))
    app.selected = 0
    let stage = Stage(app)
    stage.press(.tab)
    app.cellCount = 0
    stage.press(.down)
    #expect((1..<250).contains(app.cellCount))
  }

  // MARK: Drawing

  @Test
  func `a table asks for the width of its widest cell when that one changes`()
    async throws
  {
    let app = Menagerie("ant", "bee")
    app.animals[1].weight = 1_000
    let wide = try await listScreen(of: { app }, columns: 30, rows: 8)
    #expect(wide.text(ofRow: 3).contains("1000 kg"))
    let stage = Stage(app)
    stage.change { $0.animals[0].weight = 1_000_000 }
    let wider = try await listScreen(of: { app }, columns: 30, rows: 8)
    #expect(wider.text(ofRow: 2).contains("1000000 kg"))
  }

  @Test
  func `a column is measured again when a cell in view is made otherwise`() {
    let widths = TableWidths()
    let environment = EnvironmentValues()
    let terms = TableWidths.Terms(
      charset: environment.charset, buttonStyle: .automatic, looks: environment.kindLooks,
      wording: environment.wording, columns: [])
    func widest(_ cells: [Int]) -> Int {
      widths.widest(column: 0, count: 3, sight: 0..<2, terms: terms) { cells[$0] }
    }
    #expect(widest([3, 4, 2]) == 4)
    #expect(widest([3, 9, 2]) == 9)
  }

  @Test
  func `a table without rows says so`() async throws {
    let app = Menagerie()
    let screen = try await listScreen(of: { app }, columns: 30, rows: 8)
    #expect(screen.text(ofRow: 2).contains("All out"))
  }

  @Test(arguments: [40, 80])
  func `the head the keys are on is drawn as the current row is`(columns: Int)
    async throws
  {
    let app = Menagerie("ant", "bee")
    app.selected = 0
    let screen = try await listScreen(
      of: { app }, columns: columns, rows: 12, keys: [listKey(.tab), listKey(.up)])
    #expect(screen.text(ofRow: 0).hasPrefix("▌ Animal"))
    #expect(screen.text(ofRow: 11).contains("sort"))
  }
}
