import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// What the program holds, and what its timelines were evaluated with.
private final class Page {
  var attempt = 0
  var isShown = true
  var schedule = TickRequirement.every(.milliseconds(100))
  /// Each evaluation since the last ``takeLog()``: its name, then the time and the time the
  /// view appeared, in milliseconds.
  private var log: [String] = []

  func note(_ name: String, _ context: TimelineContext) {
    log.append("\(name) \(milliseconds(context.now)) \(milliseconds(context.appeared))")
  }

  func takeLog() -> [String] {
    defer { log = [] }
    return log
  }
}

private func milliseconds(_ time: Duration) -> Int {
  Int(time / .milliseconds(1))
}

/// A timeline that notes each evaluation and draws the time it was given.
private func timeline(
  _ name: String, _ schedule: TickRequirement, on page: Page
) -> TimelineView<TextRows> {
  TimelineView(schedule) { context in
    page.note(name, context)
    return TextRows("\(name) \(milliseconds(context.now))")
  }
}

/// A view that keeps the time it first saw, and draws it beside the time it is given.
private struct Since: StatefulView {
  let now: Duration
  var viewState: Duration?

  var viewDescription: ViewDescription {
    ViewDescription(role: "since")
  }

  var body: some View {
    TextRows("since \(milliseconds(viewState ?? .zero)) at \(milliseconds(now))")
  }

  func reconcile(
    _ state: inout Duration?, isFocused: Bool, in environment: EnvironmentValues
  ) {
    state = state ?? now
  }
}

/// A view that puts its content in a slot under a timeline.
private struct Framed: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "framed")
  }

  var body: some View {
    TimelineView(.none) { _ in
      Slot(TextRows("a"))
    }
  }
}

/// A view that opens a layer from inside a timeline.
private struct Popup: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "popup")
  }

  var body: some View {
    TimelineView(.none) { _ in
      TextRows("page").layer(
        isOpen: true, policy: .exclusive, placement: .screen(.bottom),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { TextRows("up") })
    }
  }
}

/// Two views that no one view of the described tree holds.
private struct Pair: View {
  var body: some View {
    TextRows("a")
    TextRows("b")
  }
}

/// The identities of `nodes` and of every node below them.
private func identities(_ nodes: [DescribedNode]) -> [NodeIdentity] {
  nodes.flatMap { [$0.identity] + identities($0.children) }
}

private let size = TerminalSize(columns: 20, rows: 3)

/// Renders the graph and answers its rows without their trailing blanks.
@discardableResult
private func draw(_ graph: ViewGraph, _ size: TerminalSize = size) -> [String] {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    var line = ""
    for column in 0..<size.columns {
      if case .grapheme(let grapheme) = buffer[row, column].content {
        line += grapheme
      } else {
        line += " "
      }
    }
    while line.hasSuffix(" ") {
      line.removeLast()
    }
    return line
  }
}

private func drawnGraph<Content: View>(
  @ViewBuilder _ content: @escaping () -> Content
) -> ViewGraph {
  let graph = ViewGraph(root: content, size: size)
  draw(graph)
  return graph
}

/// The roles of the described tree, a cells node being `cells`.
private func outline(_ nodes: [DescribedNode]) -> [String] {
  nodes.flatMap { node in
    [node.viewDescription?.role ?? "cells"]
      + outline(node.children).map { "  " + $0 }
  }
}

