import Observation
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private let menus = [
  MenuBarMenu("File", id: "file", items: [MenuItem(act: "new"), MenuItem(act: "open")]),
  MenuBarMenu("Edit", id: "edit", items: [MenuItem(act: "cut")]),
]

@Observable
private final class Model {
  var style = MenuBarStyle.strip
  var acted: [String] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 10) {
    MenuBar(menus).onAction { model.acted.append($0) }.menuBarStyle(model.style)
  }
}

@MainActor
@Suite
struct `MenuBar styles` {
  @Test
  func `a style reaches every bar under it, and the nearest one wins`() {
    let view = VStack {
      MenuBar(menus)
      Card("Runs") { MenuBar(menus) }
      MenuBar(menus).menuBarStyle(.strip)
      MenuBar(menus).menuBarStyle(.automatic)
    }
    .menuBarStyle(.pill)

    #expect(
      sentLooks(of: "menubar", in: view) == [
        .name("pill"), .name("pill"), .name("strip"), nil,
      ])
  }

  @Test(
    arguments: [
      (MenuBarStyle.automatic, nil, "─"), (.pill, "pill", "╭"), (.strip, "strip", "─"),
    ] as [(MenuBarStyle, String?, String)])
  func `a bar draws the look it is sent as`(
    style: MenuBarStyle, sent: String?, mark: String
  ) {
    let view = MenuBar(menus).menuBarStyle(style)

    #expect(sentLooks(of: "menubar", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 3)
    #expect(drawn.contains(mark))
    #expect(drawn.contains("╭") == (mark == "╭"))
  }

  @Test(arguments: [MenuBarStyle.pill, .strip], [60, 24])
  func `a click and the keys pick what is drawn`(
    style: MenuBarStyle, columns: Int
  ) throws {
    let model = Model()
    model.style = style
    let bar = screen(model, columns: columns)

    try bar.click("Edit")
    try bar.click("Cut")
    try bar.click("File")
    bar.press(.down)
    bar.press(.enter)

    #expect(model.acted == ["cut", "open"])
  }

  @Test
  func `an open menu keeps its cursor as the style changes`() throws {
    let model = Model()
    let bar = screen(model, columns: 40)
    try bar.click("File")
    bar.press(.down)
    let focused = bar.graph.focusedIdentity
    let before = bar.text

    model.style = .pill

    #expect(bar.text != before)
    #expect(bar.graph.focusedIdentity == focused)
    bar.press(.enter)
    #expect(model.acted == ["open"])
  }
}
