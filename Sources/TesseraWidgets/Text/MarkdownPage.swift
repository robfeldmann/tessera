import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer

/// Markdown made ready to draw: the source read once, its marks put in place, and its
/// blocks flattened into pieces whose rows need only a width.
///
/// A page is what one source and one set of marks give, so two pages are equal only when
/// they are the same one.
package final class MarkdownPage: Equatable, Sendable {
  let source: String
  let marks: Spans?
  let words: Wording.Markdown
  let pieces: [MarkdownPiece]

  init(_ source: String, marks: Spans?, words: Wording.Markdown) {
    self.source = source
    self.marks = marks
    self.words = words
    pieces = [MarkdownPiece](
      MarkdownMarks(marks?.runs ?? []).applied(to: MarkdownDocument(source)),
      words: words)
  }

  package static func == (lhs: MarkdownPage, rhs: MarkdownPage) -> Bool {
    lhs === rhs
  }
}

/// A part of a page that draws itself: a stretch of prose, a block of code, or a table.
///
/// The `block` of a part, as of a line of prose, is the number of the paragraph, heading or
/// other innermost block it belongs to, counted from 1 through the document.
enum MarkdownPiece: Equatable, Sendable {
  case code(MarkdownCode, prefix: [MarkdownPrefix], block: Int)
  case prose([MarkdownPageLine])
  case table(MarkdownGrid, prefix: [MarkdownPrefix], block: Int)
}

extension [MarkdownPiece] {
  /// The pieces of the blocks of `document`.
  init(_ document: MarkdownDocument, words: Wording.Markdown = Wording.Markdown()) {
    var builder = MarkdownPageBuilder(words: words)
    builder.blocks(document.blocks, look: MarkdownLook(role: .primary))
    builder.flush()
    self = builder.pieces
  }
}

/// A source line of prose, a rule, or the blank row between two blocks.
struct MarkdownPageLine: Equatable, Sendable {
  /// What stands before the text on the line's first row.
  var prefix: [MarkdownPrefix]
  var runs: [MarkdownRun] = []
  var isRule = false
  /// The block the line belongs to; `nil` for the blank row between two.
  var block: Int?
  var isHeading = false
}

/// A stretch of text in one look.
struct MarkdownRun: Equatable, Sendable {
  var text: String
  var look: MarkdownLook
  /// Where the text stands in the source; `nil` for what the drawing adds to it, such as
  /// the address after a link.
  var origin: MarkdownOrigin?
}

/// What a run of Markdown text looks like, before the theme is known.
struct MarkdownLook: Equatable, Sendable {
  var role: StyleRole
  var attributes: TextAttributes = []
  var isCode = false
  var isLink = false
  var hyperlink: Hyperlink?
  /// The span a program put in place of the text, whose own look goes over this one.
  var mark: TextSpan?

  func style(in roles: StyleRoles) -> Style {
    var style = roles[role]
    style.attributes.formUnion(attributes)
    if isCode {
      style = style.merging(SpanLook(role: .warning, fill: .surface).style(in: roles))
    }
    if isLink {
      style.underlineStyle = .single
      style.hyperlink = hyperlink
    }
    if let mark {
      style = style.merging(mark.resolvedStyle(in: roles))
    }
    return style
  }
}

/// A piece of what stands before a row: a container's rail or indent, or the mark of an
/// item, a heading or a callout, which only the first row of its block shows.
struct MarkdownPrefix: Equatable, Sendable {
  enum Mark: Equatable, Sendable {
    case blank(Int)
    case box(isDone: Bool)
    case callout(isWarning: Bool)
    case marker(String, StyleRole)
    case rail(StyleRole)
  }

  var mark: Mark
  /// Whether the mark has been shown, so that its cells are blank. A rail is never spent.
  var isSpent = false

  /// The prefix of the rows after this one.
  var continued: Self {
    switch mark {
    case .blank, .rail: self
    case .box, .callout, .marker: Self(mark: mark, isSpent: true)
    }
  }

  /// What the part writes in `charset`: blank cells once it is spent.
  func text(in charset: Charset) -> String {
    let text: String =
      switch mark {
      case .blank(let cells): String(repeating: " ", count: cells)
      case .box(let isDone):
        (isDone ? GlyphMark.checkboxOn : .checkboxOff).glyph(in: charset).text + " "
      case .callout(let isWarning):
        (isWarning ? IconName.warning : .info).glyph(in: charset).beforeLabel
      case .marker(let marker, _): marker + " "
      case .rail: GlyphMark.rail.glyph(in: charset).text + " "
      }
    return isSpent ? String(repeating: " ", count: cellWidth(of: text)) : text
  }

