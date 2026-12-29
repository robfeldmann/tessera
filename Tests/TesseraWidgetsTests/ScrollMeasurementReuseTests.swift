import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

/// Counts the measurements of every row that holds it.
private final class MeasureCounter {
  var measures = 0
}

/// A row one line tall as wide as its text, which counts each time it is measured.
private struct CountedRow: Equatable, LeafView {
  let text: String
  let counter: MeasureCounter

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.text == rhs.text && lhs.counter === rhs.counter
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    counter.measures += 1
    return TerminalSize(columns: text.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

/// What a page's app holds: the rows its scroll view shows and what it reads of them.
@MainActor
private final class PageModel {
  let counter = MeasureCounter()
  var rows = 1_000
  var lineLimit: Int? = 1
  var paragraph = "ab cd ef"
}

@MainActor
private final class TreeApp: @MainActor Application {
  var body: some View {
    ScrollView {
      ExampleTree(branches: [(id: "a", leaves: ["a1", "a2"])])
    }
  }

  func apply(_: InputEvent) {}
}

@MainActor
private func countedRows(_ model: PageModel) -> some View {
  let counter = model.counter
  return VStack(alignment: .leading, spacing: 0) {
    ForEach(0..<model.rows, id: \.self) {
      CountedRow(text: "row \($0)", counter: counter)
    }
  }
}

@MainActor
private func scrollPortView(in graph: ViewGraph) throws -> any _ScrollPortView {
  let node = try #require(
    graph.diagnostics.nodes.first {
      $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
    })
  return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
}

@MainActor
private func port(of graph: ViewGraph) throws -> ScrollPort {
  try #require(try scrollPortView(in: graph).port)
}

@MainActor
private func legend(of graph: ViewGraph) -> [String] {
  KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
}

// MARK: - Reuse

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A layout reuses what a clean node measured` {
  @Test
  func `a move of one row over a thousand rows measures no row`() throws {
    let model = PageModel()
    let graph = ViewGraph(
      root: { ScrollView { countedRows(model) } },
      size: TerminalSize(columns: 80, rows: 24))
    graph.layoutIfNeeded()
    model.counter.measures = 0

    _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 1))
    graph.layoutIfNeeded()

    #expect(try port(of: graph).offset == TerminalPosition(column: 0, row: 1))
    #expect(model.counter.measures == 0)
  }

  @Test
  func `a move that changes the legend's entries and no size measures no row`() throws {
    let model = PageModel()
    model.rows = 50
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              countedRows(model)
              Button("Zap") {}.keyboardShortcut("z")
            }
          }
          .frame(height: 5)
          KeyLegend()
        }
      },
      size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()
    let scrolledAway = legend(of: graph)
    model.counter.measures = 0

    _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 50))
    graph.layoutIfNeeded()

    #expect(scrolledAway.contains("zap"))
    #expect(!legend(of: graph).contains("zap"))
    #expect(model.counter.measures == 0)
  }

  @Test
  func `a view that takes focus as the page first lays out measures no row again`() throws
  {
    func firstLayoutMeasures(focusable: Bool) -> (measures: Int, focused: Bool) {
      let model = PageModel()
      let graph = ViewGraph(
        root: {
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              if focusable {
                ExampleTree(branches: [(id: "a", leaves: [])])
              }
              countedRows(model)
            }
          }
        },
        size: TerminalSize(columns: 80, rows: 24))
      graph.layoutIfNeeded()
      return (model.counter.measures, graph.focusedIdentity != nil)
    }

    let unfocused = firstLayoutMeasures(focusable: false)
    let focused = firstLayoutMeasures(focusable: true)

    #expect(!unfocused.focused)
    #expect(focused.focused)
    #expect(focused.measures == unfocused.measures)
  }
}

// MARK: - What a reuse must not keep

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A layout measures again what changed` {
  @Test
  func `a row whose state changed is measured again`() throws {
    let app = TreeApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let closed = try port(of: graph).contentSize

    Step.run(
      app, graph: graph, event: .key(Key(code: .enter)), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(graph.focusedIdentity != nil)
    #expect(closed == TerminalSize(columns: 1, rows: 1))
    #expect(try port(of: graph).contentSize == TerminalSize(columns: 2, rows: 3))
  }

  @Test
  func `an environment change that changes a size measures again`() throws {
    let model = PageModel()
    model.paragraph = "ab cd ef gh"
    let graph = ViewGraph(
      root: {
        ScrollView {
          Text(model.paragraph).lineLimit(model.lineLimit)
        }
        .scrollIndicators(.hidden)
      },
      size: TerminalSize(columns: 5, rows: 2))
    graph.layoutIfNeeded()
    let limited = try port(of: graph).contentSize

    model.lineLimit = nil
    graph.update()
    graph.layoutIfNeeded()

    #expect(limited.rows == 1)
    #expect(try port(of: graph).contentSize.rows == 2)
  }

  @Test
  func `a resize forgets what every node measured at the old size`() {
    // Resizing back to the first size proposes every row what it was first proposed, so a
    // row that still held that measurement would answer it without being measured.
    let model = PageModel()
    model.rows = 10
    let graph = ViewGraph(
      root: { ScrollView { countedRows(model) } },
      size: TerminalSize(columns: 80, rows: 4))
    graph.layoutIfNeeded()
    graph.resize(to: TerminalSize(columns: 60, rows: 4))
    graph.layoutIfNeeded()
    model.counter.measures = 0

    graph.resize(to: TerminalSize(columns: 80, rows: 4))
    graph.layoutIfNeeded()

    #expect(model.counter.measures >= 10)
  }

  @Test
  func `an update that changes no text marks nothing for layout`() {
    let model = PageModel()
    let graph = ViewGraph(
      root: {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Text("one")
            Text(model.paragraph)
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 4))
    graph.layoutIfNeeded()

    graph.update()

    #expect(!graph.needsLayout)
  }

  @Test
  func `content whose length changed is measured again`() throws {
    let model = PageModel()
    let graph = ViewGraph(
      root: { ScrollView { countedRows(model) } },
      size: TerminalSize(columns: 80, rows: 24))
    graph.layoutIfNeeded()
    let before = try port(of: graph).contentSize

    model.rows = 1_001
    graph.update()
    graph.layoutIfNeeded()

    #expect(before.rows == 1_000)
    #expect(try port(of: graph).contentSize.rows == 1_001)
  }
}
