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
      table.header = table.header.map { MarkdownTable.Cell(applied(to: $0.spans)) }
      table.rows = table.rows.map { row in
        row.map { MarkdownTable.Cell(applied(to: $0.spans)) }
      }
      block.content = .table(table)
    }
    return block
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
    let bytes = Array(span.text.utf8)
    var textStart = 0
    func appendText(upTo end: Int) {
      if end > textStart {
        var text = span
        text.text = String(markdown: bytes[textStart..<end])
        spans.append(text)
      }
    }
    var index = 0
    while index < bytes.count {
      guard
        let mark = marks[bytes[index]]?.first(where: { $0.stands(in: bytes, at: index) })
      else {
        index += 1
        continue
      }
      appendText(upTo: index)
      var marked = span
      marked.text = mark.span.content
      marked.form = .mark(mark.span)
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

extension MarkdownMarks.Mark {
  /// Whether the mark's text stands at `index`, and its last character ends with it.
  fileprivate func stands(in bytes: [UInt8], at index: Int) -> Bool {
    let end = index + text.count
    guard end <= bytes.count, bytes[index..<end].elementsEqual(text) else {
      return false
    }
    guard end < bytes.count, bytes[end] >= 0x80 else {
      return true
    }
    let next = String(markdown: bytes[end..<min(end + 4, bytes.count)])
      .unicodeScalars.first
    return next?.properties.isGraphemeExtend != true && next != "\u{200D}"
  }
}
