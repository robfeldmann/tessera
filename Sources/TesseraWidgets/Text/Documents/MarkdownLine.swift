/// A place in a line of source that counts columns, where a tab reaches to the next
/// multiple of four and may be used up in part.
struct MarkdownLine {
  let start: Int
  /// The index of the line's break, or of the end of the source.
  let end: Int
  /// Whether the source ends before the line does.
  let isPartial: Bool

  /// The index the line has been read to.
  private(set) var index: Int
  private var column = 0
  /// Whether the byte at `index` is a tab whose first columns have been read.
  private var isInsideTab = false

  /// The first index from `index` on that holds no blank, and the columns up to it.
  private(set) var text: Int
  private(set) var indent = 0

  /// Whether only blanks are left.
  var isBlank: Bool {
    text == end
  }

  init(_ bytes: [UInt8], start: Int, end: Int) {
    self.start = start
    self.end = end
    isPartial = end == bytes.count
    index = start
    text = start
    findText(in: bytes)
  }

  /// Reads up to the first byte that is not blank.
  mutating func skipBlanks() {
    index = text
    column += indent
    indent = 0
    isInsideTab = false
  }

  /// Reads `count` bytes, none of them a tab, and the blanks before them.
  mutating func skipMarks(_ count: Int, in bytes: [UInt8]) {
    skipBlanks()
    index += count
    column += count
    text = index
    findText(in: bytes)
  }

  /// Reads up to `count` columns of blanks.
  mutating func skipColumns(_ count: Int, in bytes: [UInt8]) {
    var left = min(count, indent)
    indent -= left
    while left > 0 {
      let width = bytes[index] == MarkdownByte.tab ? 4 - column % 4 : 1
      let used = min(width, left)
      isInsideTab = used < width
      column += used
      left -= used
      if !isInsideTab {
        index += 1
      }
    }
  }

  /// Appends what is left of the line to `text`.
  func appendRest(of bytes: [UInt8], to text: inout [UInt8]) {
    if isInsideTab {
      for _ in 0..<4 - column % 4 {
        text.append(MarkdownByte.space)
      }
    }
    text.append(contentsOf: bytes[(isInsideTab ? index + 1 : index)..<end])
  }

  private mutating func findText(in bytes: [UInt8]) {
    indent = 0
    while text < end, MarkdownByte.isBlank(bytes[text]) {
      indent += bytes[text] == MarkdownByte.tab ? 4 - (column + indent) % 4 : 1
      text += 1
    }
  }
}
