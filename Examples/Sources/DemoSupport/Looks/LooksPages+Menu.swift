import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The menu's open looks: the columns its icons and checks take, and where a dense menu
  /// draws a row's detail.
  static let menuPages: [LooksPage] = [
    LooksPage(
      id: "menuMarks", \.menuMarks, kind: "menu",
      title: "The mark column",
      sentence: "Icons and checks in one column, or a column for each."
    ) {
      // The open menu is a layer over the page, so the sample holds its rows under the
      // trigger, clear of the other look.
      Menu(
        "Logs",
        items: [
          MenuItem("follow", label: "Tail output", icon: .history).checked(),
          MenuItem("open", label: "Open logs", icon: .list),
          MenuItem("clear", label: "Clear logs", icon: .trash).danger(),
        ]
      )
      .open()
      .frame(height: 6, alignment: .topLeading)
    },
    LooksPage(
      id: "menuDenseDetail", \.menuDenseDetail, kind: "menu",
      title: "A dense row's detail",
      sentence: "A dense row's detail after its label, or on a line under it."
    ) {
      Menu(
        "Run",
        items: [
          MenuItem("run-now", label: "Run now", icon: .bolt).detail("On this laptop"),
          MenuItem("schedule", label: "Schedule", icon: .history)
            .detail("Weekdays at 06:15"),
        ]
      )
      .variant(.dense)
      .open()
      .frame(height: 7, alignment: .topLeading)
    },
  ]
}
