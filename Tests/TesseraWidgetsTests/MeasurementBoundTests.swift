import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraWidgets

/// Stacks nested `depth` deep, a row of a nested cell, a text, and a nested cell at each
/// odd depth and a column of a nested cell over a text at each even one, every text its own,
/// so the innermost nodes are asked more sizes in one pass than a node keeps.
@MainActor
private func nestedCell(_ depth: Int, _ tag: String) -> AnyView {
  guard depth > 0 else {
    return AnyView(TextRows("leaf \(tag) words wrap here"))
  }
  if depth % 2 == 1 {
    return AnyView(
      HStack(spacing: 1) {
        nestedCell(depth - 1, tag + "a")
        TextRows("side \(tag) text")
        nestedCell(depth - 1, tag + "b")
      })
  }
  return AnyView(
    VStack(spacing: 0) {
      nestedCell(depth - 1, tag + "c")
      TextRows("row \(tag)")
    })
}

/// The length of the text that grows beside a clean one.
@MainActor
private final class GrowthModel {
  var cells = 1
}

@MainActor
private func keptMeasurementCounts(in graph: ViewGraph) -> [Int] {
  graph.diagnostics.nodes.compactMap { graph.keptMeasurementCount(at: $0.identity) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A node keeps its measurements within a bound` {
  @Test
  func `a pass that asks one node more sizes than the bound measures each size once`() {
    // Measured with no bound on what a node keeps; a node here is asked 76 sizes.
    let graph = ViewGraph(
      root: { nestedCell(8, "") }, size: TerminalSize(columns: 40, rows: 30))

    graph.layoutIfNeeded()

    #expect(graph.statistics.measurements == 5_330)
  }

  @Test
  func `a clean node beside a sibling that grows keeps a bounded number of measurements`()
  {
    let model = GrowthModel()
    // Longer than the row, so it is measured at the width each pass leaves it.
    let words = String(repeating: "a clean text that wraps to its width ", count: 40)
    let graph = ViewGraph(
      root: {
        HStack(spacing: 0) {
          TextRows(String(repeating: "x", count: model.cells))
          TextRows(words)
        }
      },
      size: TerminalSize(columns: 1_000, rows: 24))
    graph.layoutIfNeeded()
    let onePass = keptMeasurementCounts(in: graph).max() ?? 0
    var most = 0

    for _ in 0..<500 {
      model.cells += 1
      graph.update()
      graph.layoutIfNeeded()
      most = max(most, keptMeasurementCounts(in: graph).max() ?? 0)
    }

    #expect(most >= 64)
    #expect(most <= 64 + onePass)
  }
}
