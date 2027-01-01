import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

private let names = ["Alpha", "Bravo", "Charlie", "Delta"]

private let pages = names.map { Text($0).tag($0) }

/// What the program holds: its entries, the current one and the keys of the bar.
private final class Model {
  var items: [Choice<String>]
  var selection: String?
  let keys: TabBarKeys

  init(
    _ items: [Choice<String>] = pages, selection: String? = "Bravo",
    keys: TabBarKeys = .digits
  ) {
    self.items = items
    self.selection = selection
    self.keys = keys
  }
}

@MainActor
private func screen(_ model: Model, columns: Int) -> ViewGraph {
  let graph = ViewGraph(
    root: {
      TabBar(selection: model.selection) {
        for option in model.items {
          option
        }
      }
      .keys(model.keys).onSelect { model.selection = $0 }
      .tabBarStyle(.underlined)
    }, size: TerminalSize(columns: columns, rows: 8))
  graph.layoutIfNeeded()
  return graph
}

/// The rows `graph` draws at `columns`, without the blanks at their ends.
@MainActor
private func rows(_ graph: ViewGraph, columns: Int) -> [String] {
  graph.resize(to: TerminalSize(columns: columns, rows: 8))
  graph.update()
  return drawnText(of: graph, columns: columns, rows: 8)
    .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
}

@MainActor
private func press(_ character: Character, in graph: ViewGraph) {
  graph.layoutIfNeeded()
  _ = graph.dispatch(listKey(character))
  graph.update()
}

@MainActor
@Suite
struct `A tab bar with little room` {
  @Test
  func `an open More leaves the current entry its cells and cuts the others`() {
    let graph = screen(Model(), columns: 24)
    press("0", in: graph)

    #expect(rows(graph, columns: 24)[0] == " Alpha  Bravo  More 2 ˄")
    #expect(rows(graph, columns: 22)[0] == " Al…  Bravo  More 2 ˄")
    #expect(rows(graph, columns: 16)[0] == " Bra…  More 3 ˄")
  }

