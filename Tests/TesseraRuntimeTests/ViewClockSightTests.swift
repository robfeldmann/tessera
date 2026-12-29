import Tessera
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

/// What the program holds, and the times in milliseconds the body of each view read.
private final class Page {
  var isOpen = false
  var read: [String: [Int]] = [:]
}

/// A one-row view that beats and notes each evaluation of its body.
private struct Beating: DescribedView {
  var interval = Duration.milliseconds(100)
  let name: String
  let page: Page

  var viewDescription: ViewDescription {
    ViewDescription(role: "beating", label: name)
  }

  var body: some View {
    EnvironmentReader { environment in
      note(environment.now)
    }
  }

  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .every(interval)
  }

  private func note(_ now: Duration) -> TextRows {
    page.read[name, default: []].append(Int(now / .milliseconds(1)))
    return TextRows(name)
  }
}

/// A view over the whole page that opens a layer taking the keys, which beats too.
private struct Opener: DescribedView {
  let page: Page

  var viewDescription: ViewDescription {
    ViewDescription(role: "opener")
  }

  var body: some View {
    Beating(name: "page", page: page).inert()
      .layer(
        isOpen: page.isOpen, policy: .exclusive, placement: .screen(.bottom),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { Beating(interval: .milliseconds(70), name: "layer", page: page) })
  }
}

/// A one-row view that leaves once its life is over.
private struct Banner: StatefulView {
  var life = Duration.seconds(1)
  let name: String
  /// Whether its life is over.
  var viewState = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "banner", label: name)
  }

  var body: some View {
    if !viewState {
      TextRows(name)
    }
  }

  func reconcile(
    _ isOver: inout Bool, isFocused: Bool, in environment: EnvironmentValues
  ) {
    isOver = environment.now >= life
  }

  func tickRequirement(
    state isOver: Bool, in environment: EnvironmentValues
  ) -> TickRequirement {
    isOver ? .none : .at(life)
  }
}

private func makeGraph<Root: View>(
  columns: Int = 12, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: 4))
  graph.layoutIfNeeded()
  return graph
}

/// The first `columns` of each row of `graph`, drawn.
private func rows(of graph: ViewGraph, size: TerminalSize, columns: Int) -> [String] {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    (0..<columns).map { column -> String in
      guard case .grapheme(let text) = buffer[row, column].content else {
        return ""
      }
      return text
    }.joined()
  }
}

private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 1, row: 1)))
}

@Test
func `a view the wheel scrolls away stops ticking, and catches up as it scrolls back`() {
  let page = Page()
  let graph = makeGraph {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Beating(name: "a", page: page)
        TextRows(repeatElement("line", count: 20).joined(separator: "\n"))
      }
    }
  }
  #expect(graph.nextTick == .milliseconds(100))

  _ = graph.dispatch(wheel(.down))
  #expect(graph.nextTick == nil)
  #expect(!graph.advance(to: .seconds(1)))
  #expect(page.read == ["a": [0]])

  for _ in 0..<3 {
    _ = graph.dispatch(wheel(.up))
  }
  #expect(graph.nextTick == .milliseconds(1_100))
  #expect(page.read == ["a": [0, 1_000]])
}

@Test
func `a candidate that does not fit asks for nothing until it is chosen`() {
  let page = Page()
  let graph = makeGraph {
    ViewThatFits(in: .horizontal) {
      Beating(name: "a wide view", page: page)
      TextRows("no")
    }
  }
  #expect(graph.nextTick == .milliseconds(100))

  graph.resize(to: TerminalSize(columns: 6, rows: 4))
  #expect(graph.nextTick == nil)
  #expect(!graph.advance(to: .seconds(1)))

  graph.resize(to: TerminalSize(columns: 12, rows: 4))
  #expect(graph.nextTick == .milliseconds(1_100))
  #expect(page.read == ["a wide view": [0, 1_000]])
}

@Test
func `an inert view under a layer ticks beside what the layer holds`() {
  let page = Page()
  let graph = makeGraph { Opener(page: page) }
  page.isOpen = true
  graph.update()
  graph.layoutIfNeeded()
  page.read = [:]

  #expect(graph.nextTick == .milliseconds(70))
  graph.advance(to: .milliseconds(70))
  #expect(graph.nextTick == .milliseconds(100))
  graph.advance(to: .milliseconds(100))
  #expect(graph.nextTick == .milliseconds(140))
  #expect(page.read == ["layer": [70], "page": [100]])

  page.isOpen = false
  graph.update()
  #expect(graph.nextTick == .milliseconds(200))
}

@Test
func `views overdue below the fold all catch up in the frame they come in`() {
  let size = TerminalSize(columns: 8, rows: 4)
  let graph = ViewGraph(
    root: {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("1\n2\n3\n4")
          ForEach(1...6, id: \.self) { Banner(name: "ban \($0)") }
          Banner(life: .seconds(10), name: "last")
          TextRows("end")
        }
      }
    }, size: size)
  graph.layoutIfNeeded()
  #expect(!graph.advance(to: .seconds(2)))

  // Each banner that leaves brings the next into sight, more of them than a layout has
  // passes.
  _ = graph.dispatch(wheel(.down))
  let shown = rows(of: graph, size: size, columns: 4)

  #expect(shown == ["2", "3", "4", "last"])
  #expect(graph.nextTick == .seconds(10))
  #expect(graph.tickRequirements == [.at(.seconds(10))])
}

@Test
func `a tick keeps the count of scroll geometries not yet reported`() {
  let page = Page()
  var lines = 5
  let size = TerminalSize(columns: 8, rows: 3)
  let graph = ViewGraph(
    root: {
      VStack(alignment: .leading, spacing: 0) {
        Beating(name: "a", page: page)
        ScrollView {
          TextRows((1...lines).map { "line \($0)" }.joined(separator: "\n"))
        }
        .onScrollGeometryChange(for: ScrollGeometry.self) {
          $0
        } action: { _, _ in
          // Every geometry told grows the content, so the last one of a layout waits.
          lines += 1
        }
      }
    }, size: size)
  _ = rows(of: graph, size: size, columns: 1)
  #expect(graph.statistics.unreportedScrollGeometries == 1)

  #expect(graph.advance(to: .milliseconds(100)))

  #expect(graph.statistics.unreportedScrollGeometries == 1)
}
