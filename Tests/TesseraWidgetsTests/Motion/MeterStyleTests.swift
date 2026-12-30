import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Panel {
  var style = MeterStyle.automatic
}

private let styles: [MeterStyle] = [.automatic, .bar, .blocks, .ring]

/// A meter with a label under `style`, as it draws in `columns` columns.
@MainActor
private func drawn(_ style: MeterStyle, columns: Int) -> String {
  drawnText(Meter(0.5).label("50%").meterStyle(style), columns: columns, rows: 6)
}

@MainActor
@Suite
struct `Meter styles` {
  @Test
  func `a style reaches every meter under it and the nearest one wins`() {
    let view = VStack {
      VStack {
        Meter(0.1)
        Meter(0.2).meterStyle(.automatic)
      }
      .meterStyle(.blocks)
      Meter(0.3)
    }
    .meterStyle(.ring)

    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    let looks = graph.diagnostics.nodes.compactMap(\.viewDescription)
      .filter { $0.role == "meter" }
      .map { $0.props["style"] }

    #expect(looks == [.name("blocks"), nil, .name("ring")])
  }

  @Test(arguments: [12, 60])
  func `each style sends its name and draws it, and the automatic one is a bar`(
    columns: Int
  ) throws {
    let looks = styles.map { drawn($0, columns: columns) }
    let sent = try styles.map { style in
      try describedRoot(Meter(0.5).meterStyle(style)).viewDescription?.props["style"]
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
        Meter(0.5).label("50%").meterStyle(panel.style)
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
