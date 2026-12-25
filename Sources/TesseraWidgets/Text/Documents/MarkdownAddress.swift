extension MarkdownInlineParser {
  private static func isHostByte(_ byte: UInt8) -> Bool {
    MarkdownByte.isAlphanumeric(byte) || byte == MarkdownByte.dash
      || byte == MarkdownByte.dot
      || byte == MarkdownByte.underscore || byte >= 0x80
  }

  /// Whether a byte may stand before the `@` of a mail address in angle brackets.
  private static func isLocalPart(_ byte: UInt8) -> Bool {
    switch byte {
    case MarkdownByte.doubleQuote, MarkdownByte.openParen, MarkdownByte.closeParen,
      UInt8(ascii: ","), MarkdownByte.colon, MarkdownByte.semicolon,
      MarkdownByte.openAngle,
      MarkdownByte.closeAngle, MarkdownByte.at, MarkdownByte.openBracket,
      MarkdownByte.closeBracket, MarkdownByte.backslash:
      false
    default:
      MarkdownByte.isAlphanumeric(byte) || MarkdownByte.isPunctuation(byte)
    }
  }

  private static func isMailByte(_ byte: UInt8) -> Bool {
    MarkdownByte.isAlphanumeric(byte) || byte == MarkdownByte.dash
      || byte == MarkdownByte.dot
      || byte == MarkdownByte.underscore || byte == MarkdownByte.plus
  }

  /// Reads the address or the HTML in the angle brackets that open at `start`.
  mutating func readAngle(at start: Int) -> Int? {
    if let address = angledAddress(at: start) {
      flushText(upTo: start)
      textStart = address.text.lowerBound
      _ = readAddress(address.text, to: address.prefix + string(address.text))
      textStart = address.text.upperBound + 1
      return textStart
    }
    return htmlEnd(from: start).map { read(.html, start..<$0) }
  }

  private mutating func htmlEnd(from start: Int) -> Int? {
    if bytes.hasMarkdown("<!--", at: start) {
      if bytes.hasMarkdown(">", at: start + 4) {
        return start + 5
      }
      if bytes.hasMarkdown("->", at: start + 4) {
        return start + 6
      }
      return end(of: "-->", from: start + 4)
    }
    if bytes.hasMarkdown("<?", at: start) {
      return end(of: "?>", from: start + 2)
    }
    if bytes.hasMarkdown("<![CDATA[", at: start) {
      return end(of: "]]>", from: start + 9)
    }
    if bytes.hasMarkdown("<!", at: start), start + 2 < bytes.count,
      MarkdownByte.isLetter(bytes[start + 2])
    {
      return end(of: ">", from: start + 2)
    }
    return MarkdownHTML.tagEnd(in: bytes, from: start)
  }

  /// The address between the angle bracket at `start` and the next, and what its
  /// destination adds before it.
  private func angledAddress(at start: Int) -> (text: Range<Int>, prefix: String)? {
    let end = bytes.skippingMarkdown(from: start + 1) {
      $0 > 0x20 && $0 != 0x7F && $0 != MarkdownByte.openAngle
        && $0 != MarkdownByte.closeAngle
    }
    guard end < bytes.count, bytes[end] == MarkdownByte.closeAngle, end > start + 1 else {
      return nil
    }
    let text = start + 1..<end
    let schemeEnd = bytes.skippingMarkdown(from: text.lowerBound) {
      MarkdownByte.isAlphanumeric($0) || $0 == MarkdownByte.plus || $0 == MarkdownByte.dot
        || $0 == MarkdownByte.dash
    }
    if bytes[schemeEnd] == MarkdownByte.colon,
      MarkdownByte.isLetter(bytes[text.lowerBound]),
      (2...32).contains(schemeEnd - text.lowerBound)
    {
      return (text, "")
    }
    guard let at = bytes[text].firstIndex(of: MarkdownByte.at), at > text.lowerBound,
      bytes[text.lowerBound..<at].allSatisfy(Self.isLocalPart),
      isHost(at + 1..<end)
    else {
      return nil
    }
    return (text, "mailto:")
  }

  /// Whether `range` is names of letters, digits, and inner dashes, with dots between
  /// them.
  private func isHost(_ range: Range<Int>) -> Bool {
    bytes[range].split(separator: MarkdownByte.dot, omittingEmptySubsequences: false)
      .allSatisfy { name in
        name.count <= 63 && name.first.map(MarkdownByte.isAlphanumeric) == true
          && name.last.map(MarkdownByte.isAlphanumeric) == true
          && name.allSatisfy {
            MarkdownByte.isAlphanumeric($0) || $0 == MarkdownByte.dash
          }
      }
  }

  // MARK: Addresses without marks

  /// Reads a web or file address whose scheme ends at the colon `colon`.
  mutating func readAddress(aroundColon colon: Int) -> Int? {
    guard bytes.hasMarkdown("://", at: colon) else {
      return nil
    }
    var start = colon
    while start > textStart, colon - start < 6, MarkdownByte.isLetter(bytes[start - 1]) {
      start -= 1
    }
    let scheme = string(start..<colon).lowercased()
    guard ["file", "ftp", "http", "https"].contains(scheme), startsWord(at: start) else {
      return nil
    }
    let host = colon + 3
    guard scheme == "file" || (host < bytes.count && Self.isHostByte(bytes[host])) else {
      return nil
    }
    let end = addressEnd(from: host)
    guard end > host else {
      return nil
    }
    return readAddress(start..<end, to: string(start..<end))
  }

  /// Reads a web address that starts with `www.` at `start`.
  mutating func readAddress(atHost start: Int) -> Int? {
    guard bytes.hasMarkdown("www.", at: start), startsWord(at: start) else {
      return nil
    }
    guard start + 4 < bytes.count, Self.isHostByte(bytes[start + 4]) else {
      return nil
    }
    let end = addressEnd(from: start + 4)
    guard end > start + 4 else {
      return nil
    }
    return readAddress(start..<end, to: "http://" + string(start..<end))
  }

  /// Reads a mail address around the `@` at `at`.
  mutating func readAddress(aroundAt at: Int) -> Int? {
    var start = at
    while start > textStart, Self.isMailByte(bytes[start - 1]) {
      start -= 1
    }
    var end = bytes.skippingMarkdown(from: at + 1) {
      MarkdownByte.isAlphanumeric($0) || $0 == MarkdownByte.dash
        || $0 == MarkdownByte.underscore || $0 == MarkdownByte.dot
    }
    while end > at + 1, bytes[end - 1] == MarkdownByte.dot {
      end -= 1
    }
    guard start < at, end > at + 1, MarkdownByte.isAlphanumeric(bytes[end - 1]),
      bytes[at + 1] != MarkdownByte.dot, bytes[at..<end].contains(MarkdownByte.dot)
    else {
      return nil
    }
    return readAddress(start..<end, to: "mailto:" + string(start..<end))
  }

  /// The end of the address that goes on at `start`: up to a blank, and without the
  /// punctuation of the sentence around it.
  private func addressEnd(from start: Int) -> Int {
    let isInBracket = !brackets.isEmpty
    var parentheses = 0
    var end = bytes.skippingMarkdown(from: start) { byte in
      if byte == MarkdownByte.openParen {
        parentheses += 1
      } else if byte == MarkdownByte.closeParen {
        parentheses -= 1
      }
      return !MarkdownByte.isWhitespace(byte) && byte != MarkdownByte.openAngle
        && !(isInBracket && byte == MarkdownByte.closeBracket)
    }
    while end > start {
      switch bytes[end - 1] {
      case MarkdownByte.closeParen:
        guard parentheses < 0 else {
          return end
        }
        parentheses += 1
        end -= 1
      case MarkdownByte.semicolon:
        var name = end - 1
        while name > start, MarkdownByte.isAlphanumeric(bytes[name - 1]) {
          name -= 1
        }
        let isReference = name > start && bytes[name - 1] == MarkdownByte.ampersand
        end = isReference ? name - 1 : end - 1
      case MarkdownByte.bang, MarkdownByte.singleQuote, MarkdownByte.doubleQuote,
        MarkdownByte.star, UInt8(ascii: ","), MarkdownByte.dot, MarkdownByte.colon,
        UInt8(ascii: "?"), MarkdownByte.underscore, MarkdownByte.tilde:
        end -= 1
      default:
        return end
      }
    }
    return end
  }

  /// Whether an address may start at `index`: not inside a word of ASCII letters. Scripts
  /// that put no blank between words have one right after a letter.
  private func startsWord(at index: Int) -> Bool {
    index == 0 || !MarkdownByte.isAlphanumeric(bytes[index - 1])
  }

  private func string(_ range: Range<Int>) -> String {
    MarkdownText.string(bytes[range], .prose)
  }
}
