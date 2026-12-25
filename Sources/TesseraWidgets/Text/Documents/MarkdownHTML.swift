/// Where raw HTML starts and ends in Markdown, which keeps it as text.
enum MarkdownHTML {
  /// What ends a block of HTML.
  enum BlockEnd: Sendable {
    case blankLine
    case marker(StaticString)
    /// The closing tag of `pre`, `script`, `style`, or `textarea`.
    case rawTextTag
  }

  /// The tags whose contents are text up to the closing tag.
  private static let rawTextTags: Set<String> = ["pre", "script", "style", "textarea"]

  /// The tags that start a block wherever a line starts with one.
  private static let blockTags: Set<String> = [
    "address", "article", "aside", "base", "basefont", "blockquote", "body", "caption",
    "center", "col", "colgroup", "dd", "details", "dialog", "dir", "div", "dl", "dt",
    "fieldset", "figcaption", "figure", "footer", "form", "frame", "frameset", "h1", "h2",
    "h3", "h4", "h5", "h6", "head", "header", "hr", "html", "iframe", "legend", "li",
    "link", "main", "menu", "menuitem", "nav", "noframes", "ol", "optgroup", "option",
    "p",
    "param", "search", "section", "summary", "table", "tbody", "td", "tfoot", "th",
    "thead", "title", "tr", "track", "ul",
  ]

  /// What ends the block of HTML that starts at `start`, an angle bracket; `nil` when
  /// none starts there. `interrupts` says that the line could go on with a paragraph,
  /// which only some tags end.
  static func blockEnd(
    in bytes: [UInt8],
    from start: Int,
    lineEnd: Int,
    interrupts: Bool
  ) -> BlockEnd? {
    guard start + 1 < lineEnd else {
      return nil
    }
    if bytes.hasMarkdown("<!--", at: start) {
      return .marker("-->")
    }
    if bytes.hasMarkdown("<?", at: start) {
      return .marker("?>")
    }
    if bytes.hasMarkdown("<![CDATA[", at: start) {
      return .marker("]]>")
    }
    if bytes[start + 1] == MarkdownByte.bang {
      return start + 2 < lineEnd && MarkdownByte.isLetter(bytes[start + 2])
        ? .marker(">") : nil
    }
    let isClosing = bytes[start + 1] == MarkdownByte.slash
    let nameStart = start + (isClosing ? 2 : 1)
    var nameEnd = nameStart
    while nameEnd < lineEnd, MarkdownByte.isAlphanumeric(bytes[nameEnd]) {
      nameEnd += 1
    }
    if nameEnd > nameStart, nameEnd - nameStart <= 10 {
      let name = String(markdown: bytes[nameStart..<nameEnd]).lowercased()
      let next = nameEnd < lineEnd ? bytes[nameEnd] : MarkdownByte.space
      let ends = MarkdownByte.isBlank(next) || next == MarkdownByte.closeAngle
      if ends, !isClosing, rawTextTags.contains(name) {
        return .rawTextTag
      }
      let closesItself =
        next == MarkdownByte.slash && nameEnd + 1 < lineEnd
        && bytes[nameEnd + 1] == MarkdownByte.closeAngle
      if ends || closesItself, blockTags.contains(name) {
        return .blankLine
      }
    }
    guard !interrupts, let end = tagEnd(in: bytes, from: start), end <= lineEnd,
      bytes[end..<lineEnd].allSatisfy(MarkdownByte.isBlank)
    else {
      return nil
    }
    return .blankLine
  }

  /// Whether the line `range` holds the end `end`, which is not a blank line.
  static func contains(_ end: BlockEnd, in bytes: [UInt8], _ range: Range<Int>) -> Bool {
    switch end {
    case .blankLine:
      return false
    case .marker(let marker):
      let last = range.upperBound - marker.utf8CodeUnitCount
      return last >= range.lowerBound
        && (range.lowerBound...last).contains { bytes.hasMarkdown(marker, at: $0) }
    case .rawTextTag:
      for index in range where bytes.hasMarkdown("</", at: index) {
        var nameEnd = index + 2
        while nameEnd < range.upperBound, nameEnd - index < 11,
          MarkdownByte.isLetter(bytes[nameEnd])
        {
          nameEnd += 1
        }
        let name = String(markdown: bytes[index + 2..<nameEnd])
        if nameEnd < range.upperBound, bytes[nameEnd] == MarkdownByte.closeAngle,
          rawTextTags.contains(name.lowercased())
        {
          return true
        }
      }
      return false
    }
  }

  /// The index after the opening or closing tag that starts at `start`, an angle bracket.
  static func tagEnd(in bytes: [UInt8], from start: Int) -> Int? {
    var index = start + 1
    let isClosing = index < bytes.count && bytes[index] == MarkdownByte.slash
    if isClosing {
      index += 1
    }
    guard index < bytes.count, MarkdownByte.isLetter(bytes[index]) else {
      return nil
    }
    index = bytes.skippingMarkdown(from: index) {
      MarkdownByte.isAlphanumeric($0) || $0 == MarkdownByte.dash
    }
    while true {
      let blanks = bytes.skippingMarkdown(from: index, while: MarkdownByte.isWhitespace)
      guard !isClosing, blanks > index, blanks < bytes.count,
        MarkdownByte.isLetter(bytes[blanks]) || bytes[blanks] == MarkdownByte.underscore
          || bytes[blanks] == MarkdownByte.colon
      else {
        index = blanks
        break
      }
      guard let end = attributeEnd(in: bytes, from: blanks) else {
        return nil
      }
      index = end
    }
    if !isClosing, index < bytes.count, bytes[index] == MarkdownByte.slash {
      index += 1
    }
    guard index < bytes.count, bytes[index] == MarkdownByte.closeAngle else {
      return nil
    }
    return index + 1
  }

  /// The index after the attribute whose name starts at `start`, with its value.
  private static func attributeEnd(in bytes: [UInt8], from start: Int) -> Int? {
    let nameEnd = bytes.skippingMarkdown(from: start) {
      MarkdownByte.isAlphanumeric($0) || $0 == MarkdownByte.underscore
        || $0 == MarkdownByte.colon || $0 == MarkdownByte.dot || $0 == MarkdownByte.dash
    }
    var index = bytes.skippingMarkdown(from: nameEnd, while: MarkdownByte.isWhitespace)
    guard index < bytes.count, bytes[index] == MarkdownByte.equals else {
      return nameEnd
    }
    index = bytes.skippingMarkdown(from: index + 1, while: MarkdownByte.isWhitespace)
    guard index < bytes.count else {
      return nil
    }
    let quote = bytes[index]
    if quote == MarkdownByte.doubleQuote || quote == MarkdownByte.singleQuote {
      let end = bytes.skippingMarkdown(from: index + 1) { $0 != quote }
      return end < bytes.count ? end + 1 : nil
    }
    let end = bytes.skippingMarkdown(from: index) { byte in
      switch byte {
      case 0...0x20, MarkdownByte.doubleQuote, MarkdownByte.singleQuote,
        MarkdownByte.equals, MarkdownByte.openAngle, MarkdownByte.closeAngle,
        MarkdownByte.backtick:
        false
      default:
        true
      }
    }
    return end > index ? end : nil
  }
}
