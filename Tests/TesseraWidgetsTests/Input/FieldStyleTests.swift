import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
private final class Form {
  var style = FieldStyle.automatic
  var isOn = false
  var name = "vale"
}

@MainActor
@Suite
struct `Field styles` {
  @Test
  func `a style reaches every field under it, and the nearest one wins`() {
    let view = VStack {
      Field("1") { Toggle(isOn: false) }
      Card("B") { Field("2") { Toggle(isOn: false) } }
      Field("3") { Field("4") { Toggle(isOn: false) } }.fieldStyle(.row)
      Field("5") { Toggle(isOn: false) }.fieldStyle(.automatic)
    }
    .fieldStyle(.grid)

    #expect(
      sentLooks(of: "field", in: view) == [
        .name("grid"), .name("grid"), .name("row"), .name("row"), nil,
      ])
  }

  @Test(arguments: [
    (FieldStyle.automatic, nil), (.stacked, "stacked"), (.row, "row"), (.grid, "grid"),
  ])
  func `a field is drawn in the look it is sent as`(style: FieldStyle, sent: String?) {
    let view = Field("Sync") { Toggle(isOn: false) }.fieldStyle(style)

    #expect(sentLooks(of: "field", in: view) == [sent.map { .name($0) }])
    let lines = drawnText(view, columns: 40, rows: 3).split(separator: "\n")
    #expect(lines.count == (style == .row || style == .grid ? 1 : 2))
    #expect(lines.first?.hasPrefix("Sync") == (style != .grid))
  }

  /// The column reads the program's views, which the graph has not given a style.
  @Test(arguments: [40, 20])
  func `a column parts rows that get their style from above it`(columns: Int) {
    let drawn = drawnText(
      VStack {
        Field("A") { Toggle(isOn: false) }
        Field("B") { Toggle(isOn: false) }
        ForEach(["C"], id: \.self) { name in Field(name) { Toggle(isOn: false) } }
        Field("after") { Toggle(isOn: false) }
        Field("D") { Toggle(isOn: false) }.fieldStyle(.automatic)
        Field("E") { Toggle(isOn: false) }
      }
      .fieldStyle(.row), columns: columns, rows: 14)

    let rules = drawn.split(separator: "\n").filter { $0.hasPrefix("─") }
    #expect(rules.count == 3)
  }

  /// The hidden field stands first, so a hairline above `A` would be one it parts.
  @Test
  func `a column parts the rows of lists that a style holds`() {
    @ViewBuilder var pair: some View {
      Field("C") { Toggle(isOn: false) }
      Field("D") { Toggle(isOn: false) }
    }
    let drawn = drawnText(
      VStack {
        Field("Hidden") { Toggle(isOn: false) }.hidden().fieldStyle(.row)
        ForEach(["A", "B"], id: \.self) { name in Field(name) { Toggle(isOn: false) } }
          .fieldStyle(.row)
        pair.fieldStyle(.row).help("Both")
        Field("E") { Toggle(isOn: false) }.fieldStyle(.row)
      }, columns: 40, rows: 12)
    let lines = drawn.split(separator: "\n")
    #expect(lines.filter { $0.hasPrefix("─") }.count == 4)
    #expect(lines.first?.hasPrefix("A") == true)
  }

  @Test
  func `a column parts rows that are styled one by one`() {
    let drawn = drawnText(
      VStack {
        Field("A") { Toggle(isOn: false) }.fieldStyle(.row)
        Field("B") { Toggle(isOn: false) }.fieldStyle(.row)
        Field("C") { Toggle(isOn: false) }
      }, columns: 40, rows: 8)

    let lines = drawn.split(separator: "\n")
    #expect(lines.filter { $0.hasPrefix("─") }.count == 1)
    #expect(lines.dropFirst().first?.hasPrefix("─") == true)
  }

  /// The column finds a field under a modifier that holds it alone, in a style set above
  /// both.
  @Test
  func `a column parts a row that a modifier holds`() {
    let drawn = drawnText(
      VStack {
        Field("A") { Toggle(isOn: false) }.environment(\.isEnabled, false)
        Field("B") { Toggle(isOn: false) }.environment(\.isEnabled, false)
        Field("C") { Toggle(isOn: false) }
      }.fieldStyle(.row), columns: 40, rows: 8)
    let rules = drawn.split(separator: "\n").filter { $0.hasPrefix("─") }
    #expect(rules.count == 2)
  }

  @Test(arguments: [FieldStyle.automatic, .row, .grid], [40, 20])
  func `a press on a styled field's label acts on its control`(
    style: FieldStyle, columns: Int
  ) throws {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Field("Sync") {
          Toggle(isOn: Binding(get: { form.isOn }, set: { form.isOn = $0 }))
        }
        .fieldStyle(style)
      }, size: TerminalSize(columns: columns, rows: 4))
    let lines = drawnText(of: graph, columns: columns, rows: 4)
      .split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("Sync") })
    let column = try #require(Array(lines[row]).firstIndex(of: "S"))
    let position = TerminalPosition(column: column, row: row)

    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      graph.layoutIfNeeded()
    }

    #expect(form.isOn)
  }

  @Test
  func `a control keeps its focus and its caret as its field's style changes`() {
    let form = Form()
    let graph = ViewGraph(
      root: {
        Field("Name") {
          Input(Binding(get: { form.name }, set: { form.name = $0 }))
        }
        .fieldStyle(form.style)
      }, size: TerminalSize(columns: 40, rows: 4))
    func press(_ code: KeyCode) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(.key(Key(code: code)))
      graph.update()
    }
    graph.layoutIfNeeded()
    press(.tab)
    press(.left)
    let focused = graph.focusedIdentity

    for style in [FieldStyle.row, .grid, .automatic] {
      let before = drawnText(of: graph, columns: 40, rows: 4)
      form.style = style
      graph.update()

      #expect(drawnText(of: graph, columns: 40, rows: 4) != before)
      #expect(focused != nil)
      #expect(graph.focusedIdentity == focused)
    }
    press(.character("-"))
    #expect(form.name == "val-e")
  }
}
