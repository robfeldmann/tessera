import Observation
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let menus = [
  MenubarMenu("File", id: "file", items: ["new", "open"]),
  MenubarMenu("Edit", id: "edit", items: ["cut"]),
]

@Observable
private final class Model {
  var style = MenubarStyle.strip
  var acted: [String] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 10) {
    Menubar(menus).onAction { model.acted.append($0) }.menubarStyle(model.style)
  }
}

@MainActor
@Suite
struct `Menubar styles` {
  @Test
  func `a style reaches every bar under it, and the nearest one wins`() {
    let view = VStack {
      Menubar(menus)
      Card("Runs") { Menubar(menus) }
      Menubar(menus).menubarStyle(.strip)
      Menubar(menus).menubarStyle(.automatic)
    }
    .menubarStyle(.pill)

    #expect(
      sentLooks(of: "menubar", in: view) == [
        .name("pill"), .name("pill"), .name("strip"), nil,
      ])
  }

  @Test(
    arguments: [
      (MenubarStyle.automatic, nil, "─"), (.pill, "pill", "╭"), (.strip, "strip", "─"),
    ] as [(MenubarStyle, String?, String)])
  func `a bar draws the look it is sent as`(
    style: MenubarStyle, sent: String?, mark: String
  ) {
    let view = Menubar(menus).menubarStyle(style)

    #expect(sentLooks(of: "menubar", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 3)
    #expect(drawn.contains(mark))
    #expect(drawn.contains("╭") == (mark == "╭"))
  }

  @Test(arguments: [MenubarStyle.pill, .strip], [60, 24])
  func `a click and the keys pick what is drawn`(
    style: MenubarStyle, columns: Int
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
