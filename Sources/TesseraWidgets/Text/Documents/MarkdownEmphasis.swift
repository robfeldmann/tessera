extension MarkdownInlineParser {
  /// What stands beside a run of delimiters.
  private enum Neighbour {
    case blank
    case letter
    case punctuation

    init(_ scalar: Unicode.Scalar?) {
      guard let scalar, !scalar.properties.isWhitespace else {
        self = .blank
        return
      }
      switch scalar.properties.generalCategory {
      case .closePunctuation, .connectorPunctuation, .currencySymbol, .dashPunctuation,
        .finalPunctuation, .initialPunctuation, .mathSymbol, .modifierSymbol,
        .openPunctuation, .otherPunctuation, .otherSymbol:
        self = .punctuation
      default:
        self = .letter
      }
    }
  }

  /// The first delimiter still in the list.
  private var firstDelimiter: Int? {
    var first = lastDelimiter
    while let index = first, let previous = delimiters[index].previous {
      first = previous
    }
    return first
  }

  /// Reads a run of stars, underscores, or tildes, which may open or close emphasis.
  mutating func readDelimiters(at start: Int) -> Int {
    let mark = bytes[start]
    let end = bytes.skippingMarkdown(from: start) { $0 == mark }
    guard mark != MarkdownByte.tilde || end - start == 2 else {
      return end
    }
    let before = Neighbour(scalarBefore(start))
    let after = Neighbour(scalar(at: end))
    let opens = after != .blank && (after == .letter || before != .letter)
    let closes = before != .blank && (before == .letter || after != .letter)
    let isUnderscore = mark == MarkdownByte.underscore
    let canOpen = opens && (!isUnderscore || !closes || before == .punctuation)
    let canClose = closes && (!isUnderscore || !opens || after == .punctuation)
    guard canOpen || canClose else {
      return end
    }
    read(.text, start..<end)
    if let lastDelimiter {
      delimiters[lastDelimiter].next = delimiters.count
    }
    delimiters.append(
      Delimiter(
        piece: pieces.count - 1, mark: mark, unused: end - start, length: end - start,
        canOpen: canOpen, canClose: canClose, previous: lastDelimiter))
    lastDelimiter = delimiters.count - 1
    return end
  }

  /// Pairs the delimiters after `bottom`.
  mutating func matchDelimiters(after bottom: Int?) {
    // The delimiter below which a closer finds no partner, for each kind of closer.
    var floors = [Int](repeating: bottom ?? -1, count: 13)
    var next = bottom.map { delimiters[$0].next } ?? firstDelimiter
    while let closer = next {
      guard delimiters[closer].canClose else {
        next = delimiters[closer].next
        continue
      }
      let floor = floorIndex(of: delimiters[closer])
      var candidate = delimiters[closer].previous
      while let opener = candidate, opener > floors[floor],
        !pairs(delimiters[opener], delimiters[closer])
      {
        candidate = delimiters[opener].previous
      }
      if let opener = candidate, opener > floors[floor] {
        pair(opener, closer)
        if delimiters[closer].unused == 0 {
          next = delimiters[closer].next
          remove(closer)
        }
      } else {
        floors[floor] = delimiters[closer].previous ?? -1
        next = delimiters[closer].next
        if !delimiters[closer].canOpen {
          remove(closer)
        }
      }
    }
  }

  /// Leaves the delimiters after `bottom` as text.
  mutating func dropDelimiters(after bottom: Int?) {
    lastDelimiter = bottom
    if let bottom {
      delimiters[bottom].next = nil
    }
  }

  private func floorIndex(of closer: Delimiter) -> Int {
    guard closer.mark != MarkdownByte.tilde else {
      return 12
    }
    return (closer.mark == MarkdownByte.star ? 0 : 6) + (closer.canOpen ? 3 : 0)
      + closer.length % 3
  }

  /// Whether `opener` starts what `closer` ends. Two runs of which one could do both do
  /// not pair when their lengths add up to a multiple of three, unless each is one.
  private func pairs(_ opener: Delimiter, _ closer: Delimiter) -> Bool {
    guard opener.mark == closer.mark, opener.canOpen else {
      return false
    }
    return !(opener.canClose || closer.canOpen) || closer.mark == MarkdownByte.tilde
      || closer.length.isMultiple(of: 3)
      || !(opener.length + closer.length).isMultiple(of: 3)
  }

  private mutating func pair(_ opener: Int, _ closer: Int) {
    let used = delimiters[opener].unused >= 2 && delimiters[closer].unused >= 2 ? 2 : 1
    let start = delimiters[opener].piece
    let end = delimiters[closer].piece
    let trait = trait(of: delimiters[opener].mark, count: used)
    pieces[start + 1][keyPath: trait] += 1
    pieces[end][keyPath: trait] -= 1
    use(used, of: opener, atEnd: true)
    use(used, of: closer, atEnd: false)
    // Those between the two pair with nothing outside.
    delimiters[opener].next = closer
    delimiters[closer].previous = opener
    if delimiters[opener].unused == 0 {
      remove(opener)
    }
  }

  private func trait(of mark: UInt8, count: Int) -> WritableKeyPath<Piece, Int32> {
    if mark == MarkdownByte.tilde {
      return \.strikethrough
    }
    return count == 2 ? \.strong : \.emphasis
  }

  /// Takes `count` marks from the run, those next to the text the emphasis is on.
  private mutating func use(_ count: Int, of delimiter: Int, atEnd: Bool) {
    delimiters[delimiter].unused -= count
    let piece = delimiters[delimiter].piece
    for range in [\Piece.text, \Piece.source] {
      let marks = pieces[piece][keyPath: range]
      pieces[piece][keyPath: range] =
        atEnd ? marks.dropLast(count) : marks.dropFirst(count)
    }
  }

  private mutating func remove(_ delimiter: Int) {
    let previous = delimiters[delimiter].previous
    let next = delimiters[delimiter].next
    if let previous {
      delimiters[previous].next = next
    }
    if let next {
      delimiters[next].previous = previous
    } else {
      lastDelimiter = previous
    }
  }

  /// Lets the emphasis that is still open reach to the end of the text.
  mutating func reachToEnd() {
    var next = lastDelimiter
    while let index = next {
      let delimiter = delimiters[index]
      next = delimiter.previous
      guard delimiter.canOpen, delimiter.piece + 1 < pieces.count else {
        continue
      }
      if delimiter.mark == MarkdownByte.tilde {
        pieces[delimiter.piece + 1].strikethrough += 1
      } else {
        pieces[delimiter.piece + 1].emphasis += delimiter.unused.isMultiple(of: 2) ? 0 : 1
        pieces[delimiter.piece + 1].strong += delimiter.unused > 1 ? 1 : 0
      }
      use(delimiter.unused, of: index, atEnd: true)
    }
  }

  private func scalarBefore(_ index: Int) -> Unicode.Scalar? {
    var start = index - 1
    while start > 0, bytes[start] & 0xC0 == 0x80 {
      start -= 1
    }
    return start < 0 ? nil : scalar(at: start)
  }

  private func scalar(at index: Int) -> Unicode.Scalar? {
    guard index < bytes.count else {
      return nil
    }
    return String(markdown: bytes[index..<min(index + 4, bytes.count)])
      .unicodeScalars.first
  }
}
