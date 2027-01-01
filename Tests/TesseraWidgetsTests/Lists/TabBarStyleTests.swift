import Observation
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraWidgets

private let sections = [
  Text("Home").tag("home"),
  Text("Docs").tag("docs").menu {
    Text("Guide").tag("guide")
    Text("Reference").tag("reference")
  },
]

@Observable
private final class Model {
  var style = TabBarStyle.underlined
  var selected: [String] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 10) {
    TabBar(selection: "home") {
      for option in sections {
        option
      }
    }
    .keys(.digits).onSelect { model.selected.append($0) }
    .tabBarStyle(model.style)
  }
}

@MainActor
@Suite
struct `Tab bar styles` {
  @Test
  func `a style reaches every bar under it, and the nearest one wins`() {
    let view = VStack {
      TabBar(selection: nil) {
        for option in sections {
          option
        }
      }
      Card("Runs") {
        TabBar(selection: nil) {
          for option in sections {
            option
          }
        }
      }
      TabBar(selection: nil) {
        for option in sections {
          option
        }
      }.tabBarStyle(.underlined)
      TabBar(selection: nil) {
        for option in sections {
          option
        }
      }.tabBarStyle(.automatic)
    }
    .tabBarStyle(.filled)

    #expect(
      sentLooks(of: "nav", in: view) == [
        .name("pills"), .name("pills"), .name("links"), nil,
      ])
  }

  @Test(
    arguments: [
      (TabBarStyle.automatic, nil, false), (.underlined, "links", true),
      (.filled, "pills", false),
    ] as [(TabBarStyle, String?, Bool)])
  func `a bar draws the look it is sent as`(
    style: TabBarStyle, sent: String?, ruled: Bool
  ) {
    let view = TabBar(selection: "home") {
      for option in sections {
        option
      }
    }
    .keys(.digits).tabBarStyle(style)

    #expect(sentLooks(of: "nav", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 3).contains("━") == ruled)
  }

  @Test(arguments: [TabBarStyle.underlined, .filled], [60, 24])
  func `a click and the keys pick what is drawn`(style: TabBarStyle, columns: Int) throws
  {
    let model = Model()
    model.style = style
    let bar = screen(model, columns: columns)

    try bar.click("Home")
    try bar.click("Docs")
    try bar.click("Guide")
    try bar.click("Docs")
    bar.press(.down)
    bar.press(.enter)

    #expect(model.selected == ["home", "guide", "reference"])
  }

  @Test
  func `an open group keeps its cursor as the style changes`() throws {
    let model = Model()
    let bar = screen(model, columns: 40)
    try bar.click("Docs")
    bar.press(.down)
    let focused = bar.graph.focusedIdentity
    let before = bar.text

    model.style = .filled

    #expect(bar.text != before)
    #expect(bar.graph.focusedIdentity == focused)
    bar.press(.enter)
    #expect(model.selected == ["reference"])
  }

  @Test(arguments: ["icon", "menu", "style"])
  func `an open More keeps its cursor as the bar turns into navigation`(change: String)
    throws
  {
    var items = ["Alpha", "Bravo", "Charlie", "Delta"].map { Text($0).tag($0) }
    var style = TabBarStyle.underlined
    var selected: [String] = []
    let bar = StyledScreen(columns: 24, rows: 10) {
      TabBar(selection: "Alpha") {
        for option in items {
          option
        }
      }
      .onSelect { selected.append($0) }.tabBarStyle(style)
    }
    try bar.click("More")
    bar.press(.down)
    #expect(bar.text.contains("▌ Delta"))
    let focused = bar.graph.focusedIdentity

    switch change {
    case "icon": items[1] = items[1].icon(.eye)
    case "menu": items[1] = items[1].menu { Text("Row").tag("row") }
    default: style = .filled
    }

    #expect(bar.text.contains("▌ Delta"))
    #expect(bar.graph.focusedIdentity == focused)
    bar.press(.enter)
    #expect(selected == ["Delta"])
  }
}
