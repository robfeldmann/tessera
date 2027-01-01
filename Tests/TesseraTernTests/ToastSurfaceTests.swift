import CustomDump
import TernCore
import TernWire
import Tessera
import TesseraCore
import TesseraTern
import Testing

import struct TesseraWidgets.Button
@_spi(Kinds) import struct TesseraWidgets.Input
@_spi(Kinds) import struct TesseraWidgets.Toast
import class TesseraWidgets.ToastTime

private struct Mark: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "mark")
  }

  var body: some View {
    EmptyView()
  }
}

/// A page with a toast, then a field between two marks, and a row above them once `hasRow`.
private final class ToastPage {
  var hasRow = false
  let time = ToastTime()

  @ViewBuilder var body: some View {
    VStack(spacing: 0) {
      if hasRow {
        Mark()
      }
      Mark()
      Toast("Saved", life: .lasting(.milliseconds(500)), time: time)
      Input()
      Mark()
    }
  }
}

/// A page with a toast that has a button, and a row above it once `hasRow`.
private final class UndoPage {
  var hasRow = false
  let time = ToastTime()
  var undone = 0
  var isShown = true
  var life = Toast.Life.standard

  @ViewBuilder var body: some View {
    VStack(spacing: 0) {
      if hasRow {
        Mark()
      }
      if isShown {
        Toast(
          "Saved", life: life, button: Button("Undo") {}, time: time
        ) { [self] reason in
          undone += reason == .action ? 1 : 0
          isShown = false
        }
      }
    }
  }
}

@MainActor
private func describedGraph<Root: View>(
  @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: 10))
  var environment = EnvironmentValues()
  environment.surfaceKind = .described
  graph.setEnvironment(environment)
  graph.update()
  return graph
}

/// The wire ids of the nodes under the page's column.
private func ids(_ view: SurfaceView) -> [String] {
  view.regions.main?.children.map(\.id) ?? []
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ToastSurfaceTests {
  @Test
  func `a view that gave its place to a toast's id keeps its id when the toast goes`() {
    let time = ToastTime()
    let graph = describedGraph {
      VStack(spacing: 0) {
        ForEach([1], id: \.self) { _ in
          Toast("Saved", life: .lasting(.milliseconds(500)), time: time)
        }
        Mark()
      }
    }
    let renderer = SurfaceRenderer(columns: 20)
    expectNoDifference(ids(renderer.frame(of: graph)), ["main.1", "main.1#1"])

    graph.advance(to: .milliseconds(500))
    graph.update()

    expectNoDifference(ids(renderer.frame(of: graph)), ["main.1#1"])
  }

  @Test
  func `a toast whose time is up is left out and the views after it keep their ids`() {
    let page = ToastPage()
    let graph = describedGraph { page.body }
    let renderer = SurfaceRenderer(columns: 20)
    let first = renderer.frame(of: graph)
    #expect(graph.nextTick == .milliseconds(500))

    graph.advance(to: .milliseconds(499))
    graph.update()
    expectNoDifference(ids(renderer.frame(of: graph)), ids(first))
    graph.advance(to: .milliseconds(500))
    let due = renderer.frame(of: graph)
    page.hasRow = true
    graph.update()
    let inserted = renderer.frame(of: graph)

    expectNoDifference(ids(first), ["main.0", "main.1", "main.2", "main.3"])
    expectNoDifference(ids(due), ["main.0", "main.2", "main.3"])
    expectNoDifference(ids(inserted), ["main.0", "main.1", "main.3", "main.4"])
    expectNoDifference(
      due.regions.main?.children.map(\.kind.rawValue), ["mark", "input", "mark"])
    #expect(due.identities["main.2"] == first.identities["main.2"])
    #expect(graph.nextTick == nil)
  }

  @Test
  func `the act of a toast ends the toast for its button`() throws {
    let page = UndoPage()
    let graph = describedGraph { page.body }
    let renderer = SurfaceRenderer(columns: 20)
    let first = renderer.frame(of: graph)
    let toast = try #require(first.identities["main.0"])

    // As the terminal's event for a press on the button it draws.
    let press = DescribedEvent(
      wire: .action(ActionEvent(surface: "s1", id: "main.0", act: "act")))

    graph.advance(to: .milliseconds(500))
    let pressed = try graph.deliver(press, to: toast)
    graph.update()
    let gone = renderer.frame(of: graph)
    page.hasRow = true
    graph.update()
    let inserted = renderer.frame(of: graph)

    #expect(pressed == .handled)
    #expect(page.undone == 1)
    expectNoDifference(ids(gone), [])
    expectNoDifference(inserted.regions.main?.children.map(\.kind.rawValue), ["mark"])
  }

  @Test(arguments: [(nil, 6_000), (3_000, 3_000), (9_000, 6_000)] as [(Int?, Int)])
  func `a toast with a button stays 6 s unless its time limit is shorter`(
    limit: Int?, milliseconds: Int
  ) {
    let page = UndoPage()
    page.life = limit.map { .lasting(.milliseconds($0)) } ?? .standard
    let graph = describedGraph { page.body }
    let renderer = SurfaceRenderer(columns: 20)
    _ = renderer.frame(of: graph)

    graph.advance(to: .milliseconds(milliseconds - 1))
    let before = renderer.frame(of: graph)
    graph.advance(to: .milliseconds(milliseconds))
    let after = renderer.frame(of: graph)

    expectNoDifference(before.regions.main?.children.map(\.kind.rawValue), ["toast"])
    expectNoDifference(after.regions.main?.children.map(\.kind.rawValue), [])
  }
}
