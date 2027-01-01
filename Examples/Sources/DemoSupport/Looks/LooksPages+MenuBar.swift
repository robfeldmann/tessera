import Tessera
@_spi(Looks) import TesseraWidgets
import _KindCatalogue

extension LooksPages {
  /// The menu bar's open look: how a strip draws the title of the menu that is open.
  static let menuBarPages: [LooksPage] = [
    LooksPage(
      id: "menubarOpenTitle", \.menubarOpenTitle, kind: "menubar",
      title: "The open title",
      sentence:
        "The title of the open menu on a surface of its own, or tinted like the pill's."
    ) {
      // The open menu is a layer over the page, so the sample holds its rows under the
      // bar, clear of the other look.
      LooksPages.sample(kind: "menubar", state: "strip-step-1")
        .frame(height: 8, alignment: .topLeading)
    }
  ]

  /// The view of the catalogue's state `state` of `kind`.
  static func sample(kind: String, state: String) -> some View {
    let found = Catalogue.states.first { $0.kind == kind && $0.name == state }
    return found?.view() ?? AnyView(Text("\(kind) \(state) is not in the catalogue"))
  }
}