  @Test
  func `the current entry takes the row alone where More leaves it no character`() {
    let graph = screen(Model(), columns: 24)
    let shown = [14, 13, 7, 6, 4, 3, 2].map { rows(graph, columns: $0)[0] }

    #expect(
      shown == [" B…  More 3 ˅", " Bravo", " Bravo", " Bra…", " B…", " B…", " B"])
  }

  @Test
  func `a filled bar cuts the entry it draws alone inside its caps`() {
    let graph = ViewGraph(
      root: {
        TabBar(selection: "Bravo") {
          for option in pages {
            option
          }
        }.tabBarStyle(.filled)
      },
      size: TerminalSize(columns: 6, rows: 8))
    graph.layoutIfNeeded()

    #expect(rows(graph, columns: 6)[0] == "▐Bra…▌")
    #expect(rows(graph, columns: 3)[0] == "▐B…")
  }

  @Test
  func `a bar with no current entry keeps More`() {
    let graph = screen(Model(selection: nil), columns: 10)

    #expect(rows(graph, columns: 10)[0] == " More 4 ˅")
  }

  @Test
  func `the keys reach the entries an entry drawn alone leaves out`() {
    let brackets = Model(keys: .brackets)
    let stepped = screen(brackets, columns: 8)
    press("]", in: stepped)
    #expect(brackets.selection == "Charlie")
    #expect(rows(stepped, columns: 8)[0] == " Charl…")

    let digits = Model()
    let graph = screen(digits, columns: 8)
    press("4", in: graph)
    #expect(digits.selection == "Delta")
    press("0", in: graph)
    #expect(rows(graph, columns: 13).contains { $0.contains("▌ Alpha") })
    _ = graph.dispatch(listKey(.enter))
    #expect(digits.selection == "Alpha")
  }

  @Test
  func `More's open menu keeps its cursor and keys when a resize leaves More no room`() {
    let model = Model()
    let graph = screen(model, columns: 24)
    press("0", in: graph)
    _ = graph.dispatch(listKey(.down))

    let narrow = rows(graph, columns: 13)
    #expect(narrow[0] == " Bravo")
    #expect(narrow.contains { $0.contains("▌ Delta") })
    press("0", in: graph)
    #expect(!rows(graph, columns: 13).contains { $0.contains("Delta") })
    press("0", in: graph)
    #expect(rows(graph, columns: 13).contains { $0.contains("Delta") })
    #expect(rows(graph, columns: 24)[0].contains("Bravo"))
  }

  @Test
  func `a menu hangs right under a bar that does not draw what it opens from`() {
    let opened = screen(Model(), columns: 13)
    press("0", in: opened)
    #expect(rows(opened, columns: 13)[2].hasPrefix("╭"))

    let narrowed = screen(Model(), columns: 20)
    press("0", in: narrowed)
    #expect(rows(narrowed, columns: 20)[2].contains("╭"))
    #expect(rows(narrowed, columns: 13)[2].hasPrefix("╭"))
  }

  @Test
  func `More counts an entry its open menu leaves no cells`() {
    let model = Model(
      [
        Text("Home").tag("Home"),
        Text("Logs").tag("Logs").menu {
          Text("Today").tag("Today")
        },
        Text("Config").tag("Config"),
      ], selection: "Home")
    let graph = screen(model, columns: 24)
    _ = graph.dispatch(
      .mouse(
        MouseEvent(
          kind: .press(.left), position: TerminalPosition(column: 8, row: 0))))
    graph.update()
    #expect(rows(graph, columns: 24)[0] == " Home  Logs ˄  Config")

    let narrow = rows(graph, columns: 18)
    #expect(narrow[0] == " Home  More 2 ˅")
    #expect(narrow[2].hasPrefix("╭"))
    #expect(narrow.contains { $0.contains("Today") })
  }

  @Test
  func `an entry beside More shows a letter after its icon`() {
    let icon = Model(
      [Text("Bravo").tag("Bravo").icon(.rocket)] + [pages[0], pages[2]])
    let named = screen(icon, columns: 16)
    #expect(
      [16, 15, 14].map { rows(named, columns: $0)[0] }
        == [" ⇑ B…  More 2 ˅", " ⇑ Bravo", " ⇑ Bravo"])

    let glyph = Spans([TextSpan("\u{F00C}", tokens: [.icon]), TextSpan(" Bravo")])
    let inLabel = screen(
      Model([Text(glyph).tag("Bravo"), pages[0], pages[2]]), columns: 15)
    #expect(rows(inLabel, columns: 15)[0] == " ✔ Bravo")

    let only = Model(
      [Text("").tag("Bravo").icon(.rocket).count(12_345), pages[0], pages[2]])
    #expect(rows(screen(only, columns: 14), columns: 14)[0] == " ⇑…  More 2 ˅")
  }

  @Test
  func `a wide character that does not fit whole before the cut mark is left out`() {
    let graph = screen(
      Model([Text("日本語").tag("a"), pages[2]], selection: "a"), columns: 16)

    #expect(rows(graph, columns: 16)[0].filter { $0 != " " } == "日…More1˅")
    // One cell before the mark holds none of the label.
    #expect(rows(graph, columns: 14)[0].filter { $0 != " " } == "日本語")
  }

  @Test
  func `a closed bar fits again as the program adds and removes entries`() {
    let model = Model(Array(pages.prefix(3)))
    let graph = screen(model, columns: 24)
    var shown = [rows(graph, columns: 24)[0]]
    for items in [pages, Array(pages.dropFirst()), Array(pages.prefix(2))] {
      model.items = items
      shown.append(rows(graph, columns: 24)[0])
    }

    #expect(
      shown == [
        " Alpha  Bravo  Charlie", " Alpha  Bravo  More 2 ˅", " Bravo  Charlie  Delta",
        " Alpha  Bravo",
      ])
  }

  @Test(arguments: [
    (TabBarKeys.brackets, true, true), (.digits, true, false), (.none, false, false),
  ])
  func `only an entry with a key says its menu is reached by one`(
    keys: TabBarKeys, ninth: Bool, tenth: Bool
  ) {
    let items = (1...10).map { number in
      let item = Text("\(number)").tag("\(number)")
      return number < 9
        ? item : item.menu { Text("Row").tag("row \(number)") }
    }
    let parts = tabBarControl(items, selection: "1", keys: keys)
      .describedParts(in: TerminalSize(columns: 80, rows: 2), charset: .unicode)

    #expect(parts.suffix(2).map { $0.leadsTo != nil } == [ninth, tenth])
  }
}
