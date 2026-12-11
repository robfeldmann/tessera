/// The words of an `expect cell` assertion and of a styled grid's legend: `fg=ROLE`,
/// `bg=ROLE`, and the attributes a cell carries.
///
/// A cell's own style is spelled the way the catalog's styled grids spell it
/// (``ScreenGrid/style(of:palette:)``), so a spec holds when every one of its words is among
/// the cell's. The word `default` stands for a cell with no style at all.
enum CellStyleSpec {
  /// The attribute words.
  static let attributes = [
    "bold", "dim", "italic", "underline", "reverse", "strikethrough",
  ]

  static let underlineStyles = ["double", "curly", "dotted", "dashed"]

  /// Why `word` is not a style word, or `nil` when it is one.
  ///
  /// A colour word names a role, which only the probe theme tells apart, so it is refused
  /// under any other theme.
  static func problem(with word: String, theme: TerminalTheme?) -> String? {
    if word == "default" || attributes.contains(word) {
      return nil
    }
    if word.hasPrefix("underline=") {
      let style = String(word.dropFirst("underline=".count))
      return underlineStyles.contains(style)
        ? nil
        : "unknown underline style `\(style)`; accepted: "
          + underlineStyles.joined(separator: ", ")
    }
    for prefix in ["fg=", "bg=", "underline-color="] where word.hasPrefix(prefix) {
      guard theme == .probe else {
        return
          "`\(word)` names a role, and only `term colors=true theme=probe` gives each "
          + "role a colour of its own"
      }
      let role = String(word.dropFirst(prefix.count))
      return role == "default" || ProbePalette.names.contains(role)
        ? nil
        : "unknown role `\(role)`; accepted: "
          + ProbePalette.names.sorted().joined(separator: ", ")
    }
    return "unknown style word `\(word)`; accepted: fg=ROLE, bg=ROLE, "
      + attributes.joined(separator: ", ") + ", default"
  }

  /// What is wrong with the cell's `style` for `words`, or `nil` when every word holds.
  static func difference(words: [String], style: String) -> String? {
    let actual = Set(style.split(separator: " ").map(String.init))
    if words == ["default"] {
      return actual.isEmpty ? nil : "the cell is styled `\(style)`, not the default"
    }
    let missing = words.filter { !actual.contains($0) && $0 != "default" }
    guard !missing.isEmpty else {
      return nil
    }
    return "the cell is `\(style.isEmpty ? "default" : style)`, missing "
      + missing.map { "`\($0)`" }.joined(separator: ", ")
  }
}
