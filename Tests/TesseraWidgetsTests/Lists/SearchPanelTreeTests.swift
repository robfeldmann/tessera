import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// A larder: a fruit branch that holds two rows and a branch, and a row outside it.
@MainActor
private func larder(withFruit hasFruit: Bool = true) -> [SearchPanelItem<String>] {
  let fruit = SearchPanelItem("fruit", value: "fruit").children([
    SearchPanelItem("apple", value: "apple"),
    SearchPanelItem("berries", value: "berries").children([
      SearchPanelItem("currant", value: "currant")
    ]),
  ])
  let salt = SearchPanelItem("salt", value: "salt")
  return hasFruit ? [fruit, salt] : [salt]
}

private let names = ["fruit", "apple", "berries", "currant", "salt"]
private let right = listKey(.right)
private let left = listKey(.left)
private let down = listKey(.down)
private let enter = listKey(.enter)

/// What a program holds of its panel, and what it was told.
@MainActor
private final class Held {
  var expanded: Set<String> = []
  var selected: String?
  var hasFruit = true
  var told: [String] = []

  var binding: Binding<Set<String>> {
    Binding {
      self.expanded
    } set: {
      self.expanded = $0
    }
  }

  var selection: Binding<String?> {
    Binding {
      self.selected
    } set: {
      self.selected = $0
    }
  }
}

@MainActor
struct SearchPanelTreeTests {
  /// The names of the rows that are drawn, from the top.
  private func rows(_ lines: [String]) -> [String] {
    lines.dropLast().compactMap { line in names.first(where: line.contains) }
  }

  @Test
  func `a branch shows its rows when it is opened, one level at a time`() async throws {
    let page = ProgramPanelPage { SearchPanel(items: larder()) }
    #expect(rows(try await page.lines()) == ["fruit", "salt"])
    #expect(rows(try await page.lines([right])) == ["fruit", "apple", "berries", "salt"])
    #expect(rows(try await page.lines([right, right, down, right])) == names)
  }

  @Test
  func `the keys go into a branch and out of it`() async throws {
    let held = Held()
    let page = ProgramPanelPage {
      SearchPanel(items: larder(), selection: held.selection)
        .onActivate { held.told.append($0) }
    }
    _ = try await page.lines([right, right])
    #expect(held.selected == "apple")
    held.selected = nil
    // Out to the branch, which then closes.
    #expect(rows(try await page.lines([right, right, left, left])) == ["fruit", "salt"])
    #expect(held.selected == "fruit")
  }

  @Test
  func `Enter chooses a branch and leaves it as it is`() async throws {
    let held = Held()
    let page = ProgramPanelPage {
      SearchPanel(items: larder()).onActivate { held.told.append($0) }
    }
    #expect(rows(try await page.lines([enter])) == ["fruit", "salt"])
    #expect(held.told == ["fruit"])
  }

  @Test
  func `a branch without children is a branch`() async throws {
    let held = Held()
    let page = ProgramPanelPage {
      SearchPanel(items: [SearchPanelItem("later", value: "later").children([])])
        .expanded(held.binding)
    }
    _ = try await page.lines([right])
    #expect(held.expanded == ["later"])
  }

  // MARK: What is expanded

