import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A list is a stop for the focus while there is something its keys do.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `The focus of a list` {
  @Test
  func `passes by a list with nothing to select, activate or scroll`() {
    let graph = ListGraph(rows: 8) {
      VStack {
        List { Item("read") }
        List(selection: .constant("a")) { Item("a").id("a") }
        List(selection: Binding<String?>(get: { nil }, set: { _ in })) {
          Text("Heading")
          Item("b").id("b").disabled(true)
        }
        Input(text: Binding(get: { "" }, set: { _ in }))
      }
    }
    #expect(graph.focusedRole != "list")
    graph.press(.tab)
    #expect(graph.focusedRole != "list")
  }

  @Test
  func `stops at a list that only activates its row`() {
    var opened: [String] = []
    let graph = ListGraph {
      List(selection: "a") { Item("a").id("a") }.onActivate { opened.append($0) }
    }
    graph.press(.tab, .enter)
    #expect(opened == ["a"])
  }

  @Test
  func `stops at a list to read once its rows no longer fit`() {
    let graph = ListGraph(rows: 8) { reading(6) }
    graph.press(.tab)
    #expect(graph.focusedRole != "list")
    graph.resize(rows: 4)
    graph.press(.tab)
    #expect(graph.focusedRole == "list")
    graph.press(.down)
    #expect(graph.list["scroll"] == .integer(1))
  }

  @Test(arguments: [false, true])
  func `gives the focus on when the rows start to fit, and loses no key`(
    rowsLeave: Bool
  ) {
    var text = ""
    var count = 6
    let graph = ListGraph(rows: 4) {
      VStack {
        Input(text: Binding(get: { text }, set: { text = $0 }))
        reading(count)
      }
    }
    graph.press(.tab)
    #expect(graph.focusedRole == "list")
    if rowsLeave {
      count = 2
      graph.update()
    } else {
      graph.resize(rows: 12)
    }
    #expect(graph.focusedRole == "input")
    graph.send(listKey("x"))
    #expect(text == "x")
  }

  @Test(arguments: [false, true])
  func `keeps the focus while the rows are gone for a moment`(listFirst: Bool) {
    var text = ""
    var rows = ["a", "b", "c"]
    var selection = "b"
    let field = Binding(get: { text }, set: { text = $0 })
    let graph = ListGraph(rows: 8) {
      VStack {
        if !listFirst { Input(text: field) }
        List(selection: Binding(get: { selection }, set: { selection = $0 })) {
          ForEach(rows, id: \.self) { Item($0) }
        }
        if listFirst { Input(text: field) }
      }
    }
    if !listFirst { graph.press(.tab) }
    #expect(graph.focusedRole == "list")
    rows = []
    graph.update()
    graph.send(listKey("x"))
    #expect(graph.focusedRole == "list")
    rows = ["a", "b", "c"]
    graph.update()
    graph.press(.down)
    #expect(selection == "c")
    #expect(text.isEmpty)
  }

  @Test
  func `a key legend with no room for every key keeps Enter before paging`() {
    let list = legends {
      List(selection: 1) { ForEach(0..<99, id: \.self) { Item("row \($0)") } }
        .onSelect { _ in }.onActivate { _ in }
    }
    let tree = legends {
      TreeControl((0..<99).map { TreeNode("row \($0)", id: "n\($0)") }).onActivate { _ in
      }
    }
    let table = legends {
      TableControl(
        columns: [TableControlColumn("c", head: "c")],
        rows: (0..<99).map { TableControlRow("r\($0)", cells: ["c": .text("row \($0)")]) }
      ).selectable().selected("r1").onSelect { _ in }.onActivate { _ in }
    }
    for legends in [list, tree, table] {
      #expect(legends.contains { $0.contains("open") && !$0.contains("page") })
      #expect(!legends.contains { $0.contains("page") && !$0.contains("open") })
      #expect(!legends.contains { $0.contains("open") && !$0.contains("move") })
      #expect(legends.contains { $0.contains("page") }, "\(legends)")
    }
  }
}

/// The key legend under the focused view `content` at each width from 60 columns down to 8.
@MainActor
private func legends(@ViewBuilder of content: @escaping () -> some View) -> [String] {
  (8...60).reversed().map { columns in
    let graph = ListGraph(columns: columns, rows: 8) {
      VStack(spacing: .none) {
        content().frame(height: 7)
        KeyLegend()
      }
    }
    graph.press(.tab)
    return graph.lines.last { !$0.allSatisfy(\.isWhitespace) } ?? ""
  }
}

@MainActor
private func reading(_ count: Int) -> some View {
  List { ForEach(0..<count, id: \.self) { Item("row \($0)") } }
}
