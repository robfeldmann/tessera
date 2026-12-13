@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension LooksPages {
  static let kbdPages: [LooksPage] = [
    LooksPage(
      id: "kbdAsciiWords", \.kbdAsciiWords, kind: "kbd", title: "Key names in ASCII",
      sentence: "Without symbols a key is named by a short word, or by its full name.",
      drawing: .ascii
    ) {
      Col(spacing: .none) {
        Kbd("ctrl", "backspace")
        Kbd("cmd", "delete")
        Kbd("pageup", "pagedown")
      }
    }
  ]
}
