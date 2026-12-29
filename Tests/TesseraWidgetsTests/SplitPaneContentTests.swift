import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Test
@MainActor
func `one view in a split pane is offered the whole pane and sees the split's axis`() {
  let drawn = drawnText(
    SplitView(
      axis: .constant(.horizontal),
      panes: .constant([
        SplitViewPane(id: "left", sizing: .init(ideal: 5)),
        SplitViewPane(id: "right", sizing: .init(ideal: 6)),
      ])
    ) {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("u")
        Spacer()
        TextRows("v")
      }
      Divider()
    },
    columns: 14,
    rows: 6
  )
  assertInlineSnapshot(of: drawn, as: .lines) {
    """
    ╭─────┬──────╮
    │ u   │ ──── │
    │     │      │
    │     │      │
    │ v   │      │
    ╰─────┴──────╯
    """
  }
}

/// A split of two panes, `content` in the first, as drawn in six rows.
@MainActor
private func drawnPane(@ViewBuilder _ content: () -> some View) -> [String] {
  drawnText(
    SplitView(
      panes: .constant([
        SplitViewPane(id: "a", sizing: .init(ideal: 9)),
        SplitViewPane(id: "b", sizing: .init(ideal: 9)),
      ])
    ) {
      content()
      Text("b")
    },
    columns: 21,
    rows: 6
  ).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
}

@Test
@MainActor
func `a header and a scroll view share out the rows of their pane`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      Text("head")
      ScrollView {
        VStack(spacing: 0) {
          ForEach(0..<20, id: \.self) { Text("row \($0)") }
        }
      }
    }
  }
  #expect(rows[1].contains("head"))
  #expect(rows[2].contains("row 0"))
  #expect(rows[4].contains("row 2"))
}

@Test
@MainActor
func `a scroll view with no marks over long text scrolls within its pane`() {
  let graph = ViewGraph(
    root: {
      SplitView(panes: .constant([SplitViewPane(id: "a", sizing: .init(ideal: 9))])) {
        ScrollView {
          TextRows((0..<20).map { "row \($0)" }.joined(separator: "\n"))
        }
        .scrollIndicators(.hidden)
      }
    },
    size: TerminalSize(columns: 12, rows: 6))
  graph.layoutIfNeeded()
  let rows = graph.diagnostics.nodes
    .filter { $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<") }
    .map(\.frame.size.rows)
  #expect(Set(rows) == [4])
}

@Test
@MainActor
func `content taller than its pane is scrolled`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      ForEach(0..<20, id: \.self) { Text("row \($0)") }
    }
  }
  #expect(rows[4].contains("row 3"))
  #expect(rows.joined().contains("█"))
}

@Test
@MainActor
func `wrapped text taller than its pane is scrolled`() {
  let rows = drawnPane {
    TextRows((0..<20).map { "word\($0)" }.joined(separator: " "))
  }
  #expect(rows[4].contains("word3"))
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}
