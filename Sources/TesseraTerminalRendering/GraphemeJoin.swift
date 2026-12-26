/// Whether a terminal that clusters graphemes would draw `right`, the content of the cell
/// after `left`, as part of `left`'s cluster: whether the two hold no grapheme cluster
/// boundary between them.
///
/// Text in which either side ends or starts in ASCII is not looked at: such a pair joins
/// only when `right` begins with a mark or a modifier, or `left` ends in a prepended mark.
func graphemesMayJoin(_ left: String, _ right: String) -> Bool {
  guard
    let lastByte = left.utf8.last, lastByte >= 0x80,
    let firstByte = right.utf8.first, firstByte >= 0x80,
    let before = left.unicodeScalars.last,
    let after = right.unicodeScalars.first,
    !(before.standsAlone && after.standsAlone)
  else {
    return false
  }
  // A cell holds one cluster, so the two hold one only when the boundary between them is gone.
  return (left + String(after)).count == 1
}

extension Unicode.Scalar {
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
