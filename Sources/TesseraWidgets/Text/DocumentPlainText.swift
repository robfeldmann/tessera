import TesseraCore
import TesseraTerminalCore

extension [MarkdownPiece] {
  /// The lines of a plain text as one stretch of prose: a row or more for each, none of it
  /// read as a mark.
  ///
  /// A line ends at a line feed, a carriage return, or both, and the last end starts no
  /// line. A tab moves to the next fourth cell, and any other control character reads as
  /// U+FFFD. The lines between two blank ones are one block, after which the note of a
  /// comment in any of them stands.
  init(plainText source: String) {
    var lines: [MarkdownPageLine] = []
    var block = 0
    var isInBlock = false
    let bytes = source.utf8
    var start = bytes.startIndex
    var offset = 0
    while start != bytes.endIndex {
      let end =
        bytes[start...].firstIndex { $0 == 0x0A || $0 == 0x0D } ?? bytes.endIndex
      let count = bytes.distance(from: start, to: end)
      let (text, origin) = String.plainLine(source[start..<end], at: offset)
      let isBlank = text.allSatisfy { $0 == " " }
      if !isBlank, !isInBlock {
        block += 1
      }
      isInBlock = !isBlank
      lines.append(
        MarkdownPageLine(
          prefix: [],
          runs: text.isEmpty
            ? []
            : [
              MarkdownRun(text: text, look: MarkdownLook(role: .primary), origin: origin)
            ],
          block: isBlank ? nil : block))
      start = end
      offset += count
      if start != bytes.endIndex {
        let ended = bytes[start]
        bytes.formIndex(after: &start)
        offset += 1
        if ended == 0x0D, start != bytes.endIndex, bytes[start] == 0x0A {
          bytes.formIndex(after: &start)
          offset += 1
        }
      }
    }
    self = lines.isEmpty ? [] : [.prose(lines)]
  }
}

extension String {
  /// What `line`, which starts `offset` UTF-8 units into its source, shows, and where each
  /// part of that stands in the source.
  fileprivate static func plainLine(
    _ line: Substring, at offset: Int
  ) -> (text: String, origin: MarkdownOrigin) {
    var origin = MarkdownOrigin(at: offset)
    let length = line.utf8.count
    guard line.unicodeScalars.contains(where: \.isControl) else {
      origin.append(length, from: offset..<offset + length)
      return (String(line), origin)
    }
    var text = ""
    var column = 0
    var place = offset
    // The stretch that shows as it is written, up to the next control character.
    var plain = ""
    func flush() {
      let count = plain.utf8.count
      origin.append(count, from: place - count..<place)
      column += cellWidth(of: plain)
      text += plain
      plain = ""
    }
    for scalar in line.unicodeScalars {
      let width = scalar.utf8.count
      if scalar.isControl {
        flush()
        let shown =
          scalar == "\t" ? String(repeating: " ", count: 4 - column % 4) : "\u{FFFD}"
        origin.append(shown.utf8.count, from: place..<place + width)
        column += cellWidth(of: shown)
        text += shown
      } else {
        plain.unicodeScalars.append(scalar)
      }
      place += width
    }
    flush()
    return (text, origin)
  }
}

extension Unicode.Scalar {
  var isControl: Bool {
    properties.generalCategory == .control
  }
}
