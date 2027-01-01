import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Log {
  var style = ScrollViewStyle.automatic
  var text = "abc"
}

@MainActor
private func log() -> some View {
  ScrollView { ForEach(0..<20, id: \.self) { Text("line \($0)") } }
}

/// The `variant` of each scroll box `view` sends.
@MainActor
private func looks<Root: View>(_ view: Root) -> [DescriptionValue?] {
  sentLooks(of: "scroll", in: view)
}

/// The rows `graph` draws now.
@MainActor
private func rows(of graph: ViewGraph, columns: Int) -> [Substring] {
  graph.layoutIfNeeded()
  return drawnText(of: graph, columns: columns, rows: 4)
    .split(separator: "\n", omittingEmptySubsequences: false)
}

@MainActor
private func press(_ code: KeyCode, in graph: ViewGraph) {
  graph.layoutIfNeeded()
  _ = graph.dispatch(.key(Key(code: code)))
}

@MainActor
@Suite
struct `Scroll styles` {
  @Test
  func `a style reaches every scroll box under it, and the nearest one wins`() {
    let view = VStack {
      VStack {
        log()
        log().scrollViewStyle(.automatic)
      }
      .scrollViewStyle(.fade)
      log()
    }
    .scrollViewStyle(.bar)

    #expect(looks(view) == [.name("fade"), nil, .name("bar")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is a bar`() {
    let automatic = drawnText(log(), columns: 20, rows: 4)
    let bar = drawnText(log().scrollViewStyle(.bar), columns: 20, rows: 4)
    let fade = drawnText(log().scrollViewStyle(.fade), columns: 20, rows: 4)

    #expect(looks(log()) == [nil])
    #expect(looks(log().scrollViewStyle(.bar)) == [.name("bar")])
    #expect(looks(log().scrollViewStyle(.fade)) == [.name("fade")])
    #expect(bar == automatic)
    #expect(fade.contains("more"))
    #expect(!automatic.contains("more"))
  }

  @Test(arguments: [12, 40])
  func `a click on the chip and Page Down move the box as far as each other`(
    columns: Int
  ) throws {
    let size = TerminalSize(columns: columns, rows: 4)

    let clicked = ViewGraph(root: { log().scrollViewStyle(.fade) }, size: size)
    let line = try #require(rows(of: clicked, columns: columns).last)
    let column = line.distance(
      from: line.startIndex, to: try #require(line.range(of: "˅")).lowerBound)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = clicked.dispatch(
        .mouse(
          MouseEvent(kind: kind, position: TerminalPosition(column: column, row: 3))))
    }
    #expect(rows(of: clicked, columns: columns)[0].hasPrefix("line 3"))

    for style in [ScrollViewStyle.automatic, .bar, .fade] {
      let graph = ViewGraph(root: { log().scrollViewStyle(style) }, size: size)
      press(.tab, in: graph)
      press(.pageDown, in: graph)
      #expect(rows(of: graph, columns: columns)[0].hasPrefix("line 3"))
    }
  }

  @Test
  func `a scroll box keeps its place, its focus and its text as the style changes`() {
    let state = Log()
    let graph = ViewGraph(
      root: {
        ScrollView {
          ForEach(0..<6, id: \.self) { Text("line \($0)") }
          Input(text: state.text).onChange { state.text = $0 }.frame(width: 8)
        }
        .scrollViewStyle(state.style)
      },
      size: TerminalSize(columns: 20, rows: 4))
    press(.tab, in: graph)
    press(.home, in: graph)
    let focused = graph.focusedIdentity
    #expect(rows(of: graph, columns: 20)[0].hasPrefix("line 3"))

    for (style, typed) in [(ScrollViewStyle.fade, "Z"), (.bar, "Y"), (.automatic, "X")] {
      state.style = style
      graph.update()

      #expect(rows(of: graph, columns: 20)[0].hasPrefix("line 3"))
      #expect(graph.focusedIdentity == focused)
      press(.character(Character(typed)), in: graph)
      graph.update()
    }
    #expect(focused != nil)
    #expect(state.text == "ZYXabc")
  }
}
