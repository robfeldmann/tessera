extension MarkdownInlineParser {
  mutating func openBracket(at start: Int, isImage: Bool) -> Int {
    let end = read(.text, start..<start + (isImage ? 2 : 1))
    if !brackets.isEmpty {
      brackets[brackets.count - 1].hasBracket = true
    }
    brackets.append(
      Bracket(
        piece: pieces.count - 1, start: end, isImage: isImage, delimiter: lastDelimiter))
    return end
  }

  /// Reads a closing bracket, and what follows it when that makes a link or an image of
  /// the text since the bracket that opened it.
  mutating func closeBracket(at start: Int) -> Int? {
    guard let opener = brackets.popLast() else {
      return nil
    }
    let isSpent = brackets.count < spentBracketCount
    spentBracketCount = min(spentBracketCount, brackets.count)
    guard opener.isImage || !isSpent, let target = target(after: start, of: opener) else {
      return nil
    }
    flushText(upTo: start)
    matchDelimiters(after: opener.delimiter)
    dropDelimiters(after: opener.delimiter)
    // The marks go, and the pieces between them are what the target covers.
    pieces[opener.piece].text = 0..<0
    pieces[opener.piece].target = targets.count
    targets.append(
      Target(
        end: pieces.count, destination: target.definition?.destination,
        title: target.definition?.title, isImage: opener.isImage))
    if !opener.isImage {
      spentBracketCount = brackets.count
    }
    textStart = target.end
    return target.end
  }

  /// Where the text between `opener` and the bracket at `close` leads, and the index
  /// after that; no definition when the source ends inside it.
  private mutating func target(
    after close: Int,
    of opener: Bracket
  ) -> (definition: MarkdownDefinition?, end: Int)? {
    let next = close + 1
    if next < bytes.count, bytes[next] == MarkdownByte.openParen {
      switch MarkdownLinkScanner.target(in: bytes, from: next) {
      case .found(let definition, let end):
        return (definition, end)
      case .unfinished where isOpen:
        return (nil, bytes.count)
      case .missing, .unfinished:
        break
      }
    }
    if let label = MarkdownLinkScanner.label(in: bytes, from: next) {
      return definition(label.text).map { ($0, label.end) }
    }
    guard !opener.hasBracket,
      let label = MarkdownLinkScanner.labelText(bytes[opener.start..<close])
    else {
      return nil
    }
    let end = bytes.hasMarkdown("[]", at: next) ? next + 2 : next
    return definition(label).map { ($0, end) }
  }

  private mutating func definition(_ label: String) -> MarkdownDefinition? {
    if let definition = definitions[label] {
      return definition
    }
    missing.insert(label)
    return nil
  }
}
