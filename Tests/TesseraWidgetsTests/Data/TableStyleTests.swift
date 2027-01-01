import Observation
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var table: TableControl {
  TableControl(
    columns: [TableControlColumn("name", head: "Name", grow: 1)],
    rows: ["alpha", "beta", "gamma"].map {
      TableControlRow($0, cells: ["name": .text($0)])
    }
  )
  .multi()
}

@Observable
private final class Model {
  var style = TableStyle.check
  var picked: [String] = []
  var activated: [String] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 6) {
    table.picked(model.picked)
      .onChange { model.picked = $0 }
      .onActivate { model.activated.append($0) }
      .tableStyle(model.style)
  }
}

@MainActor
@Suite
struct `Table styles` {
  @Test
  func `a style reaches every table under it, and the nearest one wins`() {
    let view = VStack {
      table
      Card("Runs") { table }
      table.tableStyle(.check)
      table.tableStyle(.automatic)
    }
    .tableStyle(.bar)

    #expect(
      sentLooks(of: "table", in: view) == [
        .name("bar"), .name("bar"), .name("check"), nil,
      ])
  }

  @Test(arguments: [60, 16])
  func `the looks are sent apart and drawn alike in cells`(columns: Int) {
    let drawn = drawnText(table, columns: columns, rows: 6)

    for (style, sent) in [(TableStyle.check, "check"), (.bar, "bar")] {
      let view = table.tableStyle(style)
      #expect(sentLooks(of: "table", in: view) == [.name(sent)])
      #expect(drawnText(view, columns: columns, rows: 6) == drawn)
    }
  }

  @Test(arguments: [TableStyle.check, .bar], [60, 16])
  func `a click and the keys pick what is drawn`(style: TableStyle, columns: Int) throws {
    let model = Model()
    model.style = style
    let screen = screen(model, columns: columns)

    try screen.click("beta")
    screen.press(.down)
    screen.press(.character(" "))
    screen.press(.enter)

    #expect(model.picked == ["beta", "gamma"])
    #expect(model.activated == ["gamma"])
  }

  @Test
  func `the cursor, the picks and the focus stay as the style changes`() {
    let model = Model()
    let screen = screen(model, columns: 40)
    screen.press(.tab)
    screen.press(.down)
    screen.press(.character(" "))
    let focused = screen.graph.focusedIdentity
    let before = screen.text

    model.style = .bar

    #expect(screen.text == before)
    #expect(focused != nil)
    #expect(screen.graph.focusedIdentity == focused)
    screen.press(.enter)
    #expect(model.picked == ["beta"])
    #expect(model.activated == ["beta"])
  }
}
