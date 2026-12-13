@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let segPages: [LooksPage] = [
    LooksPage(
      id: "segToneNoIcon", \.segToneNoIcon, kind: "seg", title: "A tone with no icon",
      sentence:
        "A toned word with no icon is coloured by its tone, or only brightened. "
        + "Without colour, both look alike.",
      showsModes: true
    ) {
      Row(spacing: .none) {
        Seg("plain")
        Seg("ready").tone(.success)
        Seg("slow").tone(.warning)
        Seg("failed").tone(.error)
        Seg("2", icon: .warn).tone(.error)
      }
    }
  ]
}
