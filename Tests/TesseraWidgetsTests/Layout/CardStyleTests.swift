import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Card styles` {
  @Test
  func `a style reaches the cards inside a card, and the nearest one wins`() {
    let view = Card("Outer") {
      Card("Inner") { Text("one") }
      Card("Ringed") { Text("two") }.cardStyle(.automatic)
    }
    .cardStyle(.bare)

    #expect(sentLooks(of: "card", in: view) == [.name("bare"), .name("bare"), nil])
    #expect(drawnText(view, columns: 20, rows: 10).filter { $0 == "╭" }.count == 1)
  }
}
