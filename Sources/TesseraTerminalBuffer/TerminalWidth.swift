import DisplayWidth

private let displayWidth = DisplayWidth()

package func terminalCellWidth(of grapheme: String) -> Int {
  if let width = commonGlyphWidth(of: grapheme) {
    return width
  }

  if isHalfwidthKatakanaSoundMark(grapheme) {
    // Terminals render these marks as spacing halfwidth characters even when width tables
    // vary.
    return 1
  }

  if let width = symbolWidth(of: grapheme) {
    return width
  }

  return min(displayWidth(grapheme), 2)
}

package func isControlGrapheme(_ grapheme: String) -> Bool {
  grapheme.unicodeScalars.contains { scalar in
    scalar == "\t" || scalar.value < 0x20 || (0x80...0x9F).contains(scalar.value)
  }
}

/// The cells `grapheme` takes in a buffer, one or two; `nil` for a control character or a
/// grapheme of no width, which no cell stores.
package func storedCellWidth(of grapheme: String) -> Int? {
  let width: Int
  if let common = commonGlyphWidth(of: grapheme) {
    width = common
  } else if isControlGrapheme(grapheme) {
    return nil
  } else {
    width = terminalCellWidth(of: grapheme)
  }
  return width > 0 ? width : nil
}

package func isPrintableStoredGrapheme(_ grapheme: String) -> Bool {
  !isControlGrapheme(grapheme) && terminalCellWidth(of: grapheme) > 0
}

package func isSupportedStoredGrapheme(_ grapheme: String) -> Bool {
  isPrintableStoredGrapheme(grapheme) && terminalCellWidth(of: grapheme) <= 2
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

/// The width of a lone symbol of Miscellaneous Symbols, Dingbats, or the stars of Miscellaneous
/// Symbols and Arrows, with an optional variation selector; nil for anything else.
///
/// The width table counts every scalar of these blocks as two cells, where a terminal draws one
/// cell for a symbol with text presentation (`✓`, `✗`, `★`) and two for one with emoji
/// presentation (`✅`, `⚡`). Emoji presentation is the Unicode property `Emoji_Presentation`;
/// `U+FE0F` after a symbol that has an emoji form selects it, and `U+FE0E` selects the text form.
/// A symbol whose East Asian Width is wide (the trigrams, monograms, and digrams) is two cells
/// whatever follows it, so the table answers for those.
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
  (0x2600...0x27BF).contains(scalar.value) || (0x2B50...0x2B59).contains(scalar.value)
}

/// The symbols of the blocks that have East Asian Width wide without emoji presentation: the
/// eight trigrams and the six monogram and digram symbols.
private func isWideSymbol(_ scalar: Unicode.Scalar) -> Bool {
  (0x2630...0x2637).contains(scalar.value) || (0x268A...0x268F).contains(scalar.value)
}
