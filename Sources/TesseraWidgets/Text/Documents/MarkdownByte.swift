/// The bytes Markdown gives a meaning, and the classes it sorts them into.
enum MarkdownByte {
  static let ampersand = UInt8(ascii: "&")
  static let at = UInt8(ascii: "@")
  static let backslash = UInt8(ascii: "\\")
  static let backtick = UInt8(ascii: "`")
  static let bang = UInt8(ascii: "!")
  static let closeAngle = UInt8(ascii: ">")
  static let closeBracket = UInt8(ascii: "]")
  static let closeParen = UInt8(ascii: ")")
  static let colon = UInt8(ascii: ":")
  static let dash = UInt8(ascii: "-")
  static let dollar = UInt8(ascii: "$")
  static let dot = UInt8(ascii: ".")
  static let doubleQuote = UInt8(ascii: "\"")
  static let equals = UInt8(ascii: "=")
  static let hash = UInt8(ascii: "#")
  static let newline = UInt8(ascii: "\n")
  static let openAngle = UInt8(ascii: "<")
  static let openBracket = UInt8(ascii: "[")
  static let openParen = UInt8(ascii: "(")
  static let pipe = UInt8(ascii: "|")
  static let plus = UInt8(ascii: "+")
  static let semicolon = UInt8(ascii: ";")
  static let singleQuote = UInt8(ascii: "'")
  static let slash = UInt8(ascii: "/")
  static let space = UInt8(ascii: " ")
  static let star = UInt8(ascii: "*")
  static let tab = UInt8(ascii: "\t")
  static let tilde = UInt8(ascii: "~")
  static let underscore = UInt8(ascii: "_")

  static func isBlank(_ byte: UInt8) -> Bool {
    byte == space || byte == tab
  }

  static func isWhitespace(_ byte: UInt8) -> Bool {
    byte == space || (0x09...0x0D).contains(byte)
  }

  static func isDigit(_ byte: UInt8) -> Bool {
    (0x30...0x39).contains(byte)
  }

  static func isLetter(_ byte: UInt8) -> Bool {
    (0x61...0x7A).contains(byte | 0x20)
  }

  static func isAlphanumeric(_ byte: UInt8) -> Bool {
    isLetter(byte) || isDigit(byte)
  }

  static func isHexDigit(_ byte: UInt8) -> Bool {
    isDigit(byte) || (0x61...0x66).contains(byte | 0x20)
  }

  static func isPunctuation(_ byte: UInt8) -> Bool {
    (0x21...0x7E).contains(byte) && !isAlphanumeric(byte)
  }
}

extension Array where Element == UInt8 {
  /// Whether `text` stands at `index`.
  func hasMarkdown(_ text: StaticString, at index: Int) -> Bool {
    let count = text.utf8CodeUnitCount
    guard index >= 0, index + count <= self.count else {
      return false
    }
    let start = text.utf8Start
    for offset in 0..<count where self[index + offset] != start[offset] {
      return false
    }
    return true
  }

  /// `range` without the blanks at its end, and without those at its start.
  func trimmingMarkdownBlanks(_ range: Range<Int>) -> Range<Int> {
    var lower = range.lowerBound
    var upper = range.upperBound
    while upper > lower, MarkdownByte.isWhitespace(self[upper - 1]) {
      upper -= 1
    }
    while lower < upper, MarkdownByte.isWhitespace(self[lower]) {
      lower += 1
    }
    return lower..<upper
  }

  /// Where `text` first stands within `range`.
  func firstMarkdown(_ text: [UInt8], in range: Range<Int>) -> Int? {
    guard range.count >= text.count else {
      return nil
    }
    return (range.lowerBound...range.upperBound - text.count).first { start in
      text.indices.allSatisfy { self[start + $0] == text[$0] }
    }
  }

  /// The first index from `index` on whose byte `isIncluded` turns down.
  func skippingMarkdown(from index: Int, while isIncluded: (UInt8) -> Bool) -> Int {
    var index = index
    while index < count, isIncluded(self[index]) {
      index += 1
    }
    return index
  }
}

/// How text leaves the source for a cell.
enum MarkdownText {
  /// Whether a run of text keeps its lines and tabs, as code does, or is prose on one
  /// line.
  enum Shape {
    case lines
    case prose
  }

  /// The text of `bytes` with each control character read as U+FFFD, or as a space where
  /// it is a tab or a line break in prose.
  static func string(_ bytes: ArraySlice<UInt8>, _ shape: Shape) -> String {
    var previous: UInt8 = 0
    var isClean = true
    for byte in bytes {
      if isControl(byte, after: previous) {
        isClean = false
        break
      }
      previous = byte
    }
    guard !isClean else {
      return String(markdown: bytes)
    }
    var scalars = String.UnicodeScalarView()
    for scalar in String(markdown: bytes).unicodeScalars {
      switch scalar.value {
      case 0x09, 0x0A:
        scalars.append(shape == .lines ? scalar : " ")
      case 0x00..<0x20, 0x7F...0x9F:
        scalars.append("\u{FFFD}")
      default:
        scalars.append(scalar)
      }
    }
    return String(scalars)
  }

  /// Whether `byte` is a control character of ASCII, or ends one of the C1 set after
  /// `previous`.
  private static func isControl(_ byte: UInt8, after previous: UInt8) -> Bool {
    byte < 0x20 || byte == 0x7F || (previous == 0xC2 && (0x80...0x9F).contains(byte))
  }
}

extension StringProtocol {
  /// The text of `bytes`, a part of a string.
  init(markdown bytes: some Collection<UInt8>) {
    self.init(decoding: bytes, as: UTF8.self)
  }
}
