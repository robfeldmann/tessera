import InlineSnapshotTesting
import SnapshotTesting
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

/// The styles of the first row of `graph` after its clock reaches `instant`.
@MainActor
private func styles(of graph: ViewGraph, at instant: Duration, count: Int) -> [Style] {
  _ = graph.advance(to: instant)
  graph.layoutIfNeeded()
  var buffer = Buffer(size: TerminalSize(columns: 40, rows: 1))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<count).map { buffer.cell(row: 0, column: $0)?.style ?? Style() }
}

/// The band over `text` at each instant, a letter to a cell: `#` high, `+` middle, `.`
/// low, as the first frame draws every cell.
@MainActor
private func bands(
  over text: String, mode: ShimmerMode = .classic, instants: [Int]
) -> String {
  let graph = ViewGraph(
    root: { VStack(alignment: .leading, spacing: 0) { Shimmer(text).mode(mode) } },
    size: TerminalSize(columns: 40, rows: 1))
  let low = styles(of: graph, at: .zero, count: text.count)[0]
  return instants.map { milliseconds in
    let cells = styles(of: graph, at: .milliseconds(milliseconds), count: text.count)
    let drawn = cells.map { style -> Character in
      style.attributes.contains(.bold) ? "#" : style == low ? "." : "+"
    }
    return "\(milliseconds) \(String(drawn))"
  }
  .joined(separator: "\n")
}

@MainActor
@Suite
struct `Shimmer's band` {
  @Test
  func `starts before the text and ends past it in 25 frames`() {
    let drawn = bands(
      over: "Thinking...", instants: Array(stride(from: 0, through: 2_000, by: 80)))
    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      0 ...........
      80 ...........
      160 +..........
      240 ++.........
      320 #++........
      400 #++........
      480 ##++.......
      560 ###++......
      640 ####++.....
      720 ####++.....
      800 +####++....
      880 ++####++...
      960 .++####++..
      1040 .++####++..
      1120 ..++####++.
      1200 ...++####++
      1280 ....++####+
      1360 ....++####+
      1440 .....++####
      1520 ......++###
      1600 .......++##
      1680 .......++##
      1760 ........++#
      1840 .........++
      1920 ..........+
      2000 ...........
      """
    }
  }

  @Test
  func `goes back the way it came in kitt mode`() {
    let drawn = bands(
      over: "Thinking...", mode: .kitt,
      instants: Array(stride(from: 1_920, through: 4_000, by: 80)))
    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      1920 ..........+
      2000 ...........
      2080 ..........+
      2160 .........++
      2240 ........++#
      2320 .......++##
      2400 .......++##
      2480 ......++###
      2560 .....++####
      2640 ....++####+
      2720 ....++####+
      2800 ...++####++
      2880 ..++####++.
      2960 .++####++..
      3040 .++####++..
      3120 ++####++...
      3200 +####++....
      3280 ####++.....
      3360 ####++.....
      3440 ###++......
      3520 ##++.......
      3600 #++........
      3680 #++........
      3760 ++.........
      3840 +..........
      3920 ...........
      4000 ...........
      """
    }
  }
}

@MainActor
@Suite
struct `Shimmer's clock` {
  @Test
  func `lights two texts of one width together wherever they stand`() {
    let graph = ViewGraph(
      root: {
        HStack(alignment: .top, spacing: 1) {
          Shimmer("Thinking...")
          Shimmer("Thinking...")
        }
      },
      size: TerminalSize(columns: 40, rows: 1))
    let cells = styles(of: graph, at: .milliseconds(960), count: 23)

    #expect(Array(cells[0..<11]) == Array(cells[12..<23]))
    #expect(cells[1] != cells[0])
  }

  @Test
  func `moves its band without evaluating, measuring, or placing`() {
    let graph = ViewGraph(
      root: { Shimmer("Thinking...") }, size: TerminalSize(columns: 40, rows: 1))
    var frames = [styles(of: graph, at: .zero, count: 11)]
    var work = 0
    for milliseconds in [480, 960, 1_280] {
      frames.append(styles(of: graph, at: .milliseconds(milliseconds), count: 11))
      let statistics = graph.statistics
      work += statistics.bodyEvaluations + statistics.measurements + statistics.placements
    }

    #expect(work == 0)
    #expect(zip(frames, frames.dropFirst()).allSatisfy { $0 != $1 })
  }

  @Test
  func `lights only the cells its text wrote, not what a short row leaves showing`() {
    let fill = String(repeating: "x", count: 18)
    let size = TerminalSize(columns: 18, rows: 2)
    let graph = ViewGraph(
      root: {
        ZStack(alignment: .topLeading) {
          TesseraCore.Text("\(fill)\n\(fill)")
          Shimmer("Compacting history\nab")
        }
      },
      size: size)
    var lit: Set<Int> = []
    var showing: [Style] = []
    for milliseconds in stride(from: 0, through: 2_000, by: 80) {
      _ = graph.advance(to: .milliseconds(milliseconds))
      graph.layoutIfNeeded()
      var buffer = Buffer(size: size)
      var cursorPosition: TerminalPosition?
      withUnsafeMutablePointer(to: &buffer) { bufferStorage in
        withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
          graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
        }
      }
      lit.formUnion((0..<18).filter { buffer[0, $0].style.attributes.contains(.bold) })
      showing += (2..<18).map { buffer[1, $0].style }
    }

    #expect(lit.count == 18)
    #expect(showing.allSatisfy { $0 == Style() })
  }

  @Test
  func `asks to be drawn again at each frame while it has text`() {
    let graph = ViewGraph(
      root: { Shimmer("Thinking...") }, size: TerminalSize(columns: 40, rows: 1))
    graph.layoutIfNeeded()

    #expect(graph.nextTick == .milliseconds(80))
  }

  @Test
  func `asks for no instant without text or where motion is reduced`() {
    let size = TerminalSize(columns: 40, rows: 1)
    let empty = ViewGraph(root: { Shimmer("") }, size: size)
    empty.layoutIfNeeded()
    let still = ViewGraph(
      root: { Shimmer("Thinking...").environment(\.reducesMotion, true) }, size: size)
    still.layoutIfNeeded()

    #expect(empty.nextTick == nil)
    #expect(still.nextTick == nil)
  }

  @Test
  func `asks for no instant on a described surface`() {
    let graph = ViewGraph(
      root: { Shimmer("Thinking...") }, size: TerminalSize(columns: 40, rows: 1))
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.nextTick == nil)
  }

  @Test
  func `draws nothing in no columns`() {
    let graph = ViewGraph(
      root: { Shimmer("Thinking...").frame(width: 0) },
      size: TerminalSize(columns: 10, rows: 1))
    _ = graph.advance(to: .milliseconds(960))

    #expect(drawnText(of: graph, columns: 10, rows: 1).isEmpty)
  }
}

@MainActor
@Suite
struct `Shimmer in the wireframes of its page` {
  @Test
  func `stands still in the text's own colours where motion is reduced`() async throws {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/shimmer.md", "still-40"),
      VStack(alignment: .leading, spacing: 0) {
        Shimmer("Thinking...")
        Shimmer("Building the preview...")
        Shimmer([span("Compacting ", .strong), span("history", .muted)])
        Shimmer("Applying patch...")
      }
      .environment(\.reducesMotion, true))
  }
}
