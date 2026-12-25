import InlineSnapshotTesting
import TesseraWidgets

/// Asserts the outline of the document that `source` holds.
func assertOutline(
  _ source: String,
  isGrowing: Bool = false,
  marks: MarkdownMarks = MarkdownMarks([]),
  matches expected: (() -> String)? = nil,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  function: StaticString = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  assertInlineSnapshot(
    of: marks.applied(to: MarkdownDocument(source, isGrowing: isGrowing)).outline,
    as: .lines,
    syntaxDescriptor: InlineSnapshotSyntaxDescriptor(trailingClosureOffset: 0),
    matches: expected,
    fileID: fileID,
    file: file,
    function: function,
    line: line,
    column: column)
}

extension MarkdownDocument {
  /// The document as one line for each block, with its source lines and its spans.
  var outline: String {
    var lines = blocks.flatMap { $0.outline(indent: "") }
    if finishedCount < blocks.count {
      lines.insert("-- provisional", at: finishedCount == 0 ? 0 : finishedLineCount)
    }
    return lines.joined(separator: "\n")
  }

  private var finishedLineCount: Int {
    blocks[..<finishedCount].reduce(0) { $0 + $1.outline(indent: "").count }
  }
}

extension MarkdownBlock {
  func outline(indent: String) -> [String] {
    let start = "\(indent)\(lines.lowerBound)..<\(lines.upperBound)"
    let inner = indent + "  "
    switch content {
    case .callout(let callout, let blocks):
      return ["\(start) callout \(callout)"]
        + blocks.flatMap { $0.outline(indent: inner) }
    case .code(let code):
      let fence = code.fence.map {
        " \($0.marks)\($0.isClosed ? "" : " unclosed") info \($0.info.debugDescription)"
      }
      return ["\(start) code\(fence ?? " indented") \(code.text.debugDescription)"]
    case .heading(let level, let spans):
      return spans.outline(under: "\(start) heading \(level)", indent: inner)
    case .html(let span):
      return ["\(start) html \(span.text.debugDescription)"]
    case .image(let image):
      return ["\(start) \(image.outline)"]
    case .list(let list):
      let kind = list.start.map { "numbered from \($0)" } ?? "bulleted"
      return ["\(start) list \(kind)\(list.isTight ? "" : ", loose")"]
        + list.items.flatMap { item in
          [
            "\(inner)\(item.lines.lowerBound)..<\(item.lines.upperBound) item"
              + (item.task.map { " \($0)" } ?? "")
          ]
            + item.blocks.flatMap { $0.outline(indent: inner + "  ") }
        }
    case .math(let span):
      return ["\(start) math \(span.text.debugDescription)"]
    case .paragraph(let spans):
      return spans.outline(under: "\(start) paragraph", indent: inner)
    case .quote(let blocks):
      return ["\(start) quote"] + blocks.flatMap { $0.outline(indent: inner) }
    case .rule:
      return ["\(start) rule"]
    case .table(let table):
      let alignments = table.alignments.map { $0.map { "\($0)" } ?? "none" }
      return ["\(start) table \(alignments.joined(separator: ", "))"]
        + ([table.header] + table.rows).map { row in
          inner + row.map(\.spans.outline).joined(separator: " | ")
        }
    }
  }
}

extension [MarkdownSpan] {
  /// The spans with their emphasis, form, and link before their text.
  var outline: String {
    map(\.outline).joined(separator: " ")
  }

  /// The only span after `title`, or each on a line of its own below it.
  func outline(under title: String, indent: String) -> [String] {
    count == 1 ? ["\(title): \(outline)"] : [title] + map { indent + $0.outline }
  }
}

extension MarkdownSpan {
  fileprivate var outline: String {
    var marks: [String] = []
    if traits.contains(.emphasis) {
      marks.append("em")
    }
    if traits.contains(.strong) {
      marks.append("strong")
    }
    if traits.contains(.strikethrough) {
      marks.append("struck")
    }
    if let link {
      let kind = link.isAddress ? "address" : "link"
      let title = link.title.map { " \($0.debugDescription)" } ?? ""
      marks.append("\(kind) \(link.number) <\(link.destination ?? "?")\(title)>")
    }
    switch form {
    case .code: marks.append("code")
    case .hardBreak: return "/hard/"
    case .html: marks.append("html")
    case .image(let image): return (marks + [image.outline]).joined(separator: " ")
    case .mark(let span): marks.append("mark(\(span.content))")
    case .math: marks.append("math")
    case .softBreak: return "/soft/"
    case .text: break
    }
    return (marks + [text.debugDescription]).joined(separator: " ")
  }
}

extension MarkdownImage {
  fileprivate var outline: String {
    let title = title.map { " \($0.debugDescription)" } ?? ""
    return "image \(description.debugDescription) <\(source ?? "?")\(title)>"
  }
}
