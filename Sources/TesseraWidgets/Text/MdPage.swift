import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer

/// Markdown made ready to draw: the source read once, its marks put in place, and its
/// blocks flattened into pieces whose rows need only a width.
///
/// A page is what one source and one set of marks give, so two pages are equal only when
/// they are the same one.
package final class MdPage: Equatable, Sendable {
  let source: String
  let marks: Spans?
  let pieces: [MdPiece]

  init(_ source: String, marks: Spans?) {
    self.source = source
    self.marks = marks
    pieces = [MdPiece](
      MarkdownMarks(marks?.runs ?? []).applied(to: MarkdownDocument(source)))
  }

  package static func == (lhs: MdPage, rhs: MdPage) -> Bool {
    lhs === rhs
  }
}

/// A part of a page that draws itself: a stretch of prose, a block of code, or a table.
///
/// The `block` of a part, as of a line of prose, is the number of the paragraph, heading or
/// other innermost block it belongs to, counted from 1 through the document.
enum MdPiece: Equatable, Sendable {
  case code(MarkdownCode, prefix: [MdPrefix], block: Int)
  case prose([MdLine])
  case table(MdGrid, prefix: [MdPrefix], block: Int)
}

extension [MdPiece] {
  /// The pieces of the blocks of `document`.
  init(_ document: MarkdownDocument) {
    var builder = MdPageBuilder()
    builder.blocks(document.blocks, look: MdLook(role: .primary))
    builder.flush()
    self = builder.pieces
  }
}

/// A source line of prose, a rule, or the blank row between two blocks.
struct MdLine: Equatable, Sendable {
  /// What stands before the text on the line's first row.
  var prefix: [MdPrefix]
  var runs: [MdRun] = []
  var isRule = false
  /// The block the line belongs to; `nil` for the blank row between two.
  var block: Int?
  var isHeading = false
}

/// A stretch of text in one look.
struct MdRun: Equatable, Sendable {
  var text: String
  var look: MdLook
  /// Where the text stands in the source; `nil` for what the drawing adds to it, such as
  /// the address after a link.
  var origin: MarkdownOrigin?
}

/// What a run of Markdown text looks like, before the theme is known.
struct MdLook: Equatable, Sendable {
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
struct MdPrefix: Equatable, Sendable {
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
        (isWarning ? IconName.warn : .info).glyph(in: charset).beforeLabel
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

extension [MdPrefix] {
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
struct MdGrid: Equatable, Sendable {
  struct Cell: Equatable, Sendable {
    var runs: [MdRun]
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
private struct MdPageBuilder {
  var pieces: [MdPiece] = []
  private var lines: [MdLine] = []
  /// What stands before the next row. A block inside a container appends to it, and takes
  /// its part off when it ends.
  private var prefix: [MdPrefix] = []
  /// The number of the block being read.
  private var blockNumber = 0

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
    _ runs: [MdRun], isRule: Bool = false, isHeading: Bool = false
  ) {
    lines.append(
      MdLine(
        prefix: prefix, runs: runs, isRule: isRule, block: blockNumber,
        isHeading: isHeading))
    prefix = prefix.map(\.continued)
  }

  /// The blank row between two blocks.
  private mutating func gap() {
    lines.append(MdLine(prefix: prefix))
    prefix = prefix.map(\.continued)
  }

  private mutating func contained(
    in marks: [MdPrefix.Mark], _ body: (inout Self) -> Void
  ) {
    let depth = prefix.count
    prefix += marks.map { MdPrefix(mark: $0) }
    body(&self)
    prefix.removeSubrange(depth...)
  }

  /// Draws `blocks` with a blank row between two of them, except before a list inside
  /// a list's item.
  mutating func blocks(
    _ blocks: [MarkdownBlock], look: MdLook, isItem: Bool = false, isDone: Bool = false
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

  private mutating func block(_ block: MarkdownBlock, look: MdLook) {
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
        MdRun(
          text: Self.spaced(span.text), look: MdLook(role: .secondary),
          origin: span.origin)
      ])
    case .image(let image):
      line([
        MdRun(text: "[img] ", look: MdLook(role: .secondary)),
        MdRun(
          text: image.description, look: MdLook(role: .secondary), origin: image.origin),
      ])
    case .list(let list):
      self.list(list, look: look)
    case .math(let span):
      line([
        MdRun(
          text: Self.spaced(span.text), look: MdLook(role: .primary, isCode: true),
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

  private mutating func callout(
    _ callout: MarkdownCallout, _ blocks: [MarkdownBlock], look: MdLook
  ) {
    let isWarning = callout == .warning || callout == .caution
    let tone: StyleRole = isWarning ? .warning : .info
    contained(in: [.callout(isWarning: isWarning)]) {
      let title = callout.rawValue.prefix(1).uppercased() + callout.rawValue.dropFirst()
      $0.line([MdRun(text: title, look: MdLook(role: tone, attributes: .bold))])
    }
    contained(in: [.rail(tone)]) { $0.blocks(blocks, look: look) }
  }

  private mutating func list(_ list: MarkdownList, look: MdLook) {
    let digits = list.start.map { String($0 + max(list.items.count - 1, 0)).count } ?? 0
    for (index, item) in list.items.enumerated() {
      var marks: [MdPrefix.Mark] = []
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
    let fence = MdLook(role: .border)
    if let marks = code.fence {
      line([MdRun(text: marks.marks + marks.info, look: fence)])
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
        .code(code, prefix: prefix + [MdPrefix(mark: .blank(2))], block: blockNumber))
      prefix = prefix.map(\.continued)
    }
    if let marks = code.fence, marks.isClosed {
      line([MdRun(text: marks.marks, look: fence)])
    }
  }

  private mutating func table(_ table: MarkdownTable, look: MdLook) {
    let columns = table.header.count
    var header = look
    header.attributes.insert(.bold)
    var rows = [table.header.map { cell($0, look: header, isHeader: true) }]
    for row in table.rows {
      var cells = row.prefix(columns).map { cell($0, look: look) }
      while cells.count < columns {
        cells.append(MdGrid.Cell(runs: []))
      }
      rows.append(cells)
    }
    let alignments = (0..<columns).map { column in
      column < table.alignments.count ? table.alignments[column] ?? .leading : .leading
    }
    flush()
    pieces.append(
      .table(
        MdGrid(alignments: alignments, rows: rows), prefix: prefix, block: blockNumber))
    prefix = prefix.map(\.continued)
  }

  private func cell(
    _ cell: MarkdownTable.Cell, look: MdLook, isHeader: Bool = false
  ) -> MdGrid.Cell {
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
    return MdGrid.Cell(runs: runs(cell.spans, look: look), badge: badge)
  }

  private func runs(_ spans: [MarkdownSpan], look: MdLook) -> [MdRun] {
    var runs: [MdRun] = []
    var linkText = ""
    for (index, span) in spans.enumerated() {
      var run = MdRun(text: span.text, look: look, origin: span.origin)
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
        runs.append(MdRun(text: "[img] ", look: run.look))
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
        runs.append(MdRun(text: " (" + destination + ")", look: address))
      }
      linkText = ""
    }
    return runs
  }
}