@Suite
struct TimelineViewTests {
  @Test
  func `the content is evaluated at each beat of its schedule and at no other tick`() {
    let page = Page()
    var rootEvaluations = 0
    let graph = drawnGraph {
      rootEvaluations += 1
      return VStack {
        timeline("fast", .every(.milliseconds(100)), on: page)
        timeline("slow", .every(.milliseconds(250)), on: page)
      }
    }
    #expect(page.takeLog() == ["fast 0 0", "slow 0 0"])

    var beats: [[String]] = []
    while let tick = graph.nextTick, tick <= .milliseconds(500) {
      #expect(graph.advance(to: tick))
      draw(graph)
      beats.append(page.takeLog())
    }

    #expect(
      beats == [
        ["fast 100 0"],
        ["fast 200 0"],
        ["slow 250 0"],
        ["fast 300 0"],
        ["fast 400 0"],
        ["fast 500 0", "slow 500 0"],
      ])
    #expect(draw(graph) == ["fast 500", "slow 500", ""])
    #expect(rootEvaluations == 1)
  }

  @Test
  func `a schedule of none asks for no tick, and an update gives the time`() {
    let page = Page()
    let graph = drawnGraph { timeline("a", .none, on: page) }
    _ = page.takeLog()

    #expect(graph.nextTick == nil)
    #expect(!graph.advance(to: .seconds(1)))
    #expect(page.takeLog().isEmpty)

    graph.update()
    #expect(page.takeLog() == ["a 1000 0"])
  }

  @Test
  func `the schedule is the one of the last evaluation`() {
    let page = Page()
    let graph = drawnGraph { timeline("a", page.schedule, on: page) }
    #expect(graph.nextTick == .milliseconds(100))

    page.schedule = .every(.milliseconds(300))
    graph.update()
    #expect(graph.nextTick == .milliseconds(300))

    page.schedule = .none
    graph.update()
    #expect(graph.nextTick == nil)

    page.schedule = .at(.seconds(2))
    graph.update()
    #expect(graph.nextTick == .seconds(2))
  }

  @Test
  func `beats end at the time given, for a view that appears later too`() {
    let page = Page()
    page.schedule = .every(.milliseconds(100), until: .milliseconds(200))
    let graph = drawnGraph {
      VStack {
        timeline("a", page.schedule, on: page)
        if !page.isShown {
          timeline("late", page.schedule, on: page)
        }
      }
    }
    graph.advance(to: .milliseconds(100))
    draw(graph)
    graph.advance(to: .milliseconds(200))
    draw(graph)
    #expect(page.takeLog() == ["a 0 0", "a 100 0", "a 200 0"])
    #expect(graph.nextTick == nil)
    #expect(!graph.advance(to: .seconds(1)))

    page.isShown = false
    graph.update()
    draw(graph)
    #expect(page.takeLog() == ["a 1000 0", "late 1000 1000"])
    #expect(graph.nextTick == nil)
  }

  @Test
  func `the time it appeared stays until the view gets a new id`() {
    let page = Page()
    page.isShown = false
    let graph = drawnGraph {
      VStack {
        if page.isShown {
          timeline("a", page.schedule, on: page).id(page.attempt)
        }
      }
    }
    graph.advance(to: .seconds(1))
    page.isShown = true
    graph.update()
    draw(graph)
    #expect(page.takeLog() == ["a 1000 1000"])

    graph.advance(to: .milliseconds(1_100))
    draw(graph)
    graph.update()
    draw(graph)
    #expect(page.takeLog() == ["a 1100 1000", "a 1100 1000"])

    page.attempt = 1
    graph.update()
    draw(graph)
    #expect(page.takeLog() == ["a 1100 1100"])

    graph.advance(to: .milliseconds(1_200))
    draw(graph)
    #expect(page.takeLog() == ["a 1200 1100"])
  }

  @Test
  func `out of sight it asks for nothing, and is up to date when it comes back`() {
    let page = Page()
    let graph = drawnGraph {
      VStack {
        TextRows("above")
        timeline("a", page.schedule, on: page)
      }
    }
    #expect(graph.nextTick == .milliseconds(100))
    _ = page.takeLog()

    let oneRow = TerminalSize(columns: size.columns, rows: 1)
    graph.resize(to: oneRow)
    draw(graph, oneRow)
    _ = page.takeLog()
    #expect(graph.nextTick == nil)
    #expect(!graph.advance(to: .milliseconds(550)))
    #expect(page.takeLog().isEmpty)

    graph.resize(to: size)
    #expect(draw(graph) == ["above", "a 550", ""])
    #expect(page.takeLog() == ["a 550 0"])
    #expect(graph.nextTick == .milliseconds(600))
  }

  @Test
  func `a view in the content keeps its state from beat to beat`() {
    let graph = drawnGraph {
      TimelineView(.every(.milliseconds(100))) { context in
        Since(now: context.now)
      }
    }
    graph.advance(to: .milliseconds(100))
    draw(graph)
    graph.advance(to: .milliseconds(200))

    #expect(draw(graph).first == "since 0 at 200")
  }

  @Test
  func `content that is empty until its instant is evaluated then`() {
    let graph = drawnGraph {
      VStack {
        TextRows("above")
        TimelineView(.at(.seconds(1))) { context in
          if context.now >= .seconds(1) {
            TextRows("late")
          }
        }
      }
    }

    #expect(graph.nextTick == .seconds(1))
    graph.advance(to: .seconds(1))
    #expect(draw(graph) == ["above", "late", ""])
  }

  @Test
  func `a described surface is ticked for it too`() {
    let page = Page()
    let graph = drawnGraph { timeline("a", page.schedule, on: page) }
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()

    #expect(graph.nextTick == .milliseconds(100))
  }

  @Test
  func `the described tree holds its content in its place`() {
    let graph = drawnGraph {
      VStack {
        TimelineView(.none) { _ in
          HStack {
            TextRows("a")
          }
        }
      }
    }
    let plain = drawnGraph {
      VStack {
        HStack {
          TextRows("a")
        }
      }
    }

    #expect(outline(graph.describedNodes()) == outline(plain.describedNodes()))
  }

  @Test
  func `a prop given to it reaches the node its content becomes`() {
    let graph = drawnGraph {
      TimelineView(.none) { _ in
        TextRows("a")
      }
      .tone(.error)
    }

    #expect(graph.describedNodes().first?.nodeProps["tone"] != nil)
  }

  @Test
  func `a key declared on it is recorded at a node of the described tree`() {
    let graph = drawnGraph {
      TimelineView(.none) { _ in
        TextRows("a")
      }
      .keyBinding("q", label: "quit") {}
    }

    let tree = identities(graph.describedNodes())
    let keys = graph.keyDeclarations()

    #expect(keys.count == 1)
    #expect(keys.allSatisfy { tree.contains($0.node) })
  }

  @Test
  func `a key on views inside it stands at the described view around it`() {
    let graph = drawnGraph {
      VStack {
        TimelineView(.none) { _ in
          Pair()
            .keyBinding("q", label: "quit") {}
        }
      }
    }

    let tree = identities(graph.describedNodes())
    let keys = graph.keyDeclarations()

    #expect(keys.count == 1)
    #expect(keys.allSatisfy { tree.contains($0.node) })
  }

  @Test
  func `an event for an undescribed node inside it is not blamed on it`() throws {
    let graph = drawnGraph {
      TimelineView(.none) { _ in
        TextRows("a")
      }
    }
    let inside = try #require(
      graph.diagnostics.nodes.first { $0.viewType.contains("EnvironmentReader") })

    let error = #expect(throws: EventDeliveryError.self) {
      try graph.deliver(DescribedEvent(name: "select"), to: inside.identity)
    }

    #expect(error == .notDescribed(inside.identity, .cells))
  }

  @Test
  func `a slot under it is a slot of the view around it`() {
    let graph = drawnGraph { Framed() }

    #expect(outline(graph.describedNodes()) == ["framed", "  cells"])
  }

  @Test
  func `a layer opened inside it belongs to the view around it`() throws {
    let graph = drawnGraph { Popup() }
    let popup = try #require(graph.describedNodes().first)

    #expect(popup.viewDescription?.role == "popup")
    #expect(graph.dump().contains("layer owner=\(popup.identity) "))
  }
}
