import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Work {
  var style = ShimmerStyle.automatic
}

private let styles: [ShimmerStyle] = [.automatic, .classic, .kitt]

private let size = TerminalSize(columns: 20, rows: 1)

@MainActor
private func shimmer(_ style: @escaping @MainActor () -> ShimmerStyle) -> ViewGraph {
  ViewGraph(root: { Shimmer("Thinking...").shimmerStyle(style()) }, size: size)
}

/// The cells `graph` draws after its clock reaches `milliseconds`, whose styles say where
/// the band stands.
@MainActor
private func cells(_ graph: ViewGraph, at milliseconds: Int) -> [Cell] {
  _ = graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(
        into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.columns).map { buffer[0, $0] }
}

@MainActor
@Suite
struct `Shimmer styles` {
  @Test
  func `a style reaches every shimmer under it and the nearest one wins`() {
    let view = VStack {
      VStack {
        Shimmer("a")
        Shimmer("b").shimmerStyle(.automatic)
      }
      .shimmerStyle(.classic)
      Shimmer("c")
    }
    .shimmerStyle(.kitt)

    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    let looks = graph.diagnostics.nodes.compactMap(\.viewDescription)
      .filter { $0.role == "shimmer" }
      .map { $0.props["mode"] }

    #expect(looks == [.name("classic"), nil, .name("kitt")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is classic`() throws
  {
    // Past the first pass, where the kitt band is on its way back.
    let looks = styles.map { style in cells(shimmer { style }, at: 3_200) }
    let sent = try styles.map { style in
      try describedRoot(Shimmer("a").shimmerStyle(style)).viewDescription?.props["mode"]
    }

    #expect(sent == [nil, .name("classic"), .name("kitt")])
    #expect(looks[0] == looks[1])
    #expect(looks[2] != looks[1])
  }

  @Test
  func `a change of style moves the band from the same instant, without starting over`() {
    let work = Work()
    let graph = shimmer { work.style }
    _ = cells(graph, at: 3_200)

    for style in styles.reversed() {
      work.style = style
      graph.update()

      #expect(cells(graph, at: 3_200) == cells(shimmer { style }, at: 3_200))
    }
  }
}
