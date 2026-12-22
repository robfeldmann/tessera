import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The toast's open looks: the colour of its ring, and whether it has one.
  static let toastPages: [LooksPage] = [
    LooksPage(
      id: "toastRingColor", \.toastRingColor, kind: "toast",
      title: "The ring's colour",
      sentence:
        "The ring is the colour of the notice's kind, or one quiet colour for them all."
    ) {
      toasts
    },
    LooksPage(
      id: "toastShape", \.toastShape, kind: "toast",
      title: "A ring or caps",
      sentence: "A notice takes three rows in a ring, or one row filled between caps."
    ) {
      toasts
    },
  ]

  /// A success and an error, each where it stands.
  private static var toasts: some View {
    VStack(alignment: .leading, spacing: 0) {
      Toast("Saved").noticeInPlace.tone(.success)
      Toast("Sync stalled", sub: "disk full: /Users/dev/acme").noticeInPlace.tone(.error)
    }
  }
}
