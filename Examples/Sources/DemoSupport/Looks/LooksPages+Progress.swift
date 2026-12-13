import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let progressPages: [LooksPage] = [
    LooksPage(
      id: "progressIndeterminate", \.progressIndeterminate, kind: "progress",
      title: "When the end is unknown",
      sentence:
        "With no known end, a short bar slides along the track, or a spinner turns before the text. Each is frozen at its first frame."
    ) {
      ProgressView(nil, label: "Preparing…")
    }
  ]
}
