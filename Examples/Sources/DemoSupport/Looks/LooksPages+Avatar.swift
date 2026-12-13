@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let avatarPages: [LooksPage] = [
    LooksPage(
      id: "avatarToneMarks", \.avatarToneMarks, kind: "avatar",
      title: "Dots for quiet statuses",
      sentence:
        "Four statuses have no symbol, so the cell after the avatar stays blank, or shows a dot.",
      showsModes: true
    ) {
      Col(spacing: .none) {
        Row(spacing: .sm) {
          Avatar("Grace").status(.neutral)
          Text("neutral")
        }
        Row(spacing: .sm) {
          Avatar("Grace").status(.accent)
          Text("accent")
        }
        Row(spacing: .sm) {
          Avatar("Grace").status(.muted)
          Text("muted")
        }
        Row(spacing: .sm) {
          Avatar("Grace").status(.user)
          Text("user")
        }
      }
    }
  ]
}
