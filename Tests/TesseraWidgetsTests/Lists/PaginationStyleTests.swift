import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private var pagination: PaginationControl {
  PaginationControl(page: 2, total: 100, size: 20, label: "rows")
}

@Observable
private final class Model {
  var style = PaginationStyle.pages
  var asked: [Int] = []
  var askedMore = 0
  var text = ""
}

@MainActor
@Suite
struct `Pagination styles` {
  @Test
  func `a style reaches every pagination under it, and the nearest one wins`() {
    let view = VStack {
      pagination
      Card("Runs") { pagination }
      pagination.paginationStyle(.pages)
      pagination.paginationStyle(.automatic)
    }
    .paginationStyle(.range)

    #expect(
      sentLooks(of: "pager", in: view) == [
        .name("range"), .name("range"), .name("pages"), nil,
      ])
  }

  @Test(arguments: [PaginationStyle.automatic, .pages, .range])
  func `more wins over a style, in what is drawn and in what is sent`(
    style: PaginationStyle
  ) {
    let more = PaginationControl(page: 2, total: 100, size: 20, label: "rows").more()
    let view = more.paginationStyle(style)

    #expect(sentLooks(of: "pager", in: view) == [.name("more")])
    #expect(
      drawnText(view, columns: 60, rows: 2) == drawnText(more, columns: 60, rows: 2))
    #expect(!drawnText(view, columns: 60, rows: 2).contains("›"))
  }

  @Test(
    arguments: [
      (PaginationStyle.automatic, nil, false), (.pages, "pages", true),
      (.range, "range", false),
    ] as [(PaginationStyle, String?, Bool)])
  func `a pagination draws the look it is sent as`(
    style: PaginationStyle, sent: String?, numbered: Bool
  ) {
    let view = pagination.paginationStyle(style)

    #expect(sentLooks(of: "pager", in: view) == [sent.map { .name($0) }])
    let drawn = drawnText(view, columns: 40, rows: 1)
    #expect(drawn.contains(" 3 ") == numbered)
    #expect(drawn.contains("21–40") == !numbered)
  }

  @Test(arguments: [PaginationStyle.pages, .range], [60, 24])
  func `a click picks what is drawn`(style: PaginationStyle, columns: Int) throws {
    var asked: [Int] = []
    let screen = StyledScreen(columns: columns, rows: 2) {
      pagination.onChange { asked.append($0) }.paginationStyle(style)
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
  func
    `a change of style keeps the focus on the pagination, and clicks and keys follow it`()
    throws
  {
    let model = Model()
    let screen = StyledScreen(columns: 60, rows: 4) {
      VStack {
        Input(text: model.text).onChange { model.text = $0 }
        pagination.onChange { model.asked.append($0) }.paginationStyle(model.style)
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
