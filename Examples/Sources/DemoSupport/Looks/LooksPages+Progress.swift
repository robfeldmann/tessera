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
    },
    LooksPage(
      id: "progressNeutral", \.progressNeutral, kind: "progress",
      title: "The neutral bar's colour",
      sentence:
        "A bar marked neutral fills in the accent colour like a bar with no mark, or in the plain text colour. Press c: without colour, the first is bold and the second plain.",
      showsModes: true
    ) {
      VStack(alignment: .leading, spacing: 0) {
        ProgressView(0.6, label: "no mark")
        ProgressView(0.6, label: "neutral").tone(.neutral)
      }
    },
    LooksPage(
      id: "progressOrder", \.progressOrder, kind: "progress",
      title: "Where the label goes",
      sentence:
        "The label follows the bar, or comes first with the bar after it and the percent last."
    ) {
      VStack(alignment: .leading, spacing: 0) {
        ProgressView(0.4, label: "Downloading")
        ProgressView(0.7, label: "Copying the backup archive to the other server")
      }
    },
  ]
}