  @Test
  func `the program holds what is expanded`() async throws {
    let held = Held()
    held.expanded = ["fruit"]
    let page = ProgramPanelPage {
      SearchPanel(items: larder()).expanded(held.binding)
    }
    #expect(rows(try await page.lines()) == ["fruit", "apple", "berries", "salt"])
    #expect(
      rows(try await page.lines([down, down, right]))
        == ["fruit", "apple", "berries", "currant", "salt"])
    #expect(held.expanded == ["fruit", "berries"])
  }

  @Test
  func `a program that refuses to expand a branch keeps it closed`() async throws {
    let page = ProgramPanelPage {
      SearchPanel(items: larder()).expanded(
        Binding {
          []
        } set: { _ in
        })
    }
    #expect(rows(try await page.lines([right])) == ["fruit", "salt"])
  }

  @Test(arguments: [false, true])
  func `a branch that comes back is expanded as it was`(isHeldByProgram: Bool)
    async throws
  {
    let held = Held()
    let page = ProgramPanelPage {
      let panel = SearchPanel(items: larder(withFruit: held.hasFruit))
        .actions([
          SearchPanelAction("Hide") { held.hasFruit.toggle() }.keyboardShortcut(
            "ctrl", "t")
        ])
      if isHeldByProgram {
        panel.expanded(held.binding)
      } else {
        panel
      }
    }
    let toggle = InputEvent.key(Key(code: .character("t"), modifiers: .control))
    #expect(rows(try await page.lines([right, toggle])) == ["salt"])
    held.hasFruit = true
    held.expanded = []
    #expect(
      rows(try await page.lines([right, toggle, toggle]))
        == ["fruit", "apple", "berries", "salt"])
  }

  @Test
  func `a selected row in a closed branch gives the selection to the branch`()
    async throws
  {
    let held = Held()
    held.selected = "currant"
    let page = ProgramPanelPage {
      SearchPanel(items: larder(), selection: held.selection)
        .onActivate { held.told.append($0) }
    }
    _ = try await page.lines([enter])
    #expect(held.selected == "fruit")
    #expect(held.told == ["fruit"])
  }

  // MARK: Searching

  @Test
  func `a search finds a row in a closed branch, and closes nothing`() async throws {
    let held = Held()
    let page = ProgramPanelPage {
      SearchPanel(items: larder()).expanded(held.binding)
        .onActivate { held.told.append($0) }
    }
    let found = try await page.lines("currant".map { listKey($0) } + [enter])
    #expect(rows(found) == ["currant", "fruit", "berries", "currant"])
    // The first is the search field.
    #expect(held.told == ["currant"])
    #expect(held.expanded.isEmpty)
  }

  @Test
  func `matches a program finds are shown in branches that are closed`() async throws {
    let held = Held()
    var query = ""
    let page = ProgramPanelPage {
      SearchPanel(items: larder())
        .query(
          Binding {
            query
          } set: {
            query = $0
          }
        )
        .matched(to: query)
        .expanded(held.binding)
    }
    #expect(rows(try await page.lines([listKey("x")])) == names)
    #expect(held.expanded.isEmpty)
    query = ""
    #expect(
      rows(try await page.lines([listKey("x"), listKey(.backspace)])) == [
        "fruit", "salt",
      ])
  }

  @Test(arguments: [true, false])
  func `a click on the mark of a branch that cannot close selects it`(isSearched: Bool)
    throws
  {
    let held = Held()
    held.selected = "salt"
    let screen = StyledScreen(columns: 60, rows: 18) {
      let panel = SearchPanel(items: larder(), selection: held.selection)
      if isSearched {
        panel.query(.constant("a")).matched(to: "a")
      } else {
        panel.expanded(.constant(["fruit"]))
      }
    }
    try screen.click("▾")
    #expect(held.selected == "fruit")
    #expect(screen.text.contains("apple"))
  }

  // MARK: The key legend

  @Test
  func `the legend lists the keys that do something on the row`() async throws {
    let page = ProgramPanelPage { SearchPanel(items: larder()) }
    func legend(_ keys: [InputEvent]) async throws -> String {
      try await page.lines(columns: 120, keys).last ?? ""
    }
    // On a closed branch, an open one, a row in it, and a row in none.
    let closed = try await legend([])
    #expect(closed.contains("→") && !closed.contains("←"))
    let open = try await legend([right])
    #expect(open.contains("→") && open.contains("←"))
    let leaf = try await legend([right, right])
    #expect(!leaf.contains("→") && leaf.contains("←"))
    let outside = try await legend([down])
    #expect(!outside.contains("→") && !outside.contains("←"))
  }
}
