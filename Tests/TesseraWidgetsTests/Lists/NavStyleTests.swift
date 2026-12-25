import Observation
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let sections = [
  NavItem("Home", id: "home"),
  NavItem("Docs", id: "docs")
    .items([NavSubitem("Guide", id: "guide"), NavSubitem("Reference", id: "reference")]),
]

@Observable
private final class Model {
  var style = NavStyle.links
  var selected: [String] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 10) {
    Nav(sections, active: "home").onSelect { model.selected.append($0) }
      .navStyle(model.style)
  }
}

@MainActor
@Suite
struct `Nav styles` {
  @Test
  func `a style reaches every nav under it, and the nearest one wins`() {
    let view = Col {
      Nav(sections)
      Card("Runs") { Nav(sections) }
      Nav(sections).navStyle(.links)
      Nav(sections).navStyle(.automatic)
    }
    .navStyle(.pills)

    #expect(
      sentLooks(of: "nav", in: view) == [
        .name("pills"), .name("pills"), .name("links"), nil,
      ])
  }

  @Test(
    arguments: [
      (NavStyle.automatic, nil, false), (.links, "links", true), (.pills, "pills", false),
    ] as [(NavStyle, String?, Bool)])
  func `a nav draws the look it is sent as`(style: NavStyle, sent: String?, ruled: Bool) {
    let view = Nav(sections, active: "home").navStyle(style)

    #expect(sentLooks(of: "nav", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 3).contains("━") == ruled)
  }

  @Test(arguments: [NavStyle.links, .pills], [60, 24])
  func `a click and the keys pick what is drawn`(style: NavStyle, columns: Int) throws {
    let model = Model()
    model.style = style
    let nav = screen(model, columns: columns)

    try nav.click("Home")
    try nav.click("Docs")
    try nav.click("Guide")
    try nav.click("Docs")
    nav.press(.down)
    nav.press(.enter)

    #expect(model.selected == ["home", "guide", "reference"])
  }

  @Test
  func `an open group keeps its cursor as the style changes`() throws {
    let model = Model()
    let nav = screen(model, columns: 40)
    try nav.click("Docs")
    nav.press(.down)
    let focused = nav.graph.focusedIdentity
    let before = nav.text

    model.style = .pills

    #expect(nav.text != before)
    #expect(nav.graph.focusedIdentity == focused)
    nav.press(.enter)
    #expect(model.selected == ["reference"])
  }
}
