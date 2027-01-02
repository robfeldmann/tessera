import DisplayWidth

private let displayWidth = DisplayWidth()

/// The cells a terminal that clusters graphemes moves its cursor for `grapheme`, up to two.
///
/// A cluster takes the cells of its code points together, so `कि`, `क्ष`, and `ｶﾞ` take two,
/// while a mark or a joiner adds none. A skin tone, and `U+FE0F` after a character that has an
/// emoji form, make it two cells, and `U+FE0E` one. A cluster that starts with a mark that
/// belongs to the character before it takes no cell, so no cell stores it.
package func terminalCellWidth(of grapheme: String) -> Int {
  commonGlyphWidth(of: grapheme) ?? measuredCellWidth(of: grapheme)
}

/// Apart from its caller, so that the text a screen mostly holds pays for none of this.
@inline(never)
private func measuredCellWidth(of grapheme: String) -> Int {
  if isControlGrapheme(grapheme) {
    // The width table counts a bidirectional control and a line separator as one cell.
    return 0
  }

  var scalars = grapheme.unicodeScalars.makeIterator()
  guard let first = scalars.next(), !first.extendsPrevious else {
    return 0
  }
  var width = terminalAdvance(of: first)
  var next = scalars.next()
  // A letter and a mark that compose are sent as the one letter.
  switch (first.value, next?.value) {
  case (0x0B92, 0x0BD7), (0x1B05, 0x1B35), (0x1B07, 0x1B35), (0x1B09, 0x1B35),
    (0x1B0B, 0x1B35),
    (0x1B0D, 0x1B35), (0x1B11, 0x1B35), (0x11382, 0x113C9), (0x1138B, 0x113C2),
    (0x11390, 0x113C9):
    next = scalars.next()
  default:
    break
  }
  switch next?.value {
  case 0xFE0E where first.properties.isEmoji:
    // Past U+1F000 few pictographs with emoji presentation have a text form, and terminals
    // differ on those.
    if first.value < 0x1F000 || !first.properties.isEmojiPresentation {
      width = 1
    }
  case 0xFE0F where first.properties.isEmoji:
    width = 2
  default:
    break
  }
  while width < 2, let scalar = next {
    if !scalar.properties.isEmojiModifier {
      width += terminalAdvance(of: scalar)
    } else if first.properties.isEmojiModifierBase {
      // A skin tone colors the emoji before it, and draws it as an emoji: `☝🏽`.
      width = 2
    }
    next = scalars.next()
  }
  return min(width, 2)
}

/// The cells a terminal moves its cursor for `scalar` when it draws it by itself, which is
/// also what one that does not cluster graphemes moves for it inside a cluster.
package func terminalAdvance(of scalar: Unicode.Scalar) -> Int {
  let properties = scalar.properties
  // The soft hyphen is the one default ignorable character that terminals draw.
  if scalar.steersTerminal || properties.isDefaultIgnorableCodePoint && scalar != "\u{AD}"
  {
    return 0
  }
  switch scalar.value {
  // Hangul vowels and final consonants are drawn into the syllable their initial began.
  case 0x1160...0x11FF, 0xD7B0...0xD7FF:
    return 0
  // The tone marks of Hangul and the reading marks of Vietnamese are wide spacing marks.
  case 0x302E...0x302F, 0x16FF0...0x16FF1:
    return 2
  // The blocks of symbols and pictographs, where the width table counts every character as
  // two cells and a terminal draws two only for emoji presentation and East Asian Width wide.
  case 0x2600...0x27BF, 0x2B50...0x2B59, 0x1F000...0x1FAFF:
    if properties.generalCategory != .unassigned {
      return properties.isEmojiPresentation || isWideSymbol(scalar) ? 2 : 1
    }
  default:
    break
  }
  // A spacing mark takes a cell of its own, which the width table does not count.
  if properties.generalCategory == .spacingMark {
    return 1
  }
  return min(displayWidth(scalar), 2)
}

/// Whether `grapheme` holds a character that a terminal obeys instead of drawing, see
/// `Unicode.Scalar.steersTerminal`. It takes no cell. Each is a grapheme cluster of its own,
/// so it takes no visible character with it.
package func isControlGrapheme(_ grapheme: String) -> Bool {
  grapheme.unicodeScalars.contains(where: \.steersTerminal)
}

extension Unicode.Scalar {
  /// Whether this is a mark that is drawn on the character before it. Some spacing marks,
  /// such as the Burmese vowel `ာ`, are characters of their own.
  fileprivate var extendsPrevious: Bool {
    switch properties.generalCategory {
    case .enclosingMark, .nonspacingMark:
      true
    case .spacingMark:
      "a\(self)".count == 1
    default:
      false
    }
  }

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

/// The width of a lone character of the blocks that most text on a screen comes from, which
/// needs no search of the width tables; nil for anything else.
private func commonGlyphWidth(of grapheme: String) -> Int? {
  var scalars = grapheme.unicodeScalars.makeIterator()
  guard let scalar = scalars.next(), scalars.next() == nil else {
    return nil
  }
  return switch scalar.value {
  case 0x20..<0x7F,
    0xA1...0x02FF,  // Latin
    0x0391...0x03A1, 0x03A3...0x03C9,  // Greek
    0x0400...0x0482, 0x048A...0x052F,  // Cyrillic
    0x2010...0x2027,  // Dashes, quotation marks, bullets, and the ellipsis
    0x2190...0x21FF,  // Arrows
    0x2500...0x259F:  // Box drawing and block elements
    1
  case 0x3041...0x3096, 0x30A1...0x30FA,  // Kana
    0x4E00...0x9FFF,  // CJK ideographs
    0xAC00...0xD7A3:  // Hangul syllables
    2
  case 0x1F300...0x1FAFF where scalar.properties.isEmojiPresentation:
    2
  default:
    nil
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
