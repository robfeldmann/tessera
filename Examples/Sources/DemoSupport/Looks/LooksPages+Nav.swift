import Tessera
@_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The nav's open look: how the active pill is drawn.
  static let navPages: [LooksPage] = [
    LooksPage(
      id: "navActivePill", \.navActivePill, kind: "nav", title: "The active pill",
      sentence: "The active item as a solid accent pill, or as a neutral raised pill."
    ) {
      LooksPages.sample(kind: "nav", state: "pills-step-1")
    }
  ]
}
