import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

/// A one-row view that takes focus and draws its name, in brackets while it has focus.
private struct Stop: DescribedView {
  let name: String
  var prefersDefault = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "stop", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(environment.isFocused ? "[\(name)]" : name)
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

/// `rows` blank rows.
private func gap(_ rows: Int) -> TesseraCore.Text {
  TesseraCore.Text(String(repeating: "\n", count: rows - 1))
}

/// Ten controls, each four rows below the one before it, in a page that scrolls.
private struct LongPage: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(0..<10), id: \.self) { index in
          Stop(name: "c\(index)")
          gap(3)
        }
      }
    }
  }
}

/// A page that scrolls and holds a smaller one between two controls of its own.
private struct NestedPage: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Stop(name: "before")
        gap(6)
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Stop(name: "in0")
            gap(4)
            Stop(name: "in1")
            gap(4)
            Stop(name: "in2")
          }
        }
        .frame(height: 3)
        gap(6)
        Stop(name: "after")
      }
    }
  }
}

/// A page that scrolls under an open layer that takes focus and scrolls too. The view
/// itself takes no focus; a layer needs a described view as its owner.
private struct Covered: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Stop(name: "page0")
        gap(12)
        Stop(name: "page1")
      }
    }
    .layer(
      isOpen: true, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Stop(name: "layer0")
            gap(3)
            Stop(name: "layer1")
          }
        }
        .frame(width: 10, height: 2)
      })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

@MainActor
private func laidOut<Root: View>(
  columns: Int = 20, rows: Int = 6, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// Presses `event` and draws the frame after it, as a host's step does.
@MainActor
private func press(_ event: InputEvent, in graph: ViewGraph) {
  graph.beginStep()
  _ = graph.dispatch(event)
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
private func label(_ identity: NodeIdentity?, in graph: ViewGraph) -> String {
  graph.diagnostics.nodes.first { $0.identity == identity }?.viewDescription?.label ?? "-"
}

/// The name of the focused view, with `?` after it when it shows no cell.
@MainActor
private func focused(_ graph: ViewGraph) -> String {
  let identity = graph.focusedIdentity
  guard let node = graph.diagnostics.nodes.first(where: { $0.identity == identity })
  else {
    return "-"
  }
  let name = node.viewDescription?.label ?? "-"
  let shows = node.frame.intersection(node.clip).map { !$0.isEmpty } ?? false
  return shows ? name : name + "?"
}

/// What has focus after each of `count` presses of `event`.
@MainActor
private func walk(_ event: InputEvent, _ count: Int, in graph: ViewGraph) -> [String] {
  (0..<count).map { _ in
    press(event, in: graph)
    return focused(graph)
  }
}

@MainActor
private func identity(_ name: String, in graph: ViewGraph) throws -> NodeIdentity {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.label == name })
    .identity
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Focus of views scrolled out of sight` {
  @Test(arguments: [(80, 24), (40, 12)])
  func `Tab walks every control of a long page, shows each, and wraps both ways`(
    columns: Int, rows: Int
  ) {
    let graph = laidOut(columns: columns, rows: rows) { LongPage() }
    let names = (0..<10).map { "c\($0)" }

    let atLaunch = focused(graph)
    let order = graph.focusOrder.map { label($0, in: graph) }
    let forward = walk(tab, 11, in: graph)
    let backward = walk(backTab, 11, in: graph)

    #expect(atLaunch == "c0")
    #expect(order == names)
    #expect(forward == Array(names.dropFirst()) + ["c0", "c1"])
    #expect(backward == ["c0"] + names.reversed())
  }

  @Test
  func `Tab goes through a nested scroll view in document order and both ports reveal`() {
    let graph = laidOut { NestedPage() }

    let forward = walk(tab, 5, in: graph)
    let backward = walk(backTab, 5, in: graph)

    #expect(forward == ["in0", "in1", "in2", "after", "before"])
    #expect(backward == ["after", "in2", "in1", "in0", "before"])
  }

  @Test
  func `Tab walks a page scrolled sideways`() {
    let graph = laidOut(columns: 8, rows: 1) {
      ScrollView(.horizontal) {
        HStack(spacing: 0) {
          Stop(name: "a")
          TesseraCore.Text("0123456789")
          Stop(name: "b")
          TesseraCore.Text("0123456789")
          Stop(name: "c")
        }
      }
      .scrollIndicators(.hidden)
    }

    let forward = walk(tab, 3, in: graph)
    let backward = walk(backTab, 2, in: graph)

    #expect(forward == ["b", "c", "a"])
    #expect(backward == ["c", "b"])
  }

  @Test
  func `Tab passes over views that something other than the scroll view hides`() throws {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "top")
          gap(8)
          VStack(alignment: .leading, spacing: 0) {
            TesseraCore.Text("x")
            Stop(name: "clipped")
          }
          .frame(height: 1)
          Stop(name: "inert").inert()
          Stop(name: "hidden").hidden()
          Stop(name: "flat").frame(height: 0)
          Stop(name: "far")
        }
      }
    }

    let order = graph.focusOrder.map { label($0, in: graph) }
    let refused = try ["clipped", "inert", "hidden", "flat"].filter {
      try !graph.focus(identity($0, in: graph))
    }
    let forward = walk(tab, 2, in: graph)

    #expect(order == ["top", "far"])
    #expect(refused == ["clipped", "inert", "hidden", "flat"])
    #expect(forward == ["far", "top"])
  }

  @Test
  func `under a layer that takes focus Tab walks the layer and nothing of the page`()
    throws
  {
    let graph = laidOut(columns: 20, rows: 10) {
      Covered()
    }

    let order = graph.focusOrder.map { label($0, in: graph) }
    let refused = try !graph.focus(identity("page1", in: graph))
    let forward = walk(tab, 2, in: graph)

    #expect(order == ["layer0", "layer1"])
    #expect(refused)
    #expect(forward == ["layer1", "layer0"])
  }

  @Test
  func `default focus goes to a view on screen, not one scrolled away that asks for it`()
  {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "near")
          gap(12)
          Stop(name: "far").prefersDefaultFocus()
        }
      }
    }

    #expect(focused(graph) == "near")
  }

  @Test
  func
    `with nothing on screen to focus, Tab takes the first view and Shift-Tab the last`()
  {
    func page() -> ViewGraph {
      laidOut {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            gap(12)
            Stop(name: "first")
            gap(12)
            Stop(name: "last")
          }
        }
      }
    }
    let forward = page()
    let backward = page()

    #expect(focused(forward) == "-")
    #expect(walk(tab, 1, in: forward) == ["first"])
    #expect(walk(backTab, 1, in: backward) == ["last"])
  }

  @Test
  func `the program's focus on a view scrolled away is granted and the view revealed`()
    throws
  {
    let graph = laidOut { LongPage() }

    let granted = try graph.focus(identity("c7", in: graph))
    graph.update()
    graph.layoutIfNeeded()

    #expect(granted)
    #expect(focused(graph) == "c7")
  }

  @Test
  func `focus moves though the program refuses the offset, and Tab goes on from there`() {
    let graph = laidOut {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(0..<3), id: \.self) { index in
            Stop(name: "c\(index)")
            gap(7)
          }
        }
      }
    }

    let forward = walk(tab, 4, in: graph)

    #expect(forward == ["c1?", "c2?", "c0", "c1?"])
  }
}
