import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Tabs styles` {
  @Test
  func `a style reaches every strip under it, and the nearest one wins`() {
    let items = [TabsItem("All", id: "all"), TabsItem("Failed", id: "failed")]
    let view = Col {
      Tabs(items, selection: "all")
      Card("Runs") { Tabs(items, selection: "all") }
      Tabs(items, selection: "all").tabsStyle(.underline)
      Tabs(items, selection: "all").tabsStyle(.automatic)
    }
    .tabsStyle(.segmented)

    #expect(
      sentLooks(of: "tabs", in: view) == [
        .name("segmented"), .name("segmented"), .name("underline"), nil,
      ])
  }
}
