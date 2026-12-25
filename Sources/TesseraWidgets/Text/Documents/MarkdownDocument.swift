import TesseraLayout

/// Markdown read into blocks, each with its text as spans.
///
/// The dialect is CommonMark 0.31 with GitHub's tables, task lists, strikethrough, and
/// autolinks, callouts, and mathematics. A control character reads as U+FFFD, and a tab
/// in prose as a space; only code, HTML, and formulas that are blocks hold tabs and line
/// breaks. Raw HTML, a formula, and a diagram's fence keep their source. Every source
/// reads as some document; there are no errors.
///
/// Where it departs from CommonMark or GitHub:
/// - quotes and lists nest ``MarkdownBlockParser/deepestNesting`` deep, and marks further
///   in are text;
/// - named character references are those of HTML 4 and `&apos;`, and others stay as
///   written;
/// - `~~` strikes text through and a single `~` does not;
/// - `\(…\)` and `\[…\]` are mathematics, not escaped brackets, and so is `$…$` unless a
///   letter or a digit follows;
/// - a formula of several lines that starts inside another without an end reads as
///   ordinary lines, even when it has an end of its own;
/// - `file://` addresses are links too, an address may follow any character but a letter
///   or a digit of ASCII and may stand inside brackets, its host may hold underscores
///   anywhere, and a `mailto:` before a mail address is no part of the link;
/// - a table row keeps the cells it has, up to the number of columns;
/// - footnotes and front matter have no meaning.
package struct MarkdownDocument: Equatable, Sendable {
  /// The blocks, in order.
  package var blocks: [MarkdownBlock] = []

  /// The number of leading blocks that more source cannot restructure. The blocks after
  /// them are provisional; there are none in a document read whole.
  ///
  /// The text of a finished block changes only when the source defines a link reference
  /// the block names.
  package var finishedCount = 0

  /// Whether the source ends inside fenced code that no fence has closed.
  package var isFenceOpen = false

  /// Every heading in document order, those inside quotes and lists included.
  package var headings: [MarkdownBlock] {
    var headings: [MarkdownBlock] = []
    for block in blocks {
      block.appendHeadings(to: &headings)
    }
    return headings
  }

  /// A document of no blocks.
  package init() {}

  /// The document `source` holds. When `isGrowing`, more source is on its way, and the
  /// end is read as ``MarkdownReader/read(_:isGrowing:)`` says.
  package init(_ source: String, isGrowing: Bool = false) {
    var reader = MarkdownReader()
    reader.read(source, isGrowing: isGrowing)
    self = reader.document
  }
}

/// A block of a Markdown document.
package struct MarkdownBlock: Equatable, Sendable {
  /// What a block holds.
  package enum Content: Equatable, Sendable {
    /// A quote that opens with a callout mark, and what follows the mark.
    case callout(MarkdownCallout, [MarkdownBlock])
    case code(MarkdownCode)
    /// A heading of a level from 1 to 6.
    case heading(level: Int, [MarkdownSpan])
    /// Raw HTML, as written.
    case html(MarkdownSpan)
    /// An image that is a paragraph of its own.
    case image(MarkdownImage)
    case list(MarkdownList)
    /// A displayed formula as written, its delimiters included.
    case math(MarkdownSpan)
    case paragraph([MarkdownSpan])
    case quote([MarkdownBlock])
    case rule
    case table(MarkdownTable)
  }

  package var content: Content

  /// The source lines the block came from, counted from 0, without the blank lines after
  /// it.
  package var lines: Range<Int>

  package init(_ content: Content, lines: Range<Int>) {
    self.content = content
    self.lines = lines
  }

  fileprivate func appendHeadings(to headings: inout [Self]) {
    switch content {
    case .heading:
      headings.append(self)
    case .callout(_, let blocks), .quote(let blocks):
      for block in blocks {
        block.appendHeadings(to: &headings)
      }
    case .list(let list):
      for item in list.items {
        for block in item.blocks {
          block.appendHeadings(to: &headings)
        }
      }
    case .code, .html, .image, .math, .paragraph, .rule, .table:
      break
    }
  }
}

