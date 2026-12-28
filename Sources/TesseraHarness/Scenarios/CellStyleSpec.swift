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
      return role == "default" || ProbePalette.names.contains(role) || isIndexed(role)
        ? nil
        : "unknown role `\(role)`; accepted: "
          + ProbePalette.names.sorted().joined(separator: ", ")
    }
    return "unknown style word `\(word)`; accepted: fg=ROLE, bg=ROLE, "
      + attributes.joined(separator: ", ") + ", default"
  }

  /// Whether `name` is `indexed(N)`, a colour of the terminal's own that a program asked
  /// for, which no role names.
  private static func isIndexed(_ name: String) -> Bool {
    guard name.hasPrefix("indexed("), name.hasSuffix(")") else {
      return false
    }
    let digits = name.dropFirst("indexed(".count).dropLast()
    return UInt8(digits).map { String($0) == digits } ?? false
  }

  /// What is wrong with the cell's `style` for `words`, or `nil` when every word holds.
  static func difference(words: [String], style: String) -> String? {
    let actual = Set(style.split(separator: " ").map(String.init))
    if words == ["default"] {
      return actual.isEmpty ? nil : "the cell is styled `\(style)`, not the default"
    }
    let missing = words.filter { $0 != "default" && !holds($0, in: actual) }
    guard !missing.isEmpty else {
      return nil
    }
    return "the cell is `\(style.isEmpty ? "default" : style)`, missing "
      + missing.map { "`\($0)`" }.joined(separator: ", ")
  }

  /// Whether `word` holds for a cell whose words are `actual`.
  ///
  /// A foreground in the terminal's default colour is the role `primary`, which is the default
  /// foreground in every tier, so `fg=primary` and `fg=default` hold for a cell with no
  /// foreground word, and `bg=default` for a cell with no background word.
  static func holds(_ word: String, in actual: Set<String>) -> Bool {
    switch word {
    case "fg=primary": actual.contains(word) || !actual.contains { $0.hasPrefix("fg=") }
    case "fg=default": !actual.contains { $0.hasPrefix("fg=") }
    case "bg=default": !actual.contains { $0.hasPrefix("bg=") }
    default: actual.contains(word)
    }
  }

  /// `words` with the default foreground spelled as no word, for comparing a legend's words
  /// with a cell's.
  static func canonical(_ words: Set<String>) -> Set<String> {
    words.subtracting(["fg=primary", "fg=default", "bg=default"])
  }
}
