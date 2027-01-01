import Tessera
@_spi(Looks) import TesseraWidgets
import _KindCatalogue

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
        .buttons {
          Button(icon: .plus)
          Button("Send", role: .primary).keyboardShortcut("enter")
        }
        .onSubmit {}
    },
    LooksPage(
      id: "editorMode", \.editorMode, kind: "editor", title: "Mode label",
      sentence:
        "An editor's mode is named in a row under it, "
        + "or at the end of its last row.",
      showsModes: true
    ) {
      EditorModeSample().kindLooksFocused()
    },
  ]
}
