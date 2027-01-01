import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var facts: KeyValueView {
  KeyValueView([KeyValueItem("branch", "main"), KeyValueItem("ahead", "2")])
}

/// The layout each key and value list in `view` is sent as.
@MainActor
private func sentLayouts<Root: View>(in view: Root) -> [DescriptionValue?] {
  let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes.compactMap(\.viewDescription)
    .filter { $0.role == "kv" }
    .map { $0.props["layout"] }
}

@MainActor
@Suite
struct `Key and value list styles` {
  @Test
  func `a style reaches every list under it, and the nearest one wins`() {
    let view = VStack {
      facts
      VStack { facts }.keyValueViewStyle(.grid)
      facts.keyValueViewStyle(.automatic)
    }
    .keyValueViewStyle(.inline)

    #expect(sentLayouts(in: view) == [.name("inline"), .name("grid"), nil])
  }

  @Test(
    arguments: [
      (KeyValueViewStyle.automatic, nil, "ahead   2"), (.grid, "grid", "ahead   2"),
      (.inline, "inline", "branch main · ahead 2"),
    ] as [(KeyValueViewStyle, String?, String)])
  func `a list draws the layout it is sent as`(
    style: KeyValueViewStyle, sent: String?, drawn: String
  ) {
    let view = facts.keyValueViewStyle(style)

    #expect(sentLayouts(in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 2).contains(drawn))
  }
}
