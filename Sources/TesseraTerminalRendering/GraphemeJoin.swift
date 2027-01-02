import TesseraTerminalBuffer

/// Whether a terminal that clusters graphemes would draw `right`, the content of the cell
/// after `left`, as part of `left`'s cluster: whether the two hold no grapheme cluster
/// boundary between them.
///
/// A `right` that starts in ASCII is not looked at: it would join only a `left` that ends in a
/// prepended mark. An ASCII `left` is, as a sound mark or a vowel sign joins it, though no
/// skin tone is taken to: no ASCII character is the base of one.
func graphemesMayJoin(_ left: String, _ right: String) -> Bool {
  guard
    !(right.isBoxDrawing && left.isBoxDrawing),
    let firstByte = right.utf8.first, firstByte >= 0x80,
    let before = left.unicodeScalars.last,
    let after = right.unicodeScalars.first,
    !((before.isASCII || before.standsAlone) && after.standsAlone),
    !(before.isASCII && after.isSkinTone)
  else {
    return false
  }
  // Terminals such as Ghostty drop a `U+FE0F` that changes nothing, and join across it.
  if before == "\u{FE0F}" {
    var left = left.unicodeScalars
    left.removeLast()
    return graphemesMayJoin(String(left), right)
  }
  // Terminals that follow Unicode 16 or later join a letter to the virama before it in more
  // scripts than Swift does: Khmer, Javanese, and Balinese among them. Marks may stand
  // between the virama and the end of the cell.
  // So too a letter to a prepended mark newer than the ones Swift knows.
  if after.properties.isAlphabetic, endsStacking(left) {
    return true
  }
  // A cell holds one cluster, so the two hold one only when the boundary between them is gone.
  return (left + String(after)).count == 1
}

/// Whether `text` ends in a joining virama or a prepended mark, or in one and the marks and
/// joiners after it.
private func endsStacking(_ text: String) -> Bool {
  for scalar in text.unicodeScalars.reversed() {
    if scalar.isJoiningVirama || scalar.isPrependedMark {
      return true
    }
    switch scalar.properties.generalCategory {
    case .nonspacingMark, .spacingMark, .format:
      continue
    default:
      return false
    }
  }
  return false
}

/// The farthest a terminal may move its cursor for `grapheme`, which the buffer gives `width`
/// cells, if terminals differ on where it ends up; `nil` if they agree on `width`.
///
/// They differ on a skin tone after a character that takes none, which some draw apart; on
/// `U+FE0E` after an emoji that stays two cells, which some draw in one; on `U+2E3A` and
/// `U+2E3B`, which some draw wide; on a prepended mark, which some draw in a cell of its own;
/// and on a Kirat Rai vowel sign, which some draw into the character before it.
@inline(__always)
func uncertainAdvance(of grapheme: String, width: Int) -> Int? {
  let utf8 = grapheme.utf8
  // Text of one or two bytes, box drawing, and ideographs are answered from the bytes alone.
  // `U+2E3A` and `U+2E3B` are the only such characters of three bytes.
  let count = utf8.count
  if count < 3 || count == 3 && (utf8.first != 0xE2 || utf8.dropFirst().first != 0xB8) {
    return nil
  }
  // Nor do terminals differ on one pictograph.
  if count == 4, let scalar = grapheme.unicodeScalars.first,
    (0x1F000...0x1FAFF).contains(scalar.value)
  {
    return nil
  }
  return measuredUncertainAdvance(of: grapheme, width: width)
}

