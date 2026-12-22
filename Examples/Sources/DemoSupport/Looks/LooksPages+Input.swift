import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the kinds a person types in.
  static let inputPages: [LooksPage] = [
    LooksPage(
      id: "inputFrame", \.inputFrame, kind: "input", title: "Well or ring",
      sentence:
        "An input is one filled row, or a ring around it that takes two more rows.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Input("api-gateway")
        Input("sk-live-4f9a2c").secret()
      }
    },
    LooksPage(
      id: "inputFocus", \.inputFocus, kind: "input", title: "Focus mark",
      sentence: "The input you type in has a heavy bar at both ends and no fill, "
        + "or keeps its fill and has a bar at its start alone.",
      showsModes: true
    ) {
      Input("api-gateway").kindLooksFocused()
    },
    LooksPage(
      id: "inputDisabled", \.inputDisabled, kind: "input", title: "Disabled",
      sentence: "An input you cannot use stands in brackets with no fill, "
        + "or keeps its fill with its text dimmed. An input at rest is above it.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Input("api-gateway")
        Input("api-gateway").disabled()
      }
    },
    LooksPage(
      id: "inputReveal", \.inputReveal, kind: "input", title: "Show a secret",
      sentence: "What shows a hidden text and hides it again is a word, or an eye icon. "
        + "The first is hidden and the second shown.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Input("sk-live-4f9a2c").secret()
        Input("sk-live-4f9a2c").secret().reveal()
      }
    },
    LooksPage(
      id: "inputLongValue", \.inputLongValue, kind: "input", title: "End of a long text",
      sentence: "A text too long for its input ends in a mark of the cut, "
        + "or at the last letter that fits, as if it were complete."
    ) {
      Input("https://deploy.acme.com/releases/2026-06-03/api-gateway?region=eu-west-1")
        .frame(width: 38)
    },
    LooksPage(
      id: "otpCell", \.otpCell, kind: "otp", title: "Ring or well",
      sentence: "A cell of a one-time code is a ring of its own, three rows tall, "
        + "or a well of one row. The second code has focus.",
      showsModes: true
    ) {
      VStack(alignment: .leading) {
        Otp("481").withoutCursor()
        Otp("481").kindLooksFocused()
      }
    },
  ]
}
