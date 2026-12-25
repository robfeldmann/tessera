/// Text on its way from the source to a cell: its bytes, and where they came from.
struct MarkdownText {
  /// Whether a run of text keeps its lines and tabs, as code does, or is prose on one
  /// line.
  enum Shape {
    case lines
    case prose
  }

  private(set) var bytes: [UInt8] = []
  private(set) var origin = MarkdownOrigin()

  /// Text without bytes, which would stand at `offset`.
  init(at offset: Int = 0) {
    origin = MarkdownOrigin(at: offset)
  }

  /// The part `range` of `source`.
  init(_ source: [UInt8], _ range: Range<Int>) {
    self.init(at: range.lowerBound)
    append(source, range)
  }

  /// The text of `bytes` with each control character read as U+FFFD, or as a space where
  /// it is a tab or a line break in prose.
  static func string(_ bytes: ArraySlice<UInt8>, _ shape: Shape) -> String {
    let isClean = bytes.indices.allSatisfy { index in
      (shape == .lines || bytes[index] >= 0x20)
        && controlLength(in: bytes, at: index) == 0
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

  /// The number of bytes of the control character at `index`, or 0 when none starts
  /// there. A tab and a line feed are not counted as one.
  private static func controlLength(in bytes: ArraySlice<UInt8>, at index: Int) -> Int {
    let byte = bytes[index]
    guard byte != 0xC2 else {
      let next = index + 1
      return next < bytes.endIndex && (0x80...0x9F).contains(bytes[next]) ? 2 : 0
    }
    let isControl = byte < 0x20 || byte == 0x7F
    return isControl && byte != MarkdownByte.tab && byte != MarkdownByte.newline ? 1 : 0
  }

  /// Adds the part `range` of the source, letter for letter.
  mutating func append(_ source: [UInt8], _ range: Range<Int>) {
    bytes.append(contentsOf: source[range])
    origin.append(range.count, from: range)
  }

  /// Adds `count` times `byte`, which together stand for `source`.
  mutating func append(_ byte: UInt8, count: Int = 1, from source: Range<Int>) {
    bytes.append(contentsOf: repeatElement(byte, count: count))
    origin.append(count, from: source)
  }

  /// Adds `text`, which is or stands for the part `range` of the text `origin` is of.
  mutating func append(
    _ text: ArraySlice<UInt8>, for range: Range<Int>, of origin: MarkdownOrigin
  ) {
    bytes.append(contentsOf: text)
    if text.count == range.count {
      self.origin.append(range, of: origin)
    } else {
      self.origin.append(text.count, from: origin.source(of: range))
    }
  }

  /// Adds the part `range` of `text`.
  mutating func append(_ text: Self, _ range: Range<Int>) {
    append(text.bytes[range], for: range, of: text.origin)
  }

  mutating func removeFirst(_ count: Int) {
    self = self[count..<bytes.count]
  }

  /// The text as a string, as ``string(_:_:)`` makes it, and where its characters came
  /// from.
  func resolved(_ shape: Shape) -> (text: String, origin: MarkdownOrigin) {
    let text = Self.string(bytes[...], shape)
    guard text.utf8.count != bytes.count else {
      return (text, origin)
    }
    var resolved = MarkdownOrigin()
    var start = 0
    var index = 0
    while index < bytes.count {
      let length = Self.controlLength(in: bytes[...], at: index)
      if length > 0 {
        resolved.append(start..<index, of: origin)
        resolved.append(3, from: origin.source(of: index..<index + length))
        start = index + length
      }
      index += max(1, length)
    }
    resolved.append(start..<bytes.count, of: origin)
    return (text, resolved)
  }

  subscript(range: Range<Int>) -> Self {
    var part = Self()
    part.bytes = Array(bytes[range])
    part.origin = origin[range]
    return part
  }
}
