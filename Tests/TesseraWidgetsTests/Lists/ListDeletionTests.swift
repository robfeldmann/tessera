import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A list whose selected row goes away selects its neighbor and says so.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A list that loses its selected row` {
  @Test
  func `selects the row after it, and tells the program`() {
    let page = Page(["a", "b", "c", "d"], selection: "b")
    let graph = page.graph()
    page.names = ["a", "c", "d"]
    graph.update()
    #expect(page.selection == "c")
    #expect(page.heard == ["c"])
  }

  @Test
  func `selects the row before it when it was the last`() {
    let page = Page(["a", "b", "c"], selection: "c")
    let graph = page.graph()
    page.names = ["a", "b"]
    graph.update()
    #expect(page.heard == ["b"])
  }

  @Test
  func `finds its neighbor by name when the rows change places`() {
    let page = Page(["a", "b", "c", "d"], selection: "b")
    let graph = page.graph()
    page.names = ["c", "d", "e", "a"]
    graph.update()
    #expect(page.heard == ["c"])
  }

  @Test
  func `selects the row in its place when its neighbors go with it`() {
    let page = Page(["a", "b", "c", "d", "e"], selection: "c")
    let graph = page.graph()
    page.names = ["a", "e"]
    graph.update()
    #expect(page.heard == ["e"])
  }

  @Test
  func `keeps the selection while it is empty`() {
    let page = Page(["a", "b"], selection: "b")
    let graph = page.graph()
    page.names = []
    graph.update()
    #expect(page.selection == "b")
    page.names = ["a", "b"]
    graph.update()
    #expect(page.selection == "b")
    #expect(page.heard.isEmpty)
  }

  @Test
  func `leaves a selection it never showed, and one the program changed`() {
    let page = Page(["a", "b"], selection: "later")
    let graph = page.graph()
    page.names = ["b"]
    graph.update()
    #expect(page.selection == "later")

    page.names = ["a", "b", "c"]
    page.selection = "c"
    graph.update()
    page.names = ["a", "b"]
    page.selection = nil
    graph.update()
    #expect(page.selection == nil)
    #expect(page.heard.isEmpty)
  }

  @Test
  func `tells a program that keeps its selection once`() {
    let page = Page(["a", "b", "c"], selection: "b", keepsSelection: true)
    let graph = page.graph()
    page.names = ["a", "c"]
    graph.update()
    graph.update()
    #expect(page.heard == ["c"])
  }

  @Test
  func `a constant selection stays, and nobody is told`() {
    var names = ["a", "b", "c"]
    var heard: [String] = []
    let graph = ListGraph {
      List(selection: .constant("b" as String?)) {
        ForEach(names, id: \.self) { Item($0) }
      }
      .onSelect { heard.append($0) }
    }
    names = ["a", "c"]
    graph.update()
    #expect(heard.isEmpty)
  }
}

/// A list of names, its selection, and what the list told the page.
@MainActor
private final class Page {
  var names: [String]
  var selection: String?
  let keepsSelection: Bool
  private(set) var heard: [String] = []

  init(_ names: [String], selection: String?, keepsSelection: Bool = false) {
    self.names = names
    self.selection = selection
    self.keepsSelection = keepsSelection
  }

  /// The list below a toggle, which has the focus, as arriving on a list selects a row.
  func graph() -> ListGraph<some View> {
    ListGraph {
      VStack {
        Toggle("Feeding", isOn: .init(get: { false }, set: { _ in }))
        List(selection: self.selection) {
          ForEach(self.names, id: \.self) { Item($0) }
        }
        .onSelect {
          self.heard.append($0)
          if !self.keepsSelection {
            self.selection = $0
          }
        }
      }
    }
  }
}
