import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
private func graph<Content: View>(@ViewBuilder _ content: @escaping () -> Content)
  -> ViewGraph
{
  let graph = ViewGraph(root: content, size: TerminalSize(columns: 20, rows: 12))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func screen(of graph: ViewGraph) -> (
  buffer: Buffer, cursor: TerminalPosition?
) {
  let size = TerminalSize(columns: 20, rows: 12)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (buffer, cursorPosition)
}

@MainActor
private func lines(of graph: ViewGraph) -> [String] {
  let buffer = screen(of: graph).buffer
  let size = buffer.size
  return (0..<size.rows).map { row in
    String(
      (0..<size.columns).map { column -> Character in
        guard case .grapheme(let text)? = buffer.cell(row: row, column: column)?.content
        else {
          return " "
        }
        return text.first ?? " "
      })
  }
}

private final class Log {
  var events: [String] = []
}

/// A focusable view that declares a key and declines it.
private struct Declining: DescribedView {
  let log: Log

  var viewDescription: ViewDescription { ViewDescription(role: "declining") }
  var isFocusable: Bool { true }
  var declaredKeys: [KeyDeclaration] {
    [KeyDeclaration(KeyPattern(.character("j")), label: "j", event: .init(name: "j"))]
  }
  var body: some View { Text("probe") }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    log.events.append(event.name)
    return .ignored
  }
}

/// An owner of a layer, which an update passes over for as long as it is the same.
private struct Opener<Layered: View>: DescribedView, Equatable {
  let layered: Layered

  var viewDescription: ViewDescription { ViewDescription(role: "opener") }

  var body: some View {
    // A closure of its own, which no view builder reaches, so the layer holds the content
    // with nothing built around it.
    let content: () -> Layered = { layered }
    return TesseraCore.Text("opener").layer(
      isOpen: true, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") }, content: content)
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private func roles(_ nodes: [DescribedNode]) -> [String] {
  nodes.flatMap { node in
    (node.viewDescription.map { [$0.role] } ?? []) + roles(node.children)
  }
}

@MainActor
struct OptionalViewTests {
  @Test
  func `a view held as an optional takes the cells the view takes`() {
    func drawn<Content: View>(_ content: Content) -> [String] {
      lines(
        of: graph {
          VStack(spacing: 0) {
            content
            HStack(spacing: 0) {
              content
              Text("|")
            }
            Text("below")
          }
        })
    }
    func compare<Content: View>(_ content: Content) {
      let optional: Content? = content
      #expect(drawn(optional) == drawn(content))
    }

    compare(TesseraCore.Text("ab"))
    compare(TesseraCore.Text("ab").padding(1))
    compare(TesseraCore.Text("ab").frame(width: 6, height: 2))
    compare(TesseraCore.Text("ab").layoutPriority(1).frame(maxWidth: .max))
    compare(Input("v"))
  }

  @Test
  func `a view held as an optional is one tab stop and is offered a declined key once`() {
    let log = Log()
    let optional: Declining? = Declining(log: log)
    let graph = graph { VStack { optional } }

    #expect(graph.focusOrder.count == 1)
    #expect(graph.keyOffers(for: Key(code: .character("j"))).count == 1)
    _ = graph.dispatch(.key(Key(code: .character("j"))))
    #expect(log.events == ["j"])
  }

  @Test
  func `a view held as an optional is listed once in the described tree`() {
    let optional: Declining? = Declining(log: Log())
    let graph = graph { VStack { optional } }

    #expect(roles(graph.describedNodes()) == ["col", "declining"])
  }

  @Test
  func `a layer of an optional draws focus where it moved`() {
    func drawnAfterTab<Layered: View>(_ layered: Layered) -> (
      buffer: Buffer, cursor: TerminalPosition?
    ) {
      let graph = graph { Opener(layered: layered) }
      graph.advanceFocus(.forward)
      graph.update()
      graph.layoutIfNeeded()
      return screen(of: graph)
    }
    let fields = VStack(spacing: 0) {
      Input("first")
      Input("second")
    }
    let plain = drawnAfterTab(fields)
    let optional = drawnAfterTab(Optional(fields))

    #expect(optional.buffer == plain.buffer)
    #expect(optional.cursor == plain.cursor)
  }

  @Test
  func `a text held as an optional may go and come back`() {
    var title: TesseraCore.Text? = TesseraCore.Text("ab")
    let graph = graph {
      VStack(spacing: 0) {
        title
        Text("below")
      }
    }
    #expect(lines(of: graph)[0].hasPrefix("ab"))

    for next in [nil, TesseraCore.Text("cd")] {
      title = next
      graph.update()
      graph.layoutIfNeeded()
    }
    #expect(lines(of: graph)[0].hasPrefix("cd"))
  }
}
