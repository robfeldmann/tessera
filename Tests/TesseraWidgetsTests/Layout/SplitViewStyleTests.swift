import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Panes {
  var sizes = [0.5, 0.5]
  var style = SplitViewStyle.automatic
  var text = "abc"
}

private let styles: [SplitViewStyle] = [.automatic, .gutter, .hairline, .tiles]

@MainActor
private func split() -> SplitView<some View> {
  SplitView {
    Text("left")
    Text("zz")
  }
}

/// The `variant` of each split `view` sends.
@MainActor
private func looks<Root: View>(_ view: Root) -> [DescriptionValue?] {
  sentLooks(of: "split", in: view)
}

/// The column `graph` draws the right pane's text at.
@MainActor
private func column(of graph: ViewGraph, columns: Int) throws -> Int {
  graph.layoutIfNeeded()
  let text = drawnText(of: graph, columns: columns, rows: 5)
  let line = try #require(text.split(separator: "\n").first { $0.contains("zz") })
  return line.distance(
    from: line.startIndex, to: try #require(line.range(of: "zz")).lowerBound)
}

@MainActor
private func press(_ code: KeyCode, in graph: ViewGraph) {
  _ = graph.dispatch(.key(Key(code: code)))
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
private func pointer(_ kind: MouseEventKind, _ column: Int, in graph: ViewGraph) {
  _ = graph.dispatch(
    .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: 2))))
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
@Suite
struct `Split styles` {
  @Test
  func `a style reaches every split under it, panes included, and the nearest one wins`()
  {
    let view = VStack {
      VStack {
        split()
        split().splitViewStyle(.automatic)
      }
      .splitViewStyle(.gutter)
      SplitView {
        split()
        Text("beside")
      }
    }
    .splitViewStyle(.tiles)

    #expect(
      looks(view) == [.name("gutter"), nil, .name("tiles"), .name("tiles")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is a hairline`() {
    let drawn = styles.map { drawnText(split().splitViewStyle($0), columns: 30, rows: 5) }

    #expect(
      styles.map { looks(split().splitViewStyle($0)) }
        == [[nil], [.name("gutter")], [.name("hairline")], [.name("tiles")]])
    #expect(drawn[0] == drawn[2])
    #expect(Set(drawn).count == 3)
  }

  @Test(arguments: [24, 60])
  func `a divider answers its keys and a drag where it is drawn, in every style`(
    columns: Int
  ) throws {
    for style in styles {
      let panes = Panes()
      let graph = ViewGraph(
        root: {
          SplitView(sizes: Binding(get: { panes.sizes }, set: { panes.sizes = $0 })) {
            Text("left")
            Text("zz")
          }
          .height(.lines(5))
          .splitViewStyle(style)
        }, size: TerminalSize(columns: columns, rows: 5))
      let start = try column(of: graph, columns: columns)
      // A card has its own edge and the gap before the text; a hairline is one line.
      let divider = start - (style == .gutter || style == .tiles ? 3 : 2)

      pointer(.press(.left), divider, in: graph)
      pointer(.drag(.left), divider + 2, in: graph)
      pointer(.release(.left), divider + 2, in: graph)
      #expect(try column(of: graph, columns: columns) == start + 2)

      press(.tab, in: graph)
      press(.right, in: graph)
      #expect(try column(of: graph, columns: columns) == start + 3)
    }
  }

  @Test
  func
    `a split keeps its panes' focus and text, and its dividers', as the style changes`()
  {
    let panes = Panes()
    let graph = ViewGraph(
      root: {
        SplitView(sizes: Binding(get: { panes.sizes }, set: { panes.sizes = $0 })) {
          Input(text: panes.text).onChange { panes.text = $0 }.frame(width: 8)
          Text("zz")
        }
        .height(.lines(5))
        .splitViewStyle(panes.style)
      }, size: TerminalSize(columns: 40, rows: 5))
    // The input has focus from the start, and its dividers are after it.
    graph.layoutIfNeeded()
    press(.home, in: graph)
    let input = graph.focusedIdentity

    for (style, typed) in zip(styles.reversed(), ["Z", "Y", "X", "W"]) {
      panes.style = style
      graph.update()

      #expect(graph.focusedIdentity == input)
      press(.character(Character(typed)), in: graph)
      graph.update()
    }
    #expect(input != nil)
    #expect(panes.text == "ZYXWabc")

    press(.tab, in: graph)
    let divider = graph.focusedIdentity
    for style in styles {
      panes.style = style
      graph.update()
      graph.layoutIfNeeded()

      #expect(graph.focusedIdentity == divider)
    }
    #expect(divider != nil)
    #expect(divider != input)
  }
}