@inline(never)
private func measuredUncertainAdvance(of grapheme: String, width: Int) -> Int? {
  var isUncertain = false
  var farthest = width
  // A terminal that draws prepended marks apart gives each a cell before the rest.
  let prepended = grapheme.unicodeScalars.prefix(while: \.isPrependedMark)
  if !prepended.isEmpty {
    let rest = grapheme.unicodeScalars[prepended.endIndex...]
    let apart = prepended.count + terminalCellWidth(of: String(rest))
    // A selector after the mark may narrow or widen either.
    let isSelected = rest.contains { $0.value == 0xFE0E || $0.value == 0xFE0F }
    // Several marks with nothing else are one cell to some terminals.
    if apart != width || prepended.count > 1 || isSelected {
      isUncertain = true
      farthest = max(apart, width + 1)
    }
  }
  var previous: Unicode.Scalar?
  for (index, scalar) in grapheme.unicodeScalars.enumerated() {
    switch scalar.value {
    case 0x2E3A, 0x2E3B:
      // What follows is drawn past it, beyond the two cells a buffer counts at most.
      isUncertain = true
      farthest = max(farthest, 2 * grapheme.unicodeScalars.count)
    case 0x16D63, 0x16D67...0x16D6A:
      isUncertain = true
    case 0xFE0E:
      // Past the second place, after a joiner, some terminals narrow the whole cluster.
      if index > 1
        || previous.map({ $0.value >= 0x1F000 && $0.properties.isEmojiPresentation })
          == true
      {
        isUncertain = true
      }
    case 0x1F3FB...0x1F3FF:
      if let previous, !previous.properties.isEmojiModifierBase {
        // What follows the tone may be drawn apart too.
        isUncertain = true
        farthest = max(farthest, 2 * grapheme.unicodeScalars.count)
      }
    default:
      break
    }
    previous = scalar
  }
  return isUncertain ? farthest : nil
}

extension Unicode.Scalar {
  /// The viramas with the Unicode property `Indic_Conjunct_Break=Linker`, which join the
  /// letter after them. The canonical combining class of a virama also matches those that
  /// never do, such as the Burmese asat and the Tamil pulli, after which each letter would
  /// be sent apart for nothing.
  fileprivate var isJoiningVirama: Bool {
    switch value {
    case 0x094D, 0x09CD, 0x0ACD, 0x0B4D, 0x0C4D, 0x0D4D, 0x1039, 0x17D2, 0x1A60, 0x1B44,
      0x1BAB,
      0xA9C0, 0xAAF6, 0x10A3F, 0x11133, 0x113D0, 0x1193E, 0x11A47, 0x11A99, 0x11F42:
      true
    default:
      false
    }
  }

  /// Whether UAX #29 joins this to the character after it, as Arabic number signs.
  fileprivate var isPrependedMark: Bool {
    switch value {
    case 0x0600...0x0605, 0x06DD, 0x070F, 0x0890...0x0891, 0x08E2, 0x0D4E, 0x110BD,
      0x110CD,
      0x111C2...0x111C3, 0x113D1, 0x1193F, 0x11941, 0x11A3A, 0x11A84...0x11A89, 0x11D46,
      0x11F02:
      true
    default:
      false
    }
  }

  var isSkinTone: Bool {
    (0x1F3FB...0x1F3FF).contains(value)
  }

  /// Whether this is in one of the large blocks of letters and symbols that no grapheme
  /// cluster rule joins to another of their kind, which spares most text that is not
  /// ASCII the comparison of the two cells.
  var standsAlone: Bool {
    switch value {
    case 0x00A1...0x02FF,  // Latin
      0x0370...0x0482,  // Greek and Cyrillic
      0x048A...0x052F,
      0x2500...0x259F,  // Box drawing and block elements
      0x3000...0x3029,  // CJK punctuation
      0x3041...0x3096,  // Hiragana
      0x30A0...0x30FF,  // Katakana
      0x3400...0x4DBF,  // CJK ideographs
      0x4E00...0x9FFF,
      0xAC00...0xD7A3,  // Hangul syllables, which join only jamo
      0xFF01...0xFF60,  // Fullwidth forms
      0x1F300...0x1F3FA,  // Pictographs and emoticons, without the skin tones
      0x1F400...0x1F64F:
      true
    default:
      false
    }
  }
}

extension String {
  /// Whether this is one box drawing line, block element, or geometric shape, `U+2500` to
  /// `U+25BF`, told from its bytes alone: borders and bars fill much of a screen.
  var isBoxDrawing: Bool {
    var utf8 = utf8.makeIterator()
    guard utf8.next() == 0xE2, let second = utf8.next(), (0x94...0x96).contains(second)
    else {
      return false
    }
    return utf8.next() != nil && utf8.next() == nil
  }
}
