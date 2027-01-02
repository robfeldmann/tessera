import TesseraTerminalANSI
import TesseraTerminalCore
import Testing

@testable import TesseraTerminalBuffer

@Test
func `cell width classifies displayable content`() {
  #expect(Cell(character: "A").width == 1)
  #expect(Cell(content: .grapheme("你")).width == 2)
  #expect(Cell(content: .grapheme("🙂")).width == 2)
  #expect(Cell(content: .grapheme("👨‍👩‍👧")).width == 2)
  #expect(Cell(content: .grapheme("🇺🇸")).width == 2)
  #expect(Cell(content: .grapheme("👍🏽")).width == 2)
  #expect(Cell(content: .grapheme("e\u{0301}")).width == 1)
  #expect(Cell(content: .grapheme("é")).width == 1)
}

@Test
func `cell width handles non text content`() {
  #expect(Cell.blank.width == 1)
  #expect(Cell(content: .continuation).width == 0)
  #expect(Cell(content: .raw(RawTerminalPayload(bytes: [0x1B]))).width == 0)
  let rawCell = Cell(content: .raw(RawTerminalPayload(bytes: [0x1B], declaredWidth: 2)))
  #expect(rawCell.width == 2)
}

@Test
func `a cluster takes the cells of the characters a terminal draws in it`() {
  // A katakana with its sound mark, a Hindi letter with a spacing vowel sign, a conjunct, a
  // Thai vowel written after its letter, and a skin tone on a hand drawn as text.
  for text in ["ｶﾞ", "कि", "क्ष", "กำ", "☝🏽"] {
    #expect(text.count == 1)
    #expect(terminalCellWidth(of: text) == 2, "\(text) is drawn in two cells")
  }
  // Marks that add no cell, a variation selector on a letter, and one on a pictograph that
  // has no text form.
  for text in ["ก็", "a\u{FE0F}", "❤\u{200D}\u{301}"] {
    #expect(terminalCellWidth(of: text) == 1, "\(text) is drawn in one cell")
  }
  #expect(terminalCellWidth(of: "😀\u{FE0E}") == 2)
}

@Test
func `terminal width helper preserves halfwidth katakana sound marks`() {
  #expect(terminalCellWidth(of: "\u{FF9E}") == 1)
  #expect(terminalCellWidth(of: "\u{FF9F}") == 1)
}

@Test
func `terminal width helper rejects isolated zero width and controls`() {
  #expect(terminalCellWidth(of: "\u{0301}") == 0)
  #expect(terminalCellWidth(of: "\u{200D}") == 0)
  #expect(isSupportedStoredGrapheme("\u{0301}") == false)
  #expect(isSupportedStoredGrapheme("\u{200D}") == false)

  #expect(isControlGrapheme("\u{0000}"))
  #expect(isControlGrapheme("\t"))
  #expect(isControlGrapheme("\u{0085}"))
  #expect(isSupportedStoredGrapheme("\t") == false)
}

@Test
func `a character that a terminal draws as nothing takes no cell`() {
  // A Hangul vowel and final consonant by themselves, a filler, a tag, and an invisible
  // operator.
  for text in ["\u{1161}", "\u{11A8}", "\u{3164}", "\u{E0067}", "\u{2062}"] {
    #expect(terminalCellWidth(of: text) == 0, "\(text.debugDescription)")
  }
  #expect(terminalCellWidth(of: "\u{1100}\u{1161}") == 2)
  #expect(terminalCellWidth(of: "\u{AD}") == 1)
}

@Test
func `symbols with text presentation measure one cell and emoji presentation two`() {
  for text in ["✓", "✗", "✔", "✘", "★", "☆", "☐", "☑", "✦", "❯", "☀", "❤", "✂"] {
    #expect(terminalCellWidth(of: text) == 1, "\(text) is drawn in one cell")
  }
  for emoji in ["✅", "❌", "⚡", "☔", "✨", "❗", "⭐", "☕", "✊", "❓"] {
    #expect(terminalCellWidth(of: emoji) == 2, "\(emoji) is drawn in two cells")
  }
}