  func style(in roles: StyleRoles) -> Style {
    if isSpent {
      return Style()
    }
    switch mark {
    case .blank:
      return Style()
    case .box(let isDone):
      var style = roles[isDone ? .accent : .secondary]
      if isDone {
        style.attributes.insert(.bold)
      }
      return style
    case .callout(let isWarning):
      return roles[isWarning ? .warning : .info]
    case .marker(_, let role), .rail(let role):
      return roles[role]
    }
  }
}

extension [MarkdownPrefix] {
  func cells(in charset: Charset) -> Int {
    reduce(0) { $0 + cellWidth(of: $1.text(in: charset)) }
  }

  /// The innermost parts that take no more than `room` cells together.
  func fitting(_ room: Int, in charset: Charset) -> Self {
    var total = 0
    var first = endIndex
    while first > startIndex {
      total += cellWidth(of: self[first - 1].text(in: charset))
      guard total <= room else {
        break
      }
      first -= 1
    }
    return first == startIndex ? self : Array(self[first...])
  }
}

/// A table's cells as they are drawn, with what each column needs.
struct MarkdownGrid: Equatable, Sendable {
  struct Cell: Equatable, Sendable {
    var runs: [MarkdownRun]
    /// The tone of the badge a severity word is drawn as.
    var badge: Tone?

    var width: Int {
      runs.reduce(badge == nil ? 0 : 2) { $0 + cellWidth(of: $1.text) }
    }
  }

  /// The least cells of text a column is shortened to, about three words a line, and the
  /// most a long word can ask to be kept whole.
  private static let leastColumn = 16
  private static let longestKeptWord = 20

  var alignments: [HorizontalAlignment]
  /// The header, then the rows, each with a cell for every column.
  var rows: [[Cell]]
  /// The cells of text each column takes at its natural width.
  private var natural: [Int]
  /// The cells of text each column is shortened to before the table scrolls instead.
  private var least: [Int]

  init(alignments: [HorizontalAlignment], rows: [[Cell]]) {
    self.alignments = alignments
    self.rows = rows
    var natural = [Int](repeating: 1, count: alignments.count)
    var word = natural
    for row in rows {
      for (column, cell) in row.enumerated() {
        natural[column] = max(natural[column], cell.width)
        let text = cell.runs.map(\.text).joined()
        for part in text.split(whereSeparator: \.isWhitespace) {
          let width = cellWidth(of: String(part)) + (cell.badge == nil ? 0 : 2)
          word[column] = max(word[column], width)
        }
      }
    }
    self.natural = natural
    least = zip(natural, word).map { natural, word in
      min(natural, max(Self.leastColumn, min(word, Self.longestKeptWord)))
    }
  }

  /// The cells of text each column takes in `room`, and the width of the table they make.
  /// The widest column that can still shorten gives up a cell at a time, and a table whose
  /// columns are all as short as they go is wider than the room.
  func columns(fitting room: Int) -> (widths: [Int], total: Int) {
    var widths = natural
    var total = widths.reduce(1) { $0 + $1 + 3 }
    while total > room {
      var widest: Int?
      for column in widths.indices where widths[column] > least[column] {
        if widest.map({ widths[column] > widths[$0] }) ?? true {
          widest = column
        }
      }
      guard let widest else {
        break
      }
      widths[widest] -= 1
      total -= 1
    }
    return (widths, total)
  }
}

/// Walks the blocks of a document into pieces.
private struct MarkdownPageBuilder {
  let words: Wording.Markdown
  var pieces: [MarkdownPiece] = []
  private var lines: [MarkdownPageLine] = []
  /// What stands before the next row. A block inside a container appends to it, and takes
  /// its part off when it ends.
  private var prefix: [MarkdownPrefix] = []
  /// The number of the block being read.
  private var blockNumber = 0

  init(words: Wording.Markdown) {
    self.words = words
  }

  private static func spaced(_ text: String) -> String {
    text.contains("\t") ? String(text.map { $0 == "\t" ? " " : $0 }) : text
  }

  mutating func flush() {
    if !lines.isEmpty {
      pieces.append(.prose(lines))
      lines = []
    }
  }

