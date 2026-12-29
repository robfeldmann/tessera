import CustomDump
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTestSupport
import Testing

@testable import TesseraCore

// MARK: Fixtures

/// What ``Asker`` was told of each text it asked for, in order.
private final class Answers {
  var values: [Bool] = []
}

/// A view that asks for a copy on every event it takes: a key asks for its character, `2`
/// for two texts, `0` for an empty one, and `i` for one it then ignores. Anything else asks
/// for the name of the event.
private struct Asker: DescribedView {
  var answers = Answers()

  var focusEvent: DescribedEvent? {
    DescribedEvent(name: "arrived")
  }

  var isFocusable: Bool {
    true
  }

  var pointerInterest: PointerInterest {
    [.presses, .motion, .wheel]
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "asker")
  }

  var body: some View {
    TextRows("asker")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    switch input {
    case .key(let key):
      guard case .character(let character) = key.code else {
        return nil
      }
      return DescribedEvent(name: "key", value: .string(String(character)))
    case .paste:
      return DescribedEvent(name: "paste")
    default:
      return nil
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press: DescribedEvent(name: "press")
    case .drag: DescribedEvent(name: "drag")
    case .release: DescribedEvent(name: "release")
    default: DescribedEvent(name: "passing")
    }
  }

  func receive(_ event: DescribedEvent, asking host: inout HostRequests)
    -> EventDisposition
  {
    switch event.value {
    case .string("2"):
      answers.values += [host.copy("first"), host.copy("second")]
    case .string("0"):
      answers.values.append(host.copy(""))
    case .string("i"):
      answers.values.append(host.copy("ignored"))
      return .ignored
    case .string(let text):
      answers.values.append(host.copy(text))
    default:
      answers.values.append(host.copy(event.name))
    }
    return .handled
  }
}

/// A view with a state of its own that counts the keys it takes and copies the count.
private struct Counter: StatefulView {
  var viewState = 0

  var isFocusable: Bool {
    true
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "counter")
  }

  var body: some View {
    TextRows("\(viewState)")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    DescribedEvent(name: "count")
  }

  func receive(_ event: DescribedEvent, state: inout Int, asking host: inout HostRequests)
    -> EventDisposition
  {
    state += 1
    host.copy("\(state)")
    return .handled
  }
}

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

private func mouse(_ kind: MouseEventKind) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: 1, row: 0)))
}

private let size = TerminalSize(columns: 8, rows: 1)

/// A drawn graph whose host takes a text of up to `limit` bytes, or none when that is `nil`.
private func drawnGraph(_ root: some View, limit: Int? = 100) -> ViewGraph {
  let graph = ViewGraph(root: { root }, size: size)
  graph.clipboardLimit = limit
  _ = withTestFrame(size: size) { graph.render(into: $0) }
  return graph
}

// MARK: Tests

struct HostRequestsTests {
  @Test
  func `a copy is handed over once, with the node that asked, and not after a redraw`() {
    let graph = drawnGraph(Asker())

    #expect(graph.dispatch(key("a")) == .handled)
    let node = graph.diagnostics.nodes.first { $0.viewDescription?.role == "asker" }
    expectNoDifference(
      graph.takeCopyRequest(),
      node.map { CopyRequest(node: $0.identity, text: "a", isAccepted: true) })
    #expect(graph.takeCopyRequest() == nil)

    graph.update()
    _ = withTestFrame(size: size) { graph.render(into: $0) }
    #expect(graph.takeCopyRequest() == nil)
  }

  @Test
  func `a redraw between the event and the host leaves the copy to be taken`() {
    let graph = drawnGraph(Asker())

    _ = graph.dispatch(key("a"))
    graph.update()
    _ = withTestFrame(size: size) { graph.render(into: $0) }

    #expect(graph.takeCopyRequest()?.text == "a")
  }

  @Test
  func `the last of two copies wins, an empty one asks for nothing`() {
    let graph = drawnGraph(Asker())

    _ = graph.dispatch(key("2"))
    #expect(graph.takeCopyRequest()?.text == "second")
    _ = graph.dispatch(key("0"))
    #expect(graph.takeCopyRequest() == nil)
  }

  @Test
  func `a copy belongs to its event: the next event forgets one the host left`() {
    let graph = drawnGraph(Asker())

    _ = graph.dispatch(key("a"))
    _ = graph.dispatch(key("0"))

    #expect(graph.takeCopyRequest() == nil)
  }

  @Test
  func `an event the view ignores copies nothing`() {
    let graph = drawnGraph(Asker())

    #expect(graph.dispatch(key("i")) == .ignored)
    #expect(graph.takeCopyRequest() == nil)
  }

  @Test
  func `a key, a press, a drag and a release copy, and nothing the user only passes by`()
  {
    let answers = Answers()
    let graph = drawnGraph(Asker(answers: answers))
    #expect(graph.takeCopyRequest() == nil, "focus arrived at the view")
    expectNoDifference(answers.values, [false], "focus arrived at the view")
    answers.values = []

    let events: [InputEvent] = [
      mouse(.press(.left)), mouse(.drag(.left)), mouse(.release(.left)),
      mouse(.move), mouse(.scroll(.down)), .paste("pasted"),
    ]
    let copies = events.map { event in
      _ = graph.dispatch(event)
      return graph.takeCopyRequest()?.text
    }

    expectNoDifference(copies, ["press", "drag", "release", nil, nil, nil])
    expectNoDifference(answers.values, [true, true, true, false, false, false])
  }

  @Test
  func `a view is told whether the host takes its text, counted in bytes`() {
    let answers = Answers()
    let graph = drawnGraph(Asker(answers: answers), limit: 2)
    answers.values = []

    for character in ["a", "é", "€", "0"] as [Character] {
      _ = graph.dispatch(key(character))
    }

    expectNoDifference(answers.values, [true, true, false, false])
  }

  @Test
  func `a graph no host has told accepts nothing, and hands over what it refused`() {
    let answers = Answers()
    let graph = ViewGraph(root: { Asker(answers: answers) }, size: size)
    _ = withTestFrame(size: size) { graph.render(into: $0) }
    answers.values = []

    _ = graph.dispatch(key("a"))

    expectNoDifference(answers.values, [false])
    expectNoDifference(graph.takeCopyRequest()?.isAccepted, false)
  }

  @Test
  func `a refused copy leaves an accepted one of the same event standing`() {
    let answers = Answers()
    let graph = drawnGraph(Asker(answers: answers), limit: 5)
    answers.values = []

    _ = graph.dispatch(key("2"))

    expectNoDifference(answers.values, [true, false])
    expectNoDifference(graph.takeCopyRequest()?.text, "first")
  }

  @Test
  func `an event the host sends to the view itself is accepted as a key is`() throws {
    let answers = Answers()
    let graph = drawnGraph(Asker(answers: answers))
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "asker" })
    answers.values = []

    _ = try graph.deliver(DescribedEvent(name: "sent"), to: node.identity)

    expectNoDifference(answers.values, [true])
    expectNoDifference(graph.takeCopyRequest()?.text, "sent")
  }

  @Test
  func `a view with a state of its own asks with the state the event left`() {
    let graph = drawnGraph(Counter())

    _ = graph.dispatch(key("a"))
    _ = graph.dispatch(key("a"))

    #expect(graph.takeCopyRequest()?.text == "2")
  }
}
