import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  /// The open looks of the editor kind.
  static let editorPages: [LooksPage] = [
    LooksPage(
      id: "editorButtonPlace", \.editorButtonPlace, kind: "editor",
      title: "Where buttons go",
      sentence:
        "An editor's buttons stand in a row under it, or in its last row, "
        + "inside the fill.",
      showsModes: true
    ) {
      Editor(text: "Summarize the failing test")
        .buttons([
          EditorButton("attach", icon: .plus),
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter"),
        ])
        .onSubmit {}
    },
    LooksPage(
      id: "editorMode", \.editorMode, kind: "editor", title: "Mode label",
      sentence:
        "An editor's mode is named in a row under it, "
        + "or at the end of its last row.",
      showsModes: true
    ) {
      Editor(text: "git status").mode("NORMAL").kindLooksFocused()
    },
  ]
}
