import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The overlay's open look: whether a card casts a shadow.
  static let overlayPages: [LooksPage] = [
    LooksPage(
      id: "overlayShadow", \.overlayShadow, kind: "overlay",
      title: "A card's shadow",
      sentence: "A card with its ring alone, or with a shadow right of it and below."
    ) {
      Overlay("Remove 3 notes?", size: .sm) {
        Text("This can't be undone.")
      } foot: {
        Button("Cancel") {}.variant(.quiet).keyboardShortcut("esc")
        Button("Delete") {}.variant(.danger).keyboardShortcut("enter")
      }
      .inPlace()
    }
  ]
}
