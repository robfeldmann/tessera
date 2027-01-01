import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Panel {
  var style = GaugeStyle.automatic
}

private let styles: [GaugeStyle] = [.automatic, .bar, .blocks, .ring]

/// A gauge with a label under `style`, as it draws in `columns` columns.
@MainActor
private func drawn(_ style: GaugeStyle, columns: Int) -> String {
  drawnText(
    Gauge(value: 0.5).currentValueLabel("50%").gaugeStyle(style), columns: columns,
    rows: 6)
}

@MainActor
@Suite
struct `Gauge styles` {
  @Test
  func `a style reaches every gauge under it and the nearest one wins`() {
    let view = VStack {
      VStack {
        Gauge(value: 0.1)
        Gauge(value: 0.2).gaugeStyle(.automatic)
      }
      .gaugeStyle(.blocks)
      Gauge(value: 0.3)
    }
    .gaugeStyle(.ring)

    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    let looks = graph.diagnostics.nodes.compactMap(\.viewDescription)
      .filter { $0.role == "gauge" }
      .map { $0.props["style"] }

    #expect(looks == [.name("blocks"), nil, .name("ring")])
  }

  @Test(arguments: [12, 60])
  func `each style sends its name and draws it, and the automatic one is a bar`(
    columns: Int
  ) throws {
    let looks = styles.map { drawn($0, columns: columns) }
    let sent = try styles.map { style in
      try describedRoot(Gauge(value: 0.5).gaugeStyle(style)).viewDescription?.props[
        "style"]
    }

    #expect(sent == [nil, .name("bar"), .name("blocks"), .name("ring")])
    #expect(looks[0] == looks[1])
    #expect(Set(looks).count == 3)
  }

  @Test
  func `a change of style at run time draws the new shape and takes its room`() {
    let panel = Panel()
    let graph = ViewGraph(
      root: {
        Gauge(value: 0.5).currentValueLabel("50%").gaugeStyle(panel.style)
      }, size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    for style in styles.reversed() {
      panel.style = style
      graph.update()
      graph.layoutIfNeeded()

      #expect(drawnText(of: graph, columns: 40, rows: 6) == drawn(style, columns: 40))
    }
  }
}
