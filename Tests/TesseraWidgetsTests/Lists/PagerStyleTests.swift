import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var pager: Pager {
  Pager(page: 2, total: 100, size: 20, label: "rows")
}

@Observable
private final class Model {
  var style = PagerStyle.pages
  var asked: [Int] = []
  var askedMore = 0
  var text = ""
}

@MainActor
@Suite
struct `Pager styles` {
  @Test
  func `a style reaches every pager under it, and the nearest one wins`() {
    let view = VStack {
      pager
      Card("Runs") { pager }
      pager.pagerStyle(.pages)
      pager.pagerStyle(.automatic)
    }
    .pagerStyle(.range)

    #expect(
      sentLooks(of: "pager", in: view) == [
        .name("range"), .name("range"), .name("pages"), nil,
      ])
  }

  @Test(arguments: [PagerStyle.automatic, .pages, .range])
  func `more wins over a style, in what is drawn and in what is sent`(style: PagerStyle) {
    let more = Pager(page: 2, total: 100, size: 20, label: "rows").more()
    let view = more.pagerStyle(style)

    #expect(sentLooks(of: "pager", in: view) == [.name("more")])
    #expect(
      drawnText(view, columns: 60, rows: 2) == drawnText(more, columns: 60, rows: 2))
    #expect(!drawnText(view, columns: 60, rows: 2).contains("›"))
  }

  @Test(
    arguments: [
      (PagerStyle.automatic, nil, false), (.pages, "pages", true),
      (.range, "range", false),
    ] as [(PagerStyle, String?, Bool)])
  func `a pager draws the look it is sent as`(
    style: PagerStyle, sent: String?, numbered: Bool
  ) {
    let view = pager.pagerStyle(style)

    #expect(sentLooks(of: "pager", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 1)
    #expect(drawn.contains(" 3 ") == numbered)
    #expect(drawn.contains("21–40") == !numbered)
  }

  @Test(arguments: [PagerStyle.pages, .range], [60, 24])
  func `a click picks what is drawn`(style: PagerStyle, columns: Int) throws {
    var asked: [Int] = []
    let screen = StyledScreen(columns: columns, rows: 2) {
      pager.onChange { asked.append($0) }.pagerStyle(style)
    }

    try screen.click("›")
    try screen.click("‹")
    if style == .pages {
      try screen.click("4")
    }

    #expect(asked == (style == .pages ? [3, 1, 4] : [3, 1]))
    #expect(screen.graph.focusedIdentity != nil)
  }

  @Test
  func `a change of style keeps the focus on the pager, and clicks and keys follow it`()
    throws
  {
    let model = Model()
    let screen = StyledScreen(columns: 60, rows: 4) {
      VStack {
        Input(model.text).onChange { model.text = $0 }
        pager.onChange { model.asked.append($0) }.pagerStyle(model.style)
      }
    }
    screen.press(.character("a"))
    try screen.click("4")
    let focused = screen.graph.focusedIdentity

    model.style = .range

    #expect(screen.text.contains("21–40"))
    #expect(screen.graph.focusedIdentity == focused)
    screen.press(.right)
    try screen.click("›")
    #expect(model.text == "a")
    #expect(model.asked == [4, 3, 3])
  }
}
