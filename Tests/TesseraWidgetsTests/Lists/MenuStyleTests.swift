import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private let entries: [MenuItem] = [
  MenuItem(act: "a", label: "Alpha").detail("first"),
  MenuItem(act: "b", label: "Beta").detail("second"),
]

/// More rows than a terminal of eight rows shows.
@MainActor private let many: [MenuItem] = (1...12).map {
  MenuItem(act: ActionName("m\($0)"), label: "Item\($0)").detail("note\($0)")
}

@Observable
private final class Model {
  var style = MenuStyle.automatic
  var acted: [String] = []
}

/// A dense menu of ``many``, open with its cursor `steps` rows down.
@MainActor
private func openedMany(_ model: Model, steps: Int) throws -> StyledScreen {
  model.style = .dense
  let menu = StyledScreen(columns: 30, rows: 8) {
    Menu("Act", items: many).onAction { id, _ in model.acted.append(id) }
      .menuStyle(model.style)
  }
  try menu.click("Act")
  for _ in 0..<steps {
    menu.press(.down)
  }
  return menu
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 10) {
    Menu("Act", items: entries).onAction { id, _ in model.acted.append(id) }
      .menuStyle(model.style)
  }
}

@MainActor
@Suite
struct `Menu styles` {
  @Test
  func `a style reaches every menu under it, and the nearest one wins`() {
    let menu = Menu("Act", items: entries)
    let view = VStack {
      menu
      Card("Runs") { menu }
      menu.menuStyle(.automatic)
    }
    .menuStyle(.dense)

    #expect(sentLooks(of: "menu", in: view) == [.name("dense"), .name("dense"), nil])
  }

  @Test
  func `the trigger follows the button style and the popover the menu style`() {
    let menu = Menu("Act", items: entries)
    let view = VStack {
      menu.menuStyle(.dense)
      menu.buttonStyle(.plain)
    }
    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    let sent = graph.diagnostics.nodes.compactMap(\.viewDescription)
      .filter { $0.role == "menu" }

    let triggers: [DescriptionValue?] = sent.map { $0.props["trigger"] }
    let popovers: [DescriptionValue?] = sent.map { $0.props["variant"] }
    #expect(triggers == [nil, .name("quiet")])
    #expect(popovers == [.name("dense"), nil])
  }

  @Test(
    arguments: [(MenuStyle.automatic, nil), (.dense, "dense")] as [(MenuStyle, String?)])
  func `a menu draws the look it is sent as`(style: MenuStyle, sent: String?) {
    let view = Menu("Act", items: entries).open().menuStyle(style)

    #expect(sentLooks(of: "menu", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 10)
    #expect(drawn.contains("Alpha  first") == (style == .dense))
  }

  @Test(arguments: [MenuStyle.automatic, .dense], [60, 24])
  func `a click and the keys pick what is drawn`(style: MenuStyle, columns: Int) throws {
    let model = Model()
    model.style = style
    let menu = screen(model, columns: columns)

    try menu.click("Act")
    try menu.click("second")
    try menu.click("Act")
    menu.press(.down)
    menu.press(.enter)

    #expect(model.acted == ["b", "b"])
  }

  @Test
  func `a cursor in sight stays in sight as the rows change height`() throws {
    let model = Model()
    let menu = try openedMany(model, steps: 8)
    #expect(menu.text.contains("Item9"))

    model.style = .automatic

    #expect(menu.text.contains("Item9"))
    #expect(menu.text.contains("note9"))
    menu.press(.enter)
    #expect(model.acted == ["m9"])
  }

  @Test
  func `a cursor the wheel took out of sight stays there as the style changes`() throws {
    let model = Model()
    let menu = try openedMany(model, steps: 1)
    let lines = menu.text.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains("Item2") }, "\(menu.text)")
    let position = TerminalPosition(column: 4, row: row)
    _ = menu.graph.dispatch(
      .mouse(MouseEvent(kind: .scroll(.down), position: position)))
    #expect(!menu.text.contains("Item2"))

    model.style = .automatic

    #expect(!menu.text.contains("Item2"))
    #expect(menu.text.contains("note"))
  }

  @Test
  func `an open menu keeps its cursor as the style changes`() throws {
    let model = Model()
    let menu = screen(model, columns: 40)
    try menu.click("Act")
    menu.press(.down)
    let focused = menu.graph.focusedIdentity

    model.style = .dense

    #expect(menu.text.contains("Beta  second"))
    #expect(menu.graph.focusedIdentity == focused)
    menu.press(.enter)
    #expect(model.acted == ["b"])
  }
}
