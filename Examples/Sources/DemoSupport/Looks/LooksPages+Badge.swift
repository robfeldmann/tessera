@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let badgePages: [LooksPage] = [
    LooksPage(
      id: "badgeFill", \.badgeFill, kind: "badge", title: "Solid or tinted badges",
      sentence:
        "Most badge colours fill in solid and a few are tinted, or every one is tinted. Without colour, solid badges are bold and tinted ones are not.",
      showsModes: true
    ) {
      Col(spacing: .none) {
        Row(spacing: .sm) {
          Badge("accent").tone(.accent)
          Badge("info").tone(.info)
          Badge("success").tone(.success)
        }
        Row(spacing: .sm) {
          Badge("warning").tone(.warning)
          Badge("error").tone(.error)
        }
        Row(spacing: .sm) {
          Badge("pending").tone(.pending)
          Badge("muted").tone(.muted)
          Badge("user").tone(.user)
          Badge("neutral").tone(.neutral)
        }
      }
    },
    LooksPage(
      id: "badgeNeutral", \.badgeNeutral, kind: "badge", title: "Plain badge colour",
      sentence:
        "A badge with no colour of its own fills bright, or in a quiet grey. Without colour, the two draw alike."
    ) {
      Row(spacing: .sm) {
        Badge("plain")
        Badge("neutral").tone(.neutral)
        Badge("accent").tone(.accent)
        Badge("info").tone(.info)
      }
    },
  ]
}