  private mutating func line(
    _ runs: [MarkdownRun], isRule: Bool = false, isHeading: Bool = false
  ) {
    lines.append(
      MarkdownPageLine(
        prefix: prefix, runs: runs, isRule: isRule, block: blockNumber,
        isHeading: isHeading))
    prefix = prefix.map(\.continued)
  }

  /// The blank row between two blocks.
  private mutating func gap() {
    lines.append(MarkdownPageLine(prefix: prefix))
    prefix = prefix.map(\.continued)
  }

  private mutating func contained(
    in marks: [MarkdownPrefix.Mark], _ body: (inout Self) -> Void
  ) {
    let depth = prefix.count
    prefix += marks.map { MarkdownPrefix(mark: $0) }
    body(&self)
    prefix.removeSubrange(depth...)
  }

  /// Draws `blocks` with a blank row between two of them, except before a list inside
  /// a list's item.
  mutating func blocks(
    _ blocks: [MarkdownBlock], look: MarkdownLook, isItem: Bool = false,
    isDone: Bool = false
  ) {
    for (index, block) in blocks.enumerated() {
      if index > 0 {
        if case .list = block.content, isItem {
          // A nested list starts on the next row.
        } else {
          gap()
        }
      }
      var blockLook = look
      if isDone, case .paragraph = block.content {
        blockLook.role = .secondary
        blockLook.attributes.insert(.strikethrough)
      }
      self.block(block, look: blockLook)
    }
  }

  private mutating func block(_ block: MarkdownBlock, look: MarkdownLook) {
    blockNumber += 1
    switch block.content {
    case .callout(let callout, let blocks):
      self.callout(callout, blocks, look: look)
    case .code(let code):
      self.code(code, sourceLines: block.lines.count)
    case .heading(let level, let spans):
      var heading = look
      heading.role = .accent
      heading.attributes.insert(.bold)
      contained(in: [.marker(String(repeating: "#", count: level), .secondary)]) {
        $0.line($0.runs(spans, look: heading), isHeading: true)
      }
    case .html(let span):
      line([
        MarkdownRun(
          text: Self.spaced(span.text), look: MarkdownLook(role: .secondary),
          origin: span.origin)
      ])
    case .image(let image):
      line(
        imagePrefix(MarkdownLook(role: .secondary)) + [
          MarkdownRun(
            text: image.description, look: MarkdownLook(role: .secondary),
            origin: image.origin)
        ])
    case .list(let list):
      self.list(list, look: look)
    case .math(let span):
      line([
        MarkdownRun(
          text: Self.spaced(span.text), look: MarkdownLook(role: .primary, isCode: true),
          origin: span.origin)
      ])
    case .paragraph(let spans):
      line(runs(spans, look: look))
    case .quote(let blocks):
      var quoted = look
      quoted.role = .secondary
      quoted.attributes.insert(.italic)
      contained(in: [.rail(.border)]) { $0.blocks(blocks, look: quoted) }
    case .rule:
      line([], isRule: true)
    case .table(let table):
      self.table(table, look: look)
    }
  }

  /// The word before the description of an image, and the blank after it.
  private func imagePrefix(_ look: MarkdownLook) -> [MarkdownRun] {
    words.image.isEmpty ? [] : [MarkdownRun(text: words.image + " ", look: look)]
  }

  private mutating func callout(
    _ callout: MarkdownCallout, _ blocks: [MarkdownBlock], look: MarkdownLook
  ) {
    let isWarning = callout == .warning || callout == .caution
    let tone: StyleRole = isWarning ? .warning : .info
    let title =
      switch callout {
      case .note: words.note
      case .tip: words.tip
      case .important: words.important
      case .warning: words.warning
      case .caution: words.caution
      }
    contained(in: [.callout(isWarning: isWarning)]) {
      $0.line([
        MarkdownRun(text: title, look: MarkdownLook(role: tone, attributes: .bold))
      ])
    }
    contained(in: [.rail(tone)]) { $0.blocks(blocks, look: look) }
  }

  private mutating func list(_ list: MarkdownList, look: MarkdownLook) {
    let digits = list.start.map { String($0 + max(list.items.count - 1, 0)).count } ?? 0
    for (index, item) in list.items.enumerated() {
      var marks: [MarkdownPrefix.Mark] = []
      if let start = list.start {
        let number = String(start + index)
        let padding = String(repeating: " ", count: max(digits - number.count, 0))
        marks.append(.marker(padding + number + ".", .info))
      } else if item.task == nil {
        marks.append(.marker("-", .info))
      }
      if let task = item.task {
        marks.append(.box(isDone: task == .done))
      }
      contained(in: marks) {
        if item.blocks.isEmpty {
          $0.gap()
        } else {
          $0.blocks(item.blocks, look: look, isItem: true, isDone: item.task == .done)
        }
      }
    }
  }

