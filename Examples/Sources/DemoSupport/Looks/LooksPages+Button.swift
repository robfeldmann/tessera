import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of `button` and `buttons`.
  static let buttonPages: [LooksPage] = [
    LooksPage(
      id: "buttonDanger", \.buttonDanger, kind: "button", title: "Danger without colour",
      sentence:
        "A danger button, drawn with no colour: as a plain button, or with a mark.",
      drawing: .noColor
    ) {
      VStack(alignment: .leading) {
        Button("Delete", role: .destructive)
        Button("Remove", icon: .trash, role: .destructive)
      }
    },
    LooksPage(
      id: "buttonSize", \.buttonSize, kind: "button", title: "Sizes",
      sentence:
        "Small and medium buttons draw alike, or medium has a cell inside each cap."
    ) {
      VStack(alignment: .leading) {
        Button("Deploy").controlSize(.sm)
        Button("Deploy").controlSize(.md)
      }
    },
    LooksPage(
      id: "buttonsDivider", \.buttonsDivider, kind: "buttons", title: "The divider",
      sentence: "The line between buttons: a dotted one, or a light one."
    ) {
      Buttons(label: "Dates") {
        Button(icon: .arrowLeft).help("Previous")
        Button("Today")
        Button(icon: .arrowRight).help("Next")
      }
    },
  ]
}
