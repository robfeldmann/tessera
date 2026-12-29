import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraWidgets

private struct FileRows: View {
  var longest = "main.swift"

  var body: some View {
    TextRows(" Files")
    TextRows(" ▾ Sources")
    TextRows("   App.swift")
    TextRows("   \(longest)")
    TextRows(" ▸ Tests")
  }
}

private struct CodeRows: View {
  var body: some View {
    TextRows(" main.swift")
    TextRows(" import Tessera")
    TextRows(" ")
    TextRows(" @main")
    TextRows(" struct Demo: App {")
    TextRows("     var body: some Scene {")
    TextRows(" }")
    TextRows(" ")
  }
}

@MainActor
private final class SizingModel {
  var panes: [SplitViewPane]
  var longest = "main.swift"

  var panesBinding: Binding<[SplitViewPane]> {
    Binding(get: { self.panes }, set: { self.panes = $0 })
  }

  init(_ panes: [SplitViewPane]) {
    self.panes = panes
  }
}

@MainActor
private func paneExtent(_ graph: ViewGraph, id: String) throws -> TerminalSize {
  try #require(
    graph.diagnostics.nodes.first { $0.identity.description.hasSuffix("/id(\(id))") }
  ).frame.size
}

@Test
@MainActor
func `split view keeps a content-minimum pane at the cells its rows need at 40 columns`()
{
  let model = SizingModel([
    SplitViewPane(id: "files", sizing: .init(minimum: .content, ideal: 16)),
    SplitViewPane(id: "editor", sizing: .init(ideal: 46)),
    SplitViewPane(id: "inspector", sizing: .init(ideal: 16), isCollapsed: true),
  ])
  let drawn = drawnText(
    SplitView(panes: model.panesBinding) {
      FileRows()
      CodeRows()
        .lineLimit(1)
        .layoutPriority(1)
      TextRows("inspector")
    },
    columns: 40,
    rows: 8
  )

  assertInlineSnapshot(of: drawn, as: .lines) {
    """
    ╭────────── 41% ┳ 59% ─────────────────╮
    │  Files        ┃  main.swift          █
    │  ▾ Sources    ┃  import Tessera      █
    │    App.swift  ┃                      █
    │    main.swift ⠿  @main               █
    │  ▸ Tests      ┃  struct Demo: App {  │
    │               ┃      var body: some… │
    ╰───────────────┻──────────────────────╯
    """
  }
  #expect(model.panes[0].sizing.ideal == 16)
}

@Test
@MainActor
func
  `content minimum floor is measured from the child on every layout and capped at maximum`()
  throws
{
  let model = SizingModel([
    SplitViewPane(id: "files", sizing: .init(minimum: .content, ideal: 4, maximum: 22)),
    SplitViewPane(id: "editor", sizing: .init(ideal: 30)),
  ])
  let graph = ViewGraph(
    root: {
      SplitView(panes: model.panesBinding) {
        FileRows(longest: model.longest)
        TextRows("editor")
      }
    },
    size: TerminalSize(columns: 40, rows: 5)
  )
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneExtent(graph, id: "files").columns == 15)

  model.longest = "Package.resolved"
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneExtent(graph, id: "files").columns == 21)

  model.longest = "Package.resolved.orig"
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneExtent(graph, id: "files").columns == 22)

  model.longest = "a"
  graph.update()
  graph.layoutIfNeeded()
  #expect(try paneExtent(graph, id: "files").columns == 14)
  #expect(model.panes[0].sizing.ideal == 4)
}

@Test
@MainActor
func
  `content minimum panes that do not fit keep their floors and clip at the trailing edge`()
{
  let drawn = drawnText(
    SplitView(
      panes: .constant([
        SplitViewPane(id: "left", sizing: .init(minimum: .content, ideal: 2)),
        SplitViewPane(id: "right", sizing: .init(minimum: .content, ideal: 2)),
      ])
    ) {
      TextRows("abcdefgh")
      TextRows("ijklmnop")
    },
    columns: 16,
    rows: 3
  )

  assertInlineSnapshot(of: drawn, as: .lines) {
    """
    ╭──────────┬────
    │ abcdefgh │ ijk
    ╰──────────┴────
    """
  }
}

private struct WrappingRows: View {
  var body: some View {
    TextRows("one two")
    TextRows("x")
  }
}

@Test
@MainActor
func
  `content minimum in a vertical split is the height of the stacked views at its width`()
{
  let drawn = drawnText(
    SplitView(
      axis: .constant(.vertical),
      panes: .constant([
        SplitViewPane(id: "top", sizing: .init(minimum: .content, ideal: 1)),
        SplitViewPane(id: "bottom", sizing: .init(ideal: 9)),
      ])
    ) {
      WrappingRows()
      TextRows("b")
        .layoutPriority(1)
    },
    columns: 9,
    rows: 8
  )

  assertInlineSnapshot(of: drawn, as: .lines) {
    """
    ╭───────╮
    │ one   │
    │ two   │
    │ x     │
    ├───────┤
    │ b     │
    │       │
    ╰───────╯
    """
  }
}

@Test
@MainActor
func `content minimum is measured at the width a vertical split is proposed`() {
  let split = SplitView(
    axis: .constant(.vertical),
    panes: .constant([
      SplitViewPane(id: "top", sizing: .init(minimum: .content, ideal: 1)),
      SplitViewPane(id: "bottom", sizing: .init(ideal: 1)),
    ])
  ) {
    TextRows("one two three four")
    TextRows("b")
  }

  let size = measuredSize(split, ProposedSize(width: 9, height: nil))

  #expect(size == TerminalSize(columns: 9, rows: 8))
}

@Test
func `split view pane sizing keeps its ideal and reset target inside its bounds`() {
  var sizing = SplitViewPaneSizing(minimum: 3, ideal: 1, defaultIdeal: 20, maximum: 10)
  #expect(sizing.ideal == 3)
  #expect(sizing.defaultIdeal == 10)

  sizing.ideal = 30
  #expect(sizing.ideal == 10)
  #expect(sizing.defaultIdeal == 10)
  sizing.defaultIdeal = 0
  #expect(sizing.defaultIdeal == 3)

  let content = SplitViewPaneSizing(minimum: .content, ideal: 7, maximum: 5)
  #expect(content.minimum == .content)
  #expect(content.ideal == 5)
  #expect(content.defaultIdeal == 5)
  #expect(SplitViewPaneSizing(ideal: 8).defaultIdeal == 8)
}
