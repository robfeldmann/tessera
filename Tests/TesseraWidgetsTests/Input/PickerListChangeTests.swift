import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// A picker of accounts, all but told apart by their values, whose list the program changes
/// while a person is using it.
@MainActor
private final class AccountsApp: @MainActor Application {
  var accounts: [(id: Int, name: String)]
  let style: PickerStyle
  let isSearchable: Bool
  private(set) var selection = 1
  private(set) var asked: [Int] = []
  private var change: ((AccountsApp) -> Void)?
  private var graph: ViewGraph?

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Picker(
        selection: selection,
        options: accounts.map { PickerOption($0.name, value: $0.id) }
      )
      .searchable(isSearchable)
      .onChange {
        self.asked.append($0)
        self.selection = $0
      }
      .pickerStyle(style)
      Spacer()
    }
  }

  init(
    _ ids: [Int], style: PickerStyle = .menu, isSearchable: Bool = false,
    name: (Int) -> String = { _ in "Work" }
  ) {
    accounts = ids.map { ($0, name($0)) }
    self.style = style
    self.isSearchable = isSearchable
  }

  func apply(_ event: InputEvent) {
    if case .resize = event {
      change?(self)
      change = nil
    }
  }

  func send(_ events: InputEvent...) {
    let graph =
      graph ?? ViewGraph(root: { self.body }, size: TerminalSize(columns: 30, rows: 12))
    self.graph = graph
    graph.layoutIfNeeded()
    for event in events {
      Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
  }

  /// Has the program change its list, as news from outside would.
  func update(_ change: @escaping (AccountsApp) -> Void) {
    self.change = change
    send(.resize(TerminalSize(columns: 30, rows: 12)))
  }
}

private let tab = listKey(.tab)
private let enter = listKey(.enter)
private let down = listKey(.down)

private func mouse(_ kind: MouseEventKind, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: 2, row: row)))
}

@MainActor
struct PickerListChangeTests {
  @Test(arguments: [false, true])
  func `the cursor stays on its option when one of the same label leaves`(
    isSearchable: Bool
  ) {
    let app = AccountsApp([1, 2, 4], isSearchable: isSearchable)
    app.send(tab, enter, down)
    app.update { $0.accounts.removeFirst() }
    app.send(enter)
    #expect(app.asked == [2])
  }

  @Test
  func `the cursor stays on its option when one of the same label arrives before it`() {
    let app = AccountsApp([2, 3])
    app.send(tab, enter, down)
    app.update { $0.accounts.insert((1, "Work"), at: 0) }
    app.send(enter)
    #expect(app.asked == [3])
  }

  @Test
  func `the cursor keeps its place when its own option leaves`() {
    let app = AccountsApp([1, 2, 4])
    app.send(tab, enter, down)
    app.update { $0.accounts.remove(at: 1) }
    app.send(enter)
    #expect(app.asked == [4])
  }

  @Test
  func `the cursor follows its option through new labels and a new order`() {
    let app = AccountsApp([1, 2]) { "Inbox \($0)" }
    app.send(tab, enter, down)
    app.update { $0.accounts = [(2, "Sent"), (1, "Inbox 2")] }
    app.send(enter)
    #expect(app.asked == [2])
  }

  @Test
  func `a press held while the list changes chooses the option it was on`() {
    let app = AccountsApp([1, 2, 4], style: .radioGroup)
    app.send(mouse(.press(.left), row: 1))
    app.update { $0.accounts.removeFirst() }
    app.send(mouse(.release(.left), row: 0))
    #expect(app.asked == [2])
  }

  @Test
  func `values with new contents keep the texts they had`() {
    func identities(_ ids: [Int]) -> [PickerIdentity] {
      ids.map {
        PickerIdentity(value: PickerValueKey(value: $0), base: "Work", text: "Work")
      }
    }
    let first = PickerNames(identities([1, 2, 4]), keeping: [:])
    let second = PickerNames(identities([10, 20, 40]), keeping: first.memory)
    #expect(second.texts == ["Work", "Work 2", "Work 3"])
  }

  @Test
  func `a value that arrives beside one that stayed takes no departed text`() {
    func identities(_ ids: [Int]) -> [PickerIdentity] {
      ids.map {
        PickerIdentity(value: PickerValueKey(value: $0), base: "Work", text: "Work")
      }
    }
    let first = PickerNames(identities([1, 2, 4]), keeping: [:])
    let second = PickerNames(identities([1, 4, 8]), keeping: first.memory)
    #expect(second.texts == ["Work", "Work 3", "Work 4"])
  }

  @Test
  func `the names of departed options are forgotten, the oldest first`() {
    var memory: [PickerValueKey: PickerName] = [:]
    for update in 0..<200 {
      let identities = (0..<50).map { place in
        let base = "Inbox \(place) (\(update))"
        return PickerIdentity(
          value: PickerValueKey(value: update * 50 + place), base: base, text: base)
      }
      memory = PickerNames(identities, keeping: memory).memory
    }
    #expect(memory.count == 100)
    #expect(memory[PickerValueKey(value: 198 * 50)] != nil)
  }

  @Test
  func `a text stays with its option and is never handed to another`() {
    func identities(_ ids: [Int]) -> [PickerIdentity] {
      ids.map {
        PickerIdentity(value: PickerValueKey(value: $0), base: "Work", text: "Work")
      }
    }
    let first = PickerNames(identities([1, 2, 4]), keeping: [:])
    let second = PickerNames(identities([2, 4]), keeping: first.memory)
    let third = PickerNames(identities([2, 4, 8]), keeping: second.memory)
    #expect(first.texts == ["Work", "Work 2", "Work 3"])
    #expect(third.texts == ["Work 2", "Work 3", "Work 4"])
  }

  @Test
  func `naming many options of one label takes work that grows with their number`() {
    var names = PickerTexts()
    let texts = names.claim(Array(repeating: "Work", count: 5_000))
    #expect(Set(texts).count == 5_000)
    #expect(names.tries <= 10_000)
  }
}
