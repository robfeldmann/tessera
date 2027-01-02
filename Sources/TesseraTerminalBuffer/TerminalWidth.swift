import DisplayWidth

private let displayWidth = DisplayWidth()

package func terminalCellWidth(of grapheme: String) -> Int {
  if let width = commonGlyphWidth(of: grapheme) {
    return width
  }

  if isControlGrapheme(grapheme) {
    // The width table counts a bidirectional control and a line separator as one cell.
    return 0
  }

  if isHalfwidthKatakanaSoundMark(grapheme) {
    // Terminals render these marks as spacing halfwidth characters even when width tables
    // vary.
    return 1
  }

  if isDrawnAsNothing(grapheme) {
    return 0
  }

  if let width = symbolWidth(of: grapheme) {
    return width
  }

  return min(displayWidth(grapheme), 2)
}

/// Whether `grapheme` holds a character that a terminal obeys instead of drawing, see
/// `Unicode.Scalar.steersTerminal`. It takes no cell. Each is a grapheme cluster of its own,
/// so it takes no visible character with it.
package func isControlGrapheme(_ grapheme: String) -> Bool {
  grapheme.unicodeScalars.contains(where: \.steersTerminal)
}

extension Unicode.Scalar {
  /// Whether a terminal obeys this scalar instead of drawing it: a C0 or C1 control or
  /// delete, a bidirectional control, or the line or paragraph separator.
  package var steersTerminal: Bool {
    switch value {
    case 0..<0x20, 0x7F...0x9F:
      true
    // The scalars with the Unicode property `Bidi_Control`.
    case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069:
      true
    // LINE SEPARATOR and PARAGRAPH SEPARATOR.
    case 0x2028, 0x2029:
      true
    default:
      false
    }
  }
}

/// The cells `grapheme` takes in a buffer, one or two; `nil` for a control grapheme or a
/// grapheme of no width, which no cell stores.
package func storedCellWidth(of grapheme: String) -> Int? {
  let width = terminalCellWidth(of: grapheme)
  return width > 0 ? width : nil
}

package func isSupportedStoredGrapheme(_ grapheme: String) -> Bool {
  storedCellWidth(of: grapheme) != nil
}

/// The width of a lone ASCII character, box drawing line, or block element, which need no
/// search of the width tables; nil for anything else.
private func commonGlyphWidth(of grapheme: String) -> Int? {
  switch grapheme.utf8.count {
  case 1:
    return grapheme.utf8.first.map { (0x20..<0x7F).contains($0) ? 1 : 0 }
  case 3:
    guard let scalar = grapheme.unicodeScalars.first,
      (0x2500...0x259F).contains(scalar.value)
    else {
      return nil
    }
    return 1
  default:
    return nil
  }
}

private func isHalfwidthKatakanaSoundMark(_ grapheme: String) -> Bool {
  grapheme.unicodeScalars.count == 1
    && (grapheme.unicodeScalars.first == "\u{FF9E}"
      || grapheme.unicodeScalars.first == "\u{FF9F}")
}

/// Whether `grapheme` is one character that takes no cell though the width table counts it:
/// a Hangul vowel or final consonant, which is drawn into the syllable its initial began, or a
/// default ignorable character other than the soft hyphen.
private func isDrawnAsNothing(_ grapheme: String) -> Bool {
  var scalars = grapheme.unicodeScalars.makeIterator()
  guard let scalar = scalars.next(), scalars.next() == nil else {
    return false
  }
  switch scalar.value {
  case 0x00AD:
    return false
  case 0x1160...0x11FF, 0xD7B0...0xD7FF:
    return true
  default:
    return scalar.properties.isDefaultIgnorableCodePoint
  }
}

/// The width of a lone symbol or pictograph, with an optional variation selector; nil for
/// anything else.
///
/// The width table counts every scalar of the symbol and pictograph blocks as two cells, where a terminal draws one
/// cell for a symbol with text presentation (`✓`, `✗`, `★`) and two for one with emoji
/// presentation (`✅`, `⚡`). Emoji presentation is the Unicode property `Emoji_Presentation`;
/// `U+FE0F` after a symbol that has an emoji form selects it, and `U+FE0E` selects the text form.
/// A symbol whose East Asian Width is wide (the trigrams, monograms, digrams, and enclosed
/// ideographs) is two cells without emoji presentation, so the table answers for those.
private func symbolWidth(of grapheme: String) -> Int? {
  var scalars = grapheme.unicodeScalars.makeIterator()
  guard let symbol = scalars.next(), isTextDefaultSymbolBlock(symbol),
    !isWideSymbol(symbol)
  else {
    return nil
  }
  switch scalars.next()?.value {
  case nil:
    return symbol.properties.isEmojiPresentation ? 2 : 1
  case 0xFE0E:
    return scalars.next() == nil ? 1 : nil
  case 0xFE0F:
    guard scalars.next() == nil else {
      return nil
    }
    return symbol.properties.isEmoji ? 2 : 1
  default:
    return nil
  }
}

private func isTextDefaultSymbolBlock(_ scalar: Unicode.Scalar) -> Bool {
  switch scalar.value {
  case 0x2600...0x27BF, 0x2B50...0x2B59, 0x1F000...0x1FAFF:
    // A newer terminal draws the pictographs this Unicode version does not know yet.
    scalar.properties.generalCategory != .unassigned
  default:
    false
  }
}

/// The characters of the symbol blocks that have East Asian Width wide without emoji
/// presentation: the trigrams, monograms, and digrams, and the enclosed ideographs.
private func isWideSymbol(_ scalar: Unicode.Scalar) -> Bool {
  switch scalar.value {
  case 0x2630...0x2637, 0x268A...0x268F, 0x1F200...0x1F2FF:
    true
  default:
    false
  }
}
