import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = SliderStyle.automatic
  var values: ClosedRange<Double> = 2...6
}

@MainActor
@Suite
struct `Slider styles` {
  @Test
  func `a style reaches every slider under it, and the nearest one wins`() {
    let view = VStack {
      Slider("A", value: 40)
      Card("B") { Slider("C", value: 40) }
      Slider("D", value: 40).sliderStyle(.automatic)
    }
    .sliderStyle(.accent)

    #expect(sentLooks(of: "slider", in: view) == [.name("accent"), .name("accent"), nil])
  }

  @Test(arguments: [(SliderStyle.automatic, 1), (.accent, 3)])
  func `a slider is drawn in the look it is sent as`(style: SliderStyle, rows: Int) {
    let view = Slider("Level", value: 5, in: 0...10, step: 1).sliderStyle(style)

    #expect(
      sentLooks(of: "slider", in: view) == [style == .accent ? .name("accent") : nil])
    #expect(
      drawnText(view, columns: 40, rows: 5).split(separator: "\n").count == rows)
  }

  @Test(
    arguments: [SliderStyle.automatic, .accent], [60, 20])
  func `a press and a key on a styled slider move the thumb drawn there`(
    style: SliderStyle, columns: Int
  ) throws {
    var asked: [SliderValue] = []
    let graph = ViewGraph(
      root: {
        Slider("Level", value: 5, in: 0...10, step: 1)
          .onChange { asked.append($0) }
          .sliderStyle(style)
      }, size: TerminalSize(columns: columns, rows: 5))
    let lines = drawnText(of: graph, columns: columns, rows: 5)
      .split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("●") })
    let track = Array(lines[row])
    let last = try #require(track.lastIndex { "━─●".contains($0) })
    let position = TerminalPosition(column: last, row: row)

    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      graph.layoutIfNeeded()
    }
    _ = graph.dispatch(.key(Key(code: .left)))

    #expect(asked == [.single(10), .single(4)])
  }

  @Test
  func `a slider keeps its focus and its thumb as the style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Slider("Window", values: form.values, in: 0...10, step: 1)
          .onChange { if case .range(let values) = $0 { form.values = values } }
          .sliderStyle(form.style)
      }, size: TerminalSize(columns: 40, rows: 5))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
      graph.update()
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.character(" "))
    let focused = graph.focusedIdentity
    let automatic = drawnText(of: graph, columns: 40, rows: 5)

    form.style = .accent
    graph.update()

    #expect(drawnText(of: graph, columns: 40, rows: 5) != automatic)
    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    press(.right)
    #expect(form.values == 2...7)
  }
}
