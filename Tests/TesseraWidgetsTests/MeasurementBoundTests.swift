import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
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

/// The length of the text that grows beside a clean one, and the letter that one starts with.
@MainActor
private final class GrowthModel {
  var cells = 1
  var letter = "a"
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
    // Measured with no bound on what a node keeps; a node here is asked 78 sizes.
    let graph = ViewGraph(
      root: { nestedCell(8, "") }, size: TerminalSize(columns: 40, rows: 30))

    graph.layoutIfNeeded()

    #expect(graph.statistics.measurements == 5_257)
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

/// A wrapping text that counts the times it is asked for its size.
private struct CountedText: Equatable, LeafView {
  final class Count {
    var asked = 0
  }

  let content: String
  let count: Count

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.content == rhs.content
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    count.asked += 1
    return TextRows(content)
      .sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    TextRows(content).render(in: &region, state: &state, environment: environment)
  }
}

/// Places its second view after the width its first would take unbounded, and the first
/// two columns wide, which it asks for last.
private struct AfterUnboundedWidth: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: 10, rows: 2)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let unbounded = subviews[0].sizeThatFits(.unspecified).columns
    let narrow = ProposedSize(width: 2, height: nil)
    _ = subviews[0].sizeThatFits(narrow)
    subviews[0].place(at: bounds.origin, proposal: narrow)
    subviews[1]
      .place(
        at: TerminalPosition(
          column: bounds.origin.column + unbounded, row: bounds.origin.row),
        proposal: .unspecified)
  }
}

private enum ColumnKey: LayoutValueKey {
  static let defaultValue = 0
}

/// One cell, which tells the layout around it the column to put it in.
private struct ColumnMark: Equatable, LeafView, _LayoutValueProvider {
  let column: Int

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(ColumnKey.self) ? column : nil
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {}
}

/// Puts each view in the column it names.
private struct InNamedColumns: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: 10, rows: 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + subview[ColumnKey.self], row: bounds.origin.row),
        proposal: ProposedSize(width: size.columns, height: size.rows))
    }
  }
}

/// What a changed leaf costs the layout: nothing when it keeps its size.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A change that keeps its size` {
  private func frames(of graph: ViewGraph) -> [Rect] {
    graph.diagnostics.nodes.map(\.frame)
  }

  @Test
  func `measures and places nothing, and is drawn`() {
    let model = GrowthModel()
    let graph = ViewGraph(
      root: {
        HStack(spacing: 1) {
          TextRows(model.letter)
          TextRows("beside")
        }
      },
      size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()
    let before = frames(of: graph)

    model.letter = "b"
    graph.update()

    #expect(graph.needsLayout)
    #expect(graph.needsRender)
    #expect(graph.diagnostics.nodes.allSatisfy { !$0.needsLayout })
    graph.layoutIfNeeded()
    #expect(graph.statistics.measurements == 0)
    #expect(graph.statistics.placements == 0)
    #expect(!graph.needsLayout)
    #expect(frames(of: graph) == before)
  }

  @Test
  func `is told from one that does not, which moves what is beside it`() {
    let model = GrowthModel()
    let graph = ViewGraph(
      root: {
        HStack(spacing: 1) {
          TextRows(model.letter)
          TextRows("beside")
        }
      },
      size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()

    model.letter = "bcd"
    graph.update()
    graph.layoutIfNeeded()

    #expect(frames(of: graph).contains(Rect(column: 4, row: 0, columns: 6, rows: 1)))
  }

  @Test
  func `is asked a bounded number of sizes beside a view that grew many times`() {
    let model = GrowthModel()
    let count = CountedText.Count()
    let words = String(repeating: " clean text that wraps to its width", count: 40)
    let graph = ViewGraph(
      root: {
        HStack(spacing: 0) {
          TextRows(String(repeating: "x", count: model.cells))
          CountedText(content: model.letter + words, count: count)
        }
      },
      size: TerminalSize(columns: 1_000, rows: 24))
    graph.layoutIfNeeded()
    for _ in 0..<60 {
      model.cells += 1
      graph.update()
      graph.layoutIfNeeded()
    }
    count.asked = 0

    model.letter = "b"
    graph.update()
    graph.layoutIfNeeded()

    #expect(count.asked <= 16)
  }

  @Test
  func `measures and places nothing for a text changed in a page of rows`() {
    let model = GrowthModel()
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<3, id: \.self) { row in
            HStack(spacing: 1) {
              Text("service-\(row)")
              Text("restarts \(row == 1 ? model.letter : "0")")
              Text("cpu \(row * 7)%")
              Text("the quick brown fox jumps over the lazy dog")
            }
          }
        }
      },
      size: TerminalSize(columns: 200, rows: 50))
    graph.layoutIfNeeded()

    model.letter = "b"
    graph.update()

    #expect(graph.needsRender)
    graph.layoutIfNeeded()
    #expect(graph.statistics.measurements == 0)
    #expect(graph.statistics.placements == 0)
  }

  @Test
  func `measures and places nothing for a button's label changed in a page of rows`() {
    let model = GrowthModel()
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<3, id: \.self) { row in
            HStack(spacing: 1) {
              Button("Restart service-\(row) \(row == 1 ? model.letter : "0")")
              Button("Show the log of service-\(row)")
              Text("exit 0")
            }
          }
        }
      },
      size: TerminalSize(columns: 200, rows: 50))
    graph.layoutIfNeeded()

    model.letter = "b"
    graph.update()

    #expect(graph.needsRender)
    graph.layoutIfNeeded()
    #expect(graph.statistics.measurements == 0)
    #expect(graph.statistics.placements == 0)
  }

  @Test
  func `is laid out when it keeps its last size and not an earlier one`() {
    let model = GrowthModel()
    model.letter = "abc"
    let graph = ViewGraph(
      root: {
        AfterUnboundedWidth {
          TextRows(model.letter)
          TextRows("x")
        }
      },
      size: TerminalSize(columns: 10, rows: 2))
    graph.layoutIfNeeded()

    // Two columns wide both texts take two rows; unbounded the second is a column wider.
    model.letter = "abcd"
    graph.update()
    graph.layoutIfNeeded()

    #expect(frames(of: graph).contains(Rect(column: 4, row: 0, columns: 1, rows: 1)))
  }

  @Test
  func `is laid out when its layout value changes and its size does not`() {
    let model = GrowthModel()
    let graph = ViewGraph(
      root: {
        InNamedColumns {
          ColumnMark(column: model.cells)
        }
      },
      size: TerminalSize(columns: 10, rows: 1))
    graph.layoutIfNeeded()

    model.cells = 5
    graph.update()
    graph.layoutIfNeeded()

    #expect(frames(of: graph).contains(Rect(column: 5, row: 0, columns: 1, rows: 1)))
  }
}
