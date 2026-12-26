/// Reads the parts of a link out of the source of a paragraph.
enum MarkdownLinkScanner {
  /// What stands where a part of a link may.
  enum Part<Value> {
    case found(Value, end: Int)
    case missing
    /// The source ends inside the part.
    case unfinished
  }

  /// The most bytes a link's label has.
  private static let longestLabel = 999

  /// The most parentheses a bare destination nests.
  private static let deepestParentheses = 32

  /// The destination and title in the parentheses that open at `start`.
  static func target(
    in bytes: [UInt8],
    from start: Int
  ) -> Part<MarkdownDefinition> {
    var index = bytes.skippingMarkdown(from: start + 1, while: MarkdownByte.isWhitespace)
    var target = MarkdownDefinition(destination: "")
    switch destination(in: bytes, from: index) {
    case .found(let destination, let end):
      target.destination = destination
      index = end
    case .missing:
      return .missing
    case .unfinished:
      return .unfinished
    }
    let blanks = bytes.skippingMarkdown(from: index, while: MarkdownByte.isWhitespace)
    if blanks > index, blanks < bytes.count, bytes[blanks] != MarkdownByte.closeParen {
      switch title(in: bytes, from: blanks) {
      case .found(let title, let end):
        target.title = title
        index = bytes.skippingMarkdown(from: end, while: MarkdownByte.isWhitespace)
      case .missing:
        return .missing
      case .unfinished:
        return .unfinished
      }
    } else {
      index = blanks
    }
    guard index < bytes.count else {
      return .unfinished
    }
    return bytes[index] == MarkdownByte.closeParen
      ? .found(target, end: index + 1) : .missing
  }

  /// The definition of a link reference that starts at `start`, with its label, and the
  /// index of the line after it.
  static func definition(
    in bytes: [UInt8],
    from start: Int
  ) -> (label: String, definition: MarkdownDefinition, end: Int)? {
    guard let label = label(in: bytes, from: start), label.end < bytes.count,
      bytes[label.end] == MarkdownByte.colon
    else {
      return nil
    }
    let target = bytes.skippingMarkdown(
      from: label.end + 1, while: MarkdownByte.isWhitespace)
    guard target < bytes.count,
      case .found(let destination, let destinationEnd) = destination(
        in: bytes, from: target),
      destinationEnd > target
    else {
      return nil
    }
    let blanks = bytes.skippingMarkdown(
      from: destinationEnd, while: MarkdownByte.isWhitespace)
    if blanks > destinationEnd,
      case .found(let title, let end) = title(in: bytes, from: blanks),
      let next = nextLine(in: bytes, after: end)
    {
      return (
        label.text, MarkdownDefinition(destination: destination, title: title), next
      )
    }
    return nextLine(in: bytes, after: destinationEnd).map {
      (label.text, MarkdownDefinition(destination: destination), $0)
    }
  }

  /// The label in the brackets that open at `start`, in the form that compares equal to
  /// every spelling of it.
  static func label(in bytes: [UInt8], from start: Int) -> (text: String, end: Int)? {
    guard start < bytes.count, bytes[start] == MarkdownByte.openBracket else {
      return nil
    }
    let limit = min(bytes.count, start + longestLabel + 2)
    var index = start + 1
    while index < limit, bytes[index] != MarkdownByte.closeBracket {
      guard bytes[index] != MarkdownByte.openBracket else {
        return nil
      }
      index += bytes[index] == MarkdownByte.backslash ? 2 : 1
    }
    guard index < limit, let text = labelText(bytes[start + 1..<index]) else {
      return nil
    }
    return (text, index + 1)
  }

  /// The label `bytes` spell, or `nil` when they are blank or too many.
  static func labelText(_ bytes: ArraySlice<UInt8>) -> String? {
    guard bytes.count <= longestLabel else {
      return nil
    }
    let words = bytes.split(whereSeparator: MarkdownByte.isWhitespace)
    guard !words.isEmpty else {
      return nil
    }
    // Uppercase after lowercase folds letters that only one of the two brings together.
    return String(markdown: Array(words.joined(separator: [MarkdownByte.space])))
      .lowercased().uppercased()
  }

  private static func destination(in bytes: [UInt8], from start: Int) -> Part<String> {
    guard start < bytes.count else {
      return .unfinished
    }
    if bytes[start] == MarkdownByte.openAngle {
      return text(in: bytes, from: start, to: MarkdownByte.closeAngle) {
        $0 == MarkdownByte.openAngle || $0 == MarkdownByte.newline
      }
    }
    var depth = 0
    var index = start
    scan: while index < bytes.count {
      switch bytes[index] {
      case 0...0x20, 0x7F:
        break scan
      case MarkdownByte.backslash
      where index + 1 < bytes.count && MarkdownByte.isPunctuation(bytes[index + 1]):
        index += 1
      case MarkdownByte.openParen:
        depth += 1
        guard depth <= deepestParentheses else {
          return .missing
        }
      case MarkdownByte.closeParen:
        guard depth > 0 else {
          break scan
        }
        depth -= 1
      default:
        break
      }
      index += 1
    }
    guard depth == 0 else {
      return index < bytes.count ? .missing : .unfinished
    }
    return .found(MarkdownEntities.unescaped(bytes, start..<index), end: index)
  }

  private static func title(in bytes: [UInt8], from start: Int) -> Part<String> {
    guard start < bytes.count else {
      return .unfinished
    }
    switch bytes[start] {
    case MarkdownByte.doubleQuote, MarkdownByte.singleQuote:
      return text(in: bytes, from: start, to: bytes[start]) { _ in false }
    case MarkdownByte.openParen:
      return text(in: bytes, from: start, to: MarkdownByte.closeParen) {
        $0 == MarkdownByte.openParen
      }
    default:
      return .missing
    }
  }

  /// The text between the mark at `start` and the next `close`, unless a byte `isBarred`
  /// turns down comes first.
  private static func text(
    in bytes: [UInt8],
    from start: Int,
    to close: UInt8,
    isBarred: (UInt8) -> Bool
  ) -> Part<String> {
    var index = start + 1
    while index < bytes.count {
      let byte = bytes[index]
      if byte == close {
        return .found(
          MarkdownEntities.unescaped(bytes, start + 1..<index), end: index + 1)
      }
      guard !isBarred(byte) else {
        return .missing
      }
      index += byte == MarkdownByte.backslash ? 2 : 1
    }
    return .unfinished
  }

  /// The start of the line after `index`, or `nil` when more than blanks precede it.
  private static func nextLine(in bytes: [UInt8], after index: Int) -> Int? {
    let end = bytes.skippingMarkdown(from: index, while: MarkdownByte.isBlank)
    guard end < bytes.count else {
      return bytes.count
    }
    return bytes[end] == MarkdownByte.newline ? end + 1 : nil
  }
}
