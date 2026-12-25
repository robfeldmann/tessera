import TesseraCore

/// Spans a program puts in place of their own text wherever that text stands in prose.
///
/// Of two matches the earlier one counts, and of two that start together the longer. A
/// match lies within one span of plain text; code, formulas, HTML, and descriptions of
/// images keep their text.
package struct MarkdownMarks: Equatable, Sendable {
  fileprivate struct Mark: Equatable {
    var text: [UInt8]
    var span: TextSpan
  }

  /// The marks by the first byte of their text, the longest first.
  private var marks: [UInt8: [Mark]] = [:]

  /// Marks of `spans`. One without text is never found, and of two with the same text the
  /// first is.
  package init(_ spans: [TextSpan]) {
    for span in spans {
      let mark = Mark(text: Array(span.content.utf8), span: span)
      guard let first = mark.text.first else {
        continue
      }
      let index =
        marks[first]?.firstIndex { $0.text.count < mark.text.count } ?? marks[first]?
        .count ?? 0
      marks[first, default: []].insert(mark, at: index)
    }
  }

  /// `document` with the marks in place.
  package func applied(to document: MarkdownDocument) -> MarkdownDocument {
    guard !marks.isEmpty else {
      return document
    }
    var document = document
    document.blocks = document.blocks.map(applied)
    return document
  }

  /// `block` with the marks in place, in the blocks inside it too.
  package func applied(to block: MarkdownBlock) -> MarkdownBlock {
    var block = block
    switch block.content {
    case .callout(let callout, let blocks):
      block.content = .callout(callout, blocks.map(applied))
    case .code, .html, .image, .math, .rule:
      break
    case .heading(let level, let spans):
      block.content = .heading(level: level, applied(to: spans))
    case .list(var list):
      for index in list.items.indices {
        list.items[index].blocks = list.items[index].blocks.map(applied)
      }
      block.content = .list(list)
    case .paragraph(let spans):
      block.content = .paragraph(applied(to: spans))
    case .quote(let blocks):
      block.content = .quote(blocks.map(applied))
    case .table(var table):
      table.header = table.header.map(applied)
      table.rows = table.rows.map { $0.map(applied) }
      block.content = .table(table)
    }
    return block
  }

  private func applied(to cell: MarkdownTable.Cell) -> MarkdownTable.Cell {
    var cell = cell
    cell.spans = applied(to: cell.spans)
    return cell
  }

  /// `spans` with the marks in place, each with the emphasis and the link of the text it
  /// replaces.
  package func applied(to spans: [MarkdownSpan]) -> [MarkdownSpan] {
    guard !marks.isEmpty else {
      return spans
    }
    var applied: [MarkdownSpan] = []
    applied.reserveCapacity(spans.count)
    for span in spans {
      if case .text = span.form {
        append(span, to: &applied)
      } else {
        applied.append(span)
      }
    }
    return applied
  }

  private func append(_ span: MarkdownSpan, to spans: inout [MarkdownSpan]) {
    var text = MarkdownMarkedText(span.text)
    let bytes = text.bytes
    var textStart = 0
    func appendText(upTo end: Int) {
      if end > textStart {
        var rest = span
        rest.text = String(markdown: bytes[textStart..<end])
        rest.origin = span.origin[textStart..<end]
        spans.append(rest)
      }
    }
    var index = 0
    while index < bytes.count {
      guard
        let mark = marks[bytes[index]]?.first(where: { text.holds($0.text, at: index) })
      else {
        index += 1
        continue
      }
      appendText(upTo: index)
      var marked = span
      marked.text = mark.span.content
      marked.form = .mark(mark.span)
      marked.origin = span.origin[index..<index + mark.text.count]
      spans.append(marked)
      index += mark.text.count
      textStart = index
    }
    if textStart == 0 {
      spans.append(span)
    } else {
      appendText(upTo: bytes.count)
    }
  }
}

/// Text that marks are looked for in.
private struct MarkdownMarkedText {
  let bytes: [UInt8]
  private let text: String
  /// Whether a character starts at each byte.
  private lazy var starts: [Bool] = {
    var starts = [Bool](repeating: false, count: bytes.count)
    for index in text.indices {
      starts[text.utf8.distance(from: text.startIndex, to: index)] = true
    }
    return starts
  }()

  init(_ text: String) {
    self.text = text
    bytes = Array(text.utf8)
  }

  /// Whether `mark` stands at `index`, and splits no character.
  mutating func holds(_ mark: [UInt8], at index: Int) -> Bool {
    let end = index + mark.count
    return end <= bytes.count && bytes[index..<end].elementsEqual(mark)
      && isBoundary(index) && isBoundary(end)
  }

  private mutating func isBoundary(_ index: Int) -> Bool {
    guard index > 0, index < bytes.count else {
      return true
    }
    // The text has no carriage return, so characters of ASCII never join.
    return (bytes[index - 1] < 0x80 && bytes[index] < 0x80) || starts[index]
  }
}
