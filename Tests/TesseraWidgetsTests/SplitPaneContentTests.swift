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

/// A split of two panes, `content` in the first, as drawn in `rows` rows.
@MainActor
private func drawnPane(
  rows: Int = 6,
  @ViewBuilder _ content: () -> some View
) -> [String] {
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
    rows: rows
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

/// Twenty lines, numbered from `l0`.
private let lines = (0..<20).map { "l\($0)" }.joined(separator: "\n")

@Test
@MainActor
func `a header over long text scrolls with it`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      Text("head")
      TextRows(lines)
    }
  }
  #expect(rows[1].contains("head"))
  #expect(rows[4].contains("l2"))
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}

@Test
@MainActor
func `long text in a card scrolls in its pane`() {
  let rows = drawnPane {
    Card("T") { TextRows(lines) }
  }
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}

@Test
@MainActor
func `bordered long text scrolls in its pane`() {
  let rows = drawnPane {
    TextRows(lines).border()
  }
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}

@Test
@MainActor
func `two texts side by side scroll with the taller one`() {
  let rows = drawnPane {
    HStack(spacing: 1) {
      Text("a")
      TextRows(lines)
    }
  }
  #expect(rows[4].contains("l3"))
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}

@Test
@MainActor
func `a scroll view in a card fills its pane`() {
  let rows = drawnPane {
    Card("T") {
      ScrollView {
        VStack(spacing: 0) {
          ForEach(0..<20, id: \.self) { Text("r\($0)") }
        }
      }
    }
  }
  #expect(rows[4].contains("╯"))
  #expect(rows.joined().contains("r0"))
}

@Test
@MainActor
func `a list in a pane is scrolled`() {
  let rows = drawnPane {
    List {
      ForEach(0..<20, id: \.self) { Item("row \($0)").id("\($0)") }
    }
  }
  #expect(rows[1].contains("row 0"))
  #expect(rows[4].contains("row 3"))
}

@Test
@MainActor
func `lines over a long list are kept whole however many there are`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      Text((0..<9).map { "l\($0)" }.joined(separator: "\n"))
      VStack(spacing: 0) {
        List {
          ForEach(0..<20, id: \.self) { Item("r\($0)") }
        }
      }
    }
  }
  #expect(rows[4].contains("l3"))
  #expect(!rows.joined().contains("…"))
}

@Test
@MainActor
func `lines over a long list are kept`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      Text("l0\nl1\nl2")
      List {
        ForEach(0..<20, id: \.self) { Item("r\($0)").id("\($0)") }
      }
    }
  }
  #expect(rows[1].contains("l0"))
  #expect(rows[2].contains("l1"))
  #expect(rows[3].contains("l2"))
  #expect(rows[4].contains("r0"))
}

@Test
@MainActor
func `long text under a row with a growing spacer is scrolled`() {
  let rows = drawnPane {
    VStack(spacing: 0) {
      HStack {
        Text("k")
        Spacer().grow()
        Text("v")
      }
      Text((0..<9).map { "l\($0)" }.joined(separator: "\n"))
    }
  }
  #expect(rows[4].contains("l2"))
  #expect(!rows.joined().contains("…"))
  #expect(rows.joined().contains("█"))
}

@Test(arguments: [nil, "0", "3"])
@MainActor
func `a header over a long list shows in the first frame`(selection: String?) {
  let rows = drawnPane(rows: 8) {
    VStack(spacing: 0) {
      Text("head")
      List(selection: selection) {
        ForEach(0..<20, id: \.self) { Item("r\($0)").id("\($0)") }
      }
    }
  }
  #expect(rows[1].contains("head"))
  #expect(rows[2].contains("r0"))
}

/// A split of the panes `ids`, each four cells, over `children`, as drawn in three rows.
@MainActor
private func drawnMatch(_ ids: [String], children: Int) -> String {
  drawnText(
    SplitView(
      panes: .constant(ids.map { SplitViewPane(id: $0, sizing: .init(ideal: 4)) })
    ) {
      ForEach(0..<children, id: \.self) { Text("p\($0)") }
    },
    columns: 11,
    rows: 3
  )
}

@Test
@MainActor
func `a child past the last pane is not drawn`() {
  assertInlineSnapshot(of: drawnMatch(["a", "b"], children: 3), as: .lines) {
    """
    ╭────┬────╮
    │ p0 │ p1 │
    ╰────┴────╯
    """
  }
}

@Test
@MainActor
func `a pane past the last child takes no cells`() {
  assertInlineSnapshot(of: drawnMatch(["a", "b", "c"], children: 2), as: .lines) {
    """
    ╭────┬────╮
    │ p0 │ p1 │
    ╰────┴────╯
    """
  }
}