/// What a callout is for: the word of its mark, as in `[!NOTE]`.
package enum MarkdownCallout: String, Equatable, Sendable {
  case caution
  case important
  case note
  case tip
  case warning
}

/// A block of code.
package struct MarkdownCode: Equatable, Sendable {
  /// The lines around fenced code.
  package struct Fence: Equatable, Sendable {
    /// The opening marks, such as three backticks.
    package var marks: String
    /// The rest of the opening line, such as a language.
    package var info: String
    /// Whether a closing fence ends the code.
    package var isClosed: Bool

    package init(marks: String = "```", info: String = "", isClosed: Bool = true) {
      self.marks = marks
      self.info = info
      self.isClosed = isClosed
    }
  }

  /// The code without its last line break. Its first line is the block's first source
  /// line, or the one after it inside a fence.
  package var text: String

  /// The fence, or `nil` for indented code.
  package var fence: Fence?

  /// Where the text came from.
  package var origin: MarkdownOrigin

  /// The first word of the fence's info, as written.
  package var language: String? {
    fence?.info.split(separator: " ", maxSplits: 1).first.map(String.init)
  }

  package init(
    _ text: String, fence: Fence?, origin: MarkdownOrigin = MarkdownOrigin()
  ) {
    self.text = text
    self.fence = fence
    self.origin = origin
  }
}

/// An image, which the document names and does not hold.
package struct MarkdownImage: Equatable, Sendable {
  /// The words that stand for the image.
  package var description: String
  /// Where the image is, or `nil` while its address is still arriving.
  package var source: String?
  package var title: String?
  /// Where the description came from.
  package var origin: MarkdownOrigin

  package init(
    description: String,
    source: String?,
    title: String? = nil,
    origin: MarkdownOrigin = MarkdownOrigin()
  ) {
    self.description = description
    self.source = source
    self.title = title
    self.origin = origin
  }
}

/// A numbered or bulleted list.
package struct MarkdownList: Equatable, Sendable {
  /// An entry of a list.
  package struct Item: Equatable, Sendable {
    package var blocks: [MarkdownBlock]
    /// Whether the item's box is ticked, for an item that has one.
    package var task: Task?
    /// The source lines the item came from, counted from 0.
    package var lines: Range<Int>

    package init(_ blocks: [MarkdownBlock], task: Task? = nil, lines: Range<Int>) {
      self.blocks = blocks
      self.task = task
      self.lines = lines
    }
  }

  /// The box of a task.
  package enum Task: Equatable, Sendable {
    case done
    case open
  }

  package var items: [Item]
  /// The first item's number, or `nil` for a bulleted list.
  package var start: Int?
  /// Whether no blank line parts the items or the blocks in them.
  package var isTight: Bool

  package init(_ items: [Item], start: Int? = nil, isTight: Bool = true) {
    self.items = items
    self.start = start
    self.isTight = isTight
  }
}

/// A table.
///
/// Its header is on the block's first source line, and row `n` is `n + 2` lines further
/// on.
package struct MarkdownTable: Equatable, Sendable {
  /// The text of one cell.
  package struct Cell: Equatable, Sendable {
    package var spans: [MarkdownSpan]

    /// The severity the cell names when that word is all it was read with. Marks in its
    /// text do not change it.
    package let severity: Severity?

    package init(_ spans: [MarkdownSpan]) {
      self.spans = spans
      guard spans.count == 1, spans[0].form == .text, spans[0].text.utf8.count <= 6 else {
        severity = nil
        return
      }
      severity = Severity(rawValue: spans[0].text.lowercased())
    }
  }

  /// How grave a row of a table is.
  package enum Severity: String, Equatable, Sendable {
    case high
    case low
    case medium
  }

  /// The alignment of each column, `nil` where the source asks for none.
  package var alignments: [HorizontalAlignment?]
  /// The cells of the header, one for each column.
  package var header: [Cell]
  /// The cells of each row, at most one for each column.
  package var rows: [[Cell]]

  package init(alignments: [HorizontalAlignment?], header: [Cell], rows: [[Cell]]) {
    self.alignments = alignments
    self.header = header
    self.rows = rows
  }
}
