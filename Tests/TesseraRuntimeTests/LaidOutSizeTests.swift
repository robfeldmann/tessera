import Tessera
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

/// What the pager fixture saw of its size, in the order it saw it.
private final class Seen {
  var atReconcile: [TerminalSize?] = []
}

/// A pager over `rows` lines that takes the whole viewport: it declares PgDn only while its
/// content is taller than the height it was laid out at, and pages its top line by that
/// height, so its keys and its `receive` both depend on the size.
private struct Pager: SizeAwareView {
  struct Top: Equatable, Sendable {
    var line = 0
  }

  var rows: Int
  var seen: Seen
  var viewState = Top()
  var laidOutSize: TerminalSize?

  var viewDescription: ViewDescription {
    ViewDescription(role: "pager", label: "pager")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    guard let height = laidOutSize?.rows, rows > height else {
      return []
    }
    return [
      KeyDeclaration(
        KeyPattern(.pageDown), label: "page", event: DescribedEvent(name: "page"))
    ]
  }

  var stateDescription: [String: DescriptionValue] {
    [
      "top": .integer(viewState.line),
      "size": .string(laidOutSize.map { "\($0.columns)x\($0.rows)" } ?? "nil"),
    ]
  }

  var body: some View {
    Spacer().frame(width: 10)
  }

  func reconcile(_ state: inout Top, isFocused: Bool) {
    seen.atReconcile.append(laidOutSize)
  }

  func receive(_ event: DescribedEvent, state: inout Top) -> EventDisposition {
    guard let height = laidOutSize?.rows, rows > height else {
      return .ignored
    }
    state.line = min(state.line + height, rows - height)
    return .handled
  }
}

private let pageDown = InputEvent.key(Key(code: .pageDown))

@MainActor
private func state(_ graph: ViewGraph, _ name: String) -> DescriptionValue? {
  graph.diagnostics.nodes.first { $0.viewDescription?.label == "pager" }?.viewState[name]
}

/// The text of the reader at the bottom of the graph.
@MainActor
private func text(_ graph: ViewGraph, _ size: TerminalSize) -> String {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  let row = size.rows - 1
  return (0..<size.columns).map { column -> String in
    if case .grapheme(let grapheme) = buffer[row, column].content {
      return grapheme
    }
    return ""
  }.joined()
}

@MainActor
private func legend(_ graph: ViewGraph) -> [String] {
  graph.keyDeclarations().map(\.declaration.label)
}

@MainActor
struct LaidOutSizeTests {
  @Test
  func `a view sees no size before its first layout and its frame size after`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pager(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6))

    #expect(state(graph, "size") == .string("nil"))
    #expect(seen.atReconcile == [nil])

    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("10x6"))
  }

  @Test
  func `a key and its legend entry follow the height the view was laid out at`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pager(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()

    #expect(legend(graph) == ["page"])

    graph.resize(to: TerminalSize(columns: 10, rows: 25))
    #expect(legend(graph).isEmpty)
    #expect(graph.keyOffers(for: Key(code: .pageDown)).isEmpty)
    #expect(graph.dispatch(pageDown) == .ignored)

    graph.resize(to: TerminalSize(columns: 10, rows: 8))
    #expect(legend(graph) == ["page"])
    #expect(graph.keyOffers(for: Key(code: .pageDown)).count == 1)
  }

  @Test
  func `a key moves the view by the height of the layout the person saw`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pager(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6))
    _ = graph.dispatch(InputEvent.key(Key(code: .tab)))

    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(6))

    // A resize between two keys is laid out before the second key is routed.
    graph.resize(to: TerminalSize(columns: 10, rows: 4))
    #expect(graph.dispatch(pageDown) == .handled)
    #expect(state(graph, "top") == .integer(10))
    #expect(state(graph, "size") == .string("10x4"))

    graph.resize(to: TerminalSize(columns: 10, rows: 30))
    #expect(graph.dispatch(pageDown) == .ignored)
    #expect(state(graph, "top") == .integer(10))
  }

  @Test
  func `a value the app builds again keeps the size its node was laid out at`() {
    let seen = Seen()
    var rows = 20
    let graph = ViewGraph(
      root: { Pager(rows: rows, seen: seen) }, size: TerminalSize(columns: 10, rows: 6))
    graph.layoutIfNeeded()
    seen.atReconcile = []

    rows = 40
    graph.update()

    #expect(seen.atReconcile == [TerminalSize(columns: 10, rows: 6)])
    #expect(state(graph, "size") == .string("10x6"))
    #expect(legend(graph) == ["page"])
  }

  @Test
  func `a reader of the declared keys follows the height of a resize`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Pager(rows: 20, seen: seen)
          DeclaredKeysReader(
            reading: { $0.map(\.declaration.label) },
            content: { Text($0.isEmpty ? "none" : $0.joined(separator: ",")) })
        }
      }, size: TerminalSize(columns: 10, rows: 6))
    var size = TerminalSize(columns: 10, rows: 6)
    func reader() -> String {
      text(graph, size)
    }

    #expect(reader() == "page")
    size = TerminalSize(columns: 10, rows: 30)
    graph.resize(to: size)
    #expect(reader() == "none")
    size = TerminalSize(columns: 10, rows: 8)
    graph.resize(to: size)
    #expect(reader() == "page")
  }

  @Test
  func `a graph that routes no input tells the view no size`() {
    let seen = Seen()
    let graph = ViewGraph(
      root: { Pager(rows: 20, seen: seen) }, size: TerminalSize(columns: 10, rows: 6))
    graph.routesInput = false

    graph.layoutIfNeeded()

    #expect(state(graph, "size") == .string("nil"))
    #expect(graph.dispatch(pageDown) == .ignored)
    #expect(graph.keyDeclarations().isEmpty)
  }
}
