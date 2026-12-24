import Tessera
import TesseraCore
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

  private func note(_ now: Duration) -> Text {
    page.read[name, default: []].append(Int(now / .milliseconds(1)))
    return Text(name)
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

private func makeGraph<Root: View>(
  columns: Int = 12, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: 4))
  graph.layoutIfNeeded()
  return graph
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
        Text(repeatElement("line", count: 20).joined(separator: "\n"))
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
      Text("no")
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
