import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `The rows of a list` {
  @Test
  func `a ForEach's key names its row, whatever the row holds`() {
    var selection: String? = "a"
    let graph = ListGraph {
      List(selection: selection) {
        ForEach(["a", "b", "c"], id: \.self) { name in
          Item("row \(name)")
        }
      }
      .onSelect { selection = $0 }
    }
    graph.press(.tab, .down)
    #expect(selection == "b")
  }

  @Test
  func `the value written is the ForEach's key, in its own type`() {
    var selection: Beast? = .heron
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach(Beast.allCases, id: \.self) { Item($0.rawValue) }
      }
    }
    graph.press(.tab, .down)
    #expect(selection == .otter)
  }

  @Test
  func `rows whose values read the same are told apart`() {
    var selection: Named? = Named(number: 1)
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach([Named(number: 1), Named(number: 2), Named(number: 3)], id: \.self) {
          Item("row \($0.number)")
        }
      }
    }
    graph.press(.tab, .down)
    graph.press(.down)
    #expect(selection == Named(number: 3))
  }

  @Test
  func
    `a row that is no item is selected by its id, and one without an id is passed over`()
  {
    var selection: Beast? = .heron
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("Heron").id(Beast.heron)
        Text("Fed at dusk")
        Text("Otter").id(Beast.otter)
      }
    }
    graph.press(.tab, .down)
    #expect(selection == .otter)
  }

  @Test(arguments: [false, true])
  func `the key of a section names no heading, whatever the section holds`(
    isCollapsible: Bool
  ) {
    let sections = [("Fruit", ["apple", "pear"]), ("Bread", []), ("Veg", ["leek"])]
    var selection: String? = "apple"
    var heard: [String] = []
    let graph = ListGraph(rows: 12) {
      List(selection: selection) {
        ForEach(sections, id: \.0) { name, foods in
          Text(name)
          if isCollapsible {
            if !foods.isEmpty {
              ForEach(foods, id: \.self) { Item($0) }
            }
          } else {
            ForEach(foods, id: \.self) { Item($0) }
          }
        }
      }
      .onSelect {
        selection = $0
        heard.append($0)
      }
    }
    graph.press(.tab, .down, .down, .down, .home)
    graph.send(listClick(column: 3, row: 3))
    #expect(heard == ["pear", "leek", "apple"])
  }

  @Test(arguments: UnusableRow.allCases)
  func `a row that is disabled or inert is passed over, however that is written`(
    row: UnusableRow
  ) {
    var selection = "a"
    var heard: [String] = []
    let graph = ListGraph(rows: 8) {
      List(selection: selection) {
        Item("a").id("a")
        row.view
        Item("c").id("c")
      }
      .onSelect {
        selection = $0
        heard.append($0)
      }
      .onActivate { heard.append("open \($0)") }
    }
    graph.press(.tab)
    graph.send(listClick(column: 3, row: 1), listClick(column: 3, row: 1))
    #expect(heard.isEmpty)
    graph.press(.down)
    #expect(heard == ["c"])
    selection = "b"
    graph.update()
    graph.press(.enter)
    #expect(heard == ["c"])
  }

  @Test
  func `a row that holds something disabled can be selected`() {
    var selection = "a"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Item("a").id("a")
        HStack {
          Button("Feed") {}.disabled()
          Text("b")
        }
        .id("b")
        Text("c").disabled(false).id("c")
      }
    }
    graph.press(.tab, .down)
    #expect(selection == "b")
    graph.press(.down)
    #expect(selection == "c")
  }

  @Test
  func `the id written on a row names it before the key of its ForEach does`() {
    var selection: String? = "id-a"
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach(["a", "b", "c"], id: \.self) { Item($0).id("id-" + $0).tone(.info) }
      }
    }
    #expect(graph.list["selectedRow"] == .integer(0))
    graph.press(.tab, .down)
    #expect(selection == "id-b")
    selection = "a"
    graph.update()
    #expect(graph.list["selectedRow"] == nil)
  }

  @Test
  func `finds a row by its id where only some rows have one`() {
    var selection: Int? = 1
    let graph = ListGraph {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        ForEach(0..<4, id: \.self) { number in
          number == 2 ? AnyView(Item("two").id(20)) : AnyView(Item("row \(number)"))
        }
      }
    }
    graph.press(.tab, .down)
    #expect(selection == 20)
    #expect(graph.list["selectedRow"] == .integer(2))
    graph.press(.down)
    #expect(selection == 3)
  }

  @Test
  func `a key goes past the rows that have the value already selected`() {
    let values = ["a", "a", "a", "a", "a", "b", "c", "c", "c"]
    var selection = "a"
    var heard: [String] = []
    let graph = ListGraph(rows: 3) {
      List(selection: selection) {
        ForEach(values.indices, id: \.self) { Item(values[$0]).id(values[$0]) }
      }
      .onSelect {
        selection = $0
        heard.append($0)
      }
    }
    graph.press(.tab, .home, .pageDown, .down)
    #expect(heard == ["b", "c"])
    graph.press(.down, .end, .pageDown, .up, .up, .up)
    #expect(heard == ["b", "c", "b", "a"])
    graph.press(.pageUp, .home)
    #expect(heard == ["b", "c", "b", "a"])
    graph.press(.down)
    #expect(heard == ["b", "c", "b", "a", "b"])
  }

  @Test
  func `a constant selection does not move, and no action hears of it`() {
    var heard: [Beast] = []
    let graph = ListGraph {
      List(selection: .constant(Beast.heron)) {
        ForEach(Beast.allCases, id: \.self) { Item($0.rawValue) }
      }
      .onSelect { heard.append($0) }
      .onActivate { heard.append($0) }
    }
    graph.press(.tab, .down, .enter)
    #expect(heard.isEmpty)
    #expect(graph.list["selectedRow"] == .integer(0))
  }
}

/// A row "b" that nobody can use, in each order its modifiers can be written.
enum UnusableRow: CaseIterable {
  case background, border, erased, idThenDisabled, inert, itemsOwn, overlay, text
  case toneThenDisabled

  @MainActor @ViewBuilder var view: some View {
    switch self {
    case .background:
      Item("b").tone(.error).disabled(true).background { Text("under") }.id("b")
    case .border: Item("b").tone(.error).disabled(true).border().id("b")
    case .erased: AnyView(Item("b").id("b").disabled(true))
    case .idThenDisabled: Item("b").id("b").disabled(true)
    case .inert: Item("b").id("b").inert()
    case .itemsOwn: Item("b").disabled().tone(.error).id("b")
    case .overlay: Item("b").tone(.error).disabled(true).overlay { Text("o") }.id("b")
    case .text: Text("b").disabled(true).id("b")
    case .toneThenDisabled: Item("b").tone(.error).disabled(true).id("b")
    }
  }
}

private enum Beast: String, CaseIterable {
  case heron, otter, stoat
}

/// A value that describes itself as every other of its type does.
private struct Named: Hashable, CustomStringConvertible {
  let number: Int

  var description: String { "beast" }
}