  /// Fenced code stands between its two fence rows; all code stands two cells in.
  private mutating func code(_ code: MarkdownCode, sourceLines: Int) {
    let fence = MarkdownLook(role: .border)
    if let marks = code.fence {
      line([MarkdownRun(text: marks.marks + marks.info, look: fence)])
    }
    // `Code` reads a line break at the end as ending the line before it, so a blank last
    // line needs one of its own.
    var code = code
    let rows = sourceLines - (code.fence.map { $0.isClosed ? 2 : 1 } ?? 0)
    if rows > 0, code.text.isEmpty || code.text.utf8.last == 0x0A {
      code.text += "\n"
    }
    if !code.text.isEmpty {
      flush()
      pieces.append(
        .code(
          code, prefix: prefix + [MarkdownPrefix(mark: .blank(2))], block: blockNumber))
      prefix = prefix.map(\.continued)
    }
    if let marks = code.fence, marks.isClosed {
      line([MarkdownRun(text: marks.marks, look: fence)])
    }
  }

  private mutating func table(_ table: MarkdownTable, look: MarkdownLook) {
    let columns = table.header.count
    var header = look
    header.attributes.insert(.bold)
    var rows = [table.header.map { cell($0, look: header, isHeader: true) }]
    for row in table.rows {
      var cells = row.prefix(columns).map { cell($0, look: look) }
      while cells.count < columns {
        cells.append(MarkdownGrid.Cell(runs: []))
      }
      rows.append(cells)
    }
    let alignments = (0..<columns).map { column in
      column < table.alignments.count ? table.alignments[column] ?? .leading : .leading
    }
    flush()
    pieces.append(
      .table(
        MarkdownGrid(alignments: alignments, rows: rows), prefix: prefix,
        block: blockNumber))
    prefix = prefix.map(\.continued)
  }

  private func cell(
    _ cell: MarkdownTable.Cell, look: MarkdownLook, isHeader: Bool = false
  ) -> MarkdownGrid.Cell {
    // A badge holds neither a link nor a mark, and a column's title is not a severity.
    let isPlain =
      !isHeader && cell.spans.allSatisfy { $0.form == .text && $0.link == nil }
    let badge: Tone? =
      switch isPlain ? cell.severity : nil {
      case .high: .error
      case .low: .muted
      case .medium: .warning
      case nil: nil
      }
    return MarkdownGrid.Cell(runs: runs(cell.spans, look: look), badge: badge)
  }

  private func runs(_ spans: [MarkdownSpan], look: MarkdownLook) -> [MarkdownRun] {
    var runs: [MarkdownRun] = []
    var linkText = ""
    for (index, span) in spans.enumerated() {
      var run = MarkdownRun(text: span.text, look: look, origin: span.origin)
      if span.traits.contains(.emphasis) {
        run.look.attributes.insert(.italic)
      }
      if span.traits.contains(.strikethrough) {
        run.look.attributes.insert(.strikethrough)
      }
      if span.traits.contains(.strong) {
        run.look.attributes.insert(.bold)
      }
      switch span.form {
      case .code, .math:
        run.look.isCode = true
      case .hardBreak, .softBreak:
        run.text = "\n"
        run.origin = nil
      case .html:
        run.look.role = .secondary
      case .image:
        run.look.role = .secondary
      case .mark(let mark):
        run.look.mark = mark
      case .text:
        break
      }
      if let link = span.link {
        run.look.role = .accent
        run.look.isLink = true
        run.look.hyperlink = link.destination.flatMap {
          try? Hyperlink(uri: $0)
        }
      }
      if case .image = span.form {
        runs += imagePrefix(run.look)
      }
      runs.append(run)
      guard let link = span.link else {
        continue
      }
      linkText += span.text
      let next = index + 1 < spans.count ? spans[index + 1].link : nil
      guard next?.number != link.number else {
        continue
      }
      // The address follows the link's last span, for a terminal that cannot open it.
      if let destination = link.destination, !destination.isEmpty, !link.isAddress,
        destination != linkText
      {
        var address = look
        address.role = .secondary
        runs.append(MarkdownRun(text: " (" + destination + ")", look: address))
      }
      linkText = ""
    }
    return runs
  }
}
