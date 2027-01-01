import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = EmptyStyle.automatic
  var text = "abc"
  var runs = 0
}

@MainActor
private func empty() -> Empty<some View> {
  Empty("No rows", text: "Add one.") { Button("Go") }
}

/// The top leading cell `view` draws, and its style.
@MainActor
private func corner<Root: View>(_ view: Root) -> (content: Cell.Content, style: Style) {
  let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 30, rows: 8))
  graph.layoutIfNeeded()
  var buffer = Buffer(size: TerminalSize(columns: 30, rows: 8))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (buffer[0, 0].content, buffer[0, 0].style)
}

/// The `variant` of each empty state `view` sends.
@MainActor
private func looks<Root: View>(_ view: Root) -> [DescriptionValue?] {
  sentLooks(of: "empty", in: view)
}

@MainActor
@Suite
struct `Empty styles` {
  @Test
  func `a style reaches every empty state under it, and the nearest one wins`() {
    let view = VStack {
      VStack {
        empty()
        empty().emptyStyle(.automatic)
      }
      .emptyStyle(.inline)
      empty()
    }
    .emptyStyle(.center)

    #expect(looks(view) == [.name("inline"), nil, .name("center")])
  }

  @Test
  func `each style sends its name and draws it, and the automatic one is centred`() {
    let automatic = drawnText(empty(), columns: 30, rows: 8)
    let center = drawnText(empty().emptyStyle(.center), columns: 30, rows: 8)
    let inline = drawnText(empty().emptyStyle(.inline), columns: 30, rows: 8)

    #expect(looks(empty()) == [nil])
    #expect(looks(empty().emptyStyle(.center)) == [.name("center")])
    #expect(looks(empty().emptyStyle(.inline)) == [.name("inline")])
    #expect(center == automatic)
    #expect(inline.split(separator: "\n").count == 1)
    #expect(automatic.split(separator: "\n").count > 1)
  }

  @Test
  func `a centred empty state draws no frame, framed or not`() {
    #expect(
      drawnText(empty().framed(), columns: 30, rows: 8)
        == drawnText(empty(), columns: 30, rows: 8))
  }

  @Test
  func `only a drop zone's frame changes colour as files are dragged over it`() {
    let framed = corner(empty().framed().emptyStyle(.inline))
    let over = corner(empty().framed().over().emptyStyle(.inline))

    #expect(framed.content == .grapheme("╭"))
    #expect(over.style == framed.style)
  }

  @Test(arguments: [EmptyStyle.center, .inline])
  func `a drop zone stays one under every style`(style: EmptyStyle) {
    let zone = empty().dropZone()
    let styled = empty().dropZone().emptyStyle(style)

    #expect(looks(styled) == [.name("drop")])
    #expect(
      drawnText(styled, columns: 30, rows: 10) == drawnText(zone, columns: 30, rows: 10))
    #expect(
      drawnText(zone, columns: 30, rows: 10) != drawnText(empty(), columns: 30, rows: 10))
  }

  @Test(arguments: [13, 40])
  func `an action answers a click where it is drawn, and its key, in every style`(
    columns: Int
  ) throws {
    let size = TerminalSize(columns: columns, rows: 8)
    for style in [EmptyStyle.automatic, .center, .inline] {
      let form = Form()
      let graph = ViewGraph(
        root: {
          Empty("No rows", text: "Add one.") {
            Button("Go") { form.runs += 1 }.keyboardShortcut("x")
          }
          .emptyStyle(style)
        }, size: size)
      graph.layoutIfNeeded()
      let lines = drawnText(of: graph, columns: columns, rows: size.rows)
        .split(separator: "\n", omittingEmptySubsequences: false)
      let row = try #require(lines.firstIndex { $0.contains("Go") })
      let line = lines[row]
      let column = line.distance(
        from: line.startIndex, to: try #require(line.range(of: "Go")).lowerBound)

      _ = graph.dispatch(.key(Key(code: .character("x"))))
      #expect(form.runs == 1, "its key at \(columns) columns")

      for kind in [MouseEventKind.press(.left), .release(.left)] {
        _ = graph.dispatch(
          .mouse(
            MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row))))
        graph.layoutIfNeeded()
      }
      #expect(form.runs == 2, "a click at \(columns) columns")
    }
  }

  @Test
  func `what an empty state holds keeps its focus and its caret as the style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Empty("No rows", text: "Add one.") {
          Input(text: form.text).onChange { form.text = $0 }.frame(width: 8)
        }
        .emptyStyle(form.style)
      }, size: TerminalSize(columns: 40, rows: 8))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.home)
    let focused = graph.focusedIdentity

    for (style, typed) in [(EmptyStyle.inline, "Z"), (.center, "Y")] {
      let before = drawnText(of: graph, columns: 40, rows: 8)
      form.style = style
      graph.update()
      #expect(drawnText(of: graph, columns: 40, rows: 8) != before)
      #expect(graph.focusedIdentity == focused)
      press(.character(Character(typed)))
      graph.update()
    }

    #expect(focused != nil)
    #expect(form.text == "ZYabc")
  }
}