@Test
func `a pictograph without emoji presentation measures one cell`() {
  for text in ["🕵", "🖐", "🏋", "🏌", "🕴", "🌧", "🀀"] {
    #expect(terminalCellWidth(of: text) == 1, "\(text) is drawn in one cell")
  }
  #expect(terminalCellWidth(of: "🕵\u{FE0F}") == 2)
  for wide in ["😀", "🀄", "🇺", "🈚", "🈂"] {
    #expect(terminalCellWidth(of: wide) == 2, "\(wide) is drawn in two cells")
  }
}

@Test
func `a variation selector picks the presentation of a symbol that has both`() {
  #expect(terminalCellWidth(of: "❤\u{FE0F}") == 2)
  #expect(terminalCellWidth(of: "✔\u{FE0F}") == 2)
  #expect(terminalCellWidth(of: "✓\u{FE0F}") == 1)
  #expect(terminalCellWidth(of: "✅\u{FE0E}") == 1)
  #expect(terminalCellWidth(of: "❤\u{FE0E}") == 1)
}

@Test
func `symbols with wide East Asian Width stay two cells without emoji presentation`() {
  for wide in ["☰", "☱", "☷", "⚊", "⚋", "⚌", "⚍", "⚎", "⚏"] {
    #expect(terminalCellWidth(of: wide) == 2, "\(wide) is drawn in two cells")
    #expect(terminalCellWidth(of: wide + "\u{FE0E}") == 2, "\(wide) with VS15 stays two")
    #expect(terminalCellWidth(of: wide + "\u{FE0F}") == 2, "\(wide) with VS16 stays two")
  }
  // The neighbours of the two runs are text-presentation symbols and measure one cell.
  for narrow in ["☯", "☸", "⚉", "⚐", "☮"] {
    #expect(terminalCellWidth(of: narrow) == 1, "\(narrow) is drawn in one cell")
  }
}

@Test(arguments: [
  "\u{061C}", "\u{200E}", "\u{200F}", "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}",
  "\u{202E}", "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", "\u{2028}", "\u{2029}",
])
func `a bidirectional control or a line separator takes no cell and none stores it`(
  character: String
) {
  #expect(terminalCellWidth(of: character) == 0)
  #expect(storedCellWidth(of: character) == nil)
}

@Test
func `a row closes up over what a terminal would obey and keeps every cluster whole`() {
  var buffer = Buffer(size: TerminalSize(columns: 12, rows: 1))
  // Each override stands where it could take a neighbour with it: after a cluster a joiner
  // holds together, between a joiner cluster and a letter, and after a combining mark.
  buffer.write(
    "👨\u{200D}👩\u{202E}क्\u{200D}ष\u{2028}می\u{200C}\u{200F}e\u{301}\u{2066}z",
    at: TerminalPosition(column: 0, row: 0))

  let drawn = (0..<12).compactMap { column -> String? in
    guard case .grapheme(let glyph) = buffer[0, column].content else {
      return nil
    }
    return glyph
  }
  #expect(drawn == ["👨\u{200D}👩", "क्\u{200D}ष", "م", "ی\u{200C}", "e\u{301}", "z"])
}

@Test
func `a spacing mark that is a character of its own is stored`() {
  // The Burmese vowel sign and the tone marks of this word are Characters by themselves.
  let text = "မြန်မာ"
  var buffer = Buffer(size: TerminalSize(columns: 10, rows: 1))
  buffer.write(text, at: TerminalPosition(column: 0, row: 0))

  let stored = (0..<buffer.size.columns).reduce(into: "") { stored, column in
    if case .grapheme(let grapheme) = buffer[0, column].content {
      stored += grapheme
    }
  }
  #expect(Array(stored.unicodeScalars) == Array(text.unicodeScalars))
}

@Test
func `a lone emoji takes the cells the full lookup gives it`() {
  // A mark of no width after it leaves the shortcut for a lone character.
  for value in UInt32(0x1F300)...0x1FAFF {
    guard let scalar = Unicode.Scalar(value) else { continue }
    let text = String(scalar)
    #expect(
      terminalCellWidth(of: text) == terminalCellWidth(of: text + "\u{200B}"),
      "U+\(String(value, radix: 16, uppercase: true))")
  }
}
