import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Work {
  var style = SpinnerStyle.automatic
}

private let styles: [SpinnerStyle] = [.automatic, .braille, .dots, .orbit, .starburst]

private let size = TerminalSize(columns: 24, rows: 2)

@MainActor
private func spinner(_ style: @escaping @MainActor () -> SpinnerStyle) -> ViewGraph {
  ViewGraph(root: { Spinner("Syncing").spinnerStyle(style()) }, size: size)
}

/// The rows `graph` draws after its clock reaches `milliseconds`.
@MainActor
private func drawn(_ graph: ViewGraph, at milliseconds: Int) -> String {
  _ = graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
  return drawnText(of: graph, columns: size.columns, rows: size.rows)
}

@MainActor
@Suite
struct `Spinner styles` {
  @Test
  func `a style reaches every spinner under it and the nearest one wins`() {
    let view = VStack {
      VStack {
        Spinner("a")
        Spinner("b").spinnerStyle(.automatic)
      }
      .spinnerStyle(.orbit)
      Spinner("c")
    }
    .spinnerStyle(.dots)

    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    let looks = graph.diagnostics.nodes.compactMap(\.viewDescription)
      .filter { $0.role == "spinner" }
      .map { $0.props["style"] }

    #expect(looks == [.name("orbit"), nil, .name("dots")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is braille`() throws
  {
    let looks = styles.map { style in drawn(spinner { style }, at: 0) }
    let sent = try styles.map { style in
      try describedRoot(Spinner().spinnerStyle(style)).viewDescription?.props["style"]
    }

    #expect(
      sent
        == [nil, .name("braille"), .name("dots"), .name("orbit"), .name("starburst")])
    #expect(looks[0] == looks[1])
    #expect(Set(looks).count == 4)
  }

  @Test
  func `a change of style draws the new set at the same instant, without starting over`()
  {
    let work = Work()
    let graph = spinner { work.style }
    _ = drawn(graph, at: 640)

    for style in styles.reversed() {
      work.style = style
      graph.update()

      let fresh = spinner { style }
      #expect(drawn(graph, at: 640) == drawn(fresh, at: 640))
      #expect(graph.nextTick == fresh.nextTick)
    }
  }
}
