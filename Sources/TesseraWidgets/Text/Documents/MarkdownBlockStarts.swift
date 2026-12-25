import TesseraLayout

/// The lines around fenced code while it is read.
struct MarkdownFence {
  var mark: UInt8
  var count: Int
  /// The columns before the fence, which its lines leave out.
  var indent: Int
  var info: String

  func lines(isClosed: Bool) -> MarkdownCode.Fence {
    MarkdownCode.Fence(
      marks: String(repeating: Character(Unicode.Scalar(mark)), count: count),
      info: info,
      isClosed: isClosed)
  }
}

/// What makes the items of a list one list: its bullet, or the mark after its numbers.
struct MarkdownListMarker: Equatable {
  var mark: UInt8
  /// The first item's number, or `nil` for a bullet.
  var start: Int?

  static func == (left: Self, right: Self) -> Bool {
    left.mark == right.mark && (left.start == nil) == (right.start == nil)
  }
}

extension MarkdownBlockParser {
  /// What a line that starts a block leaves to read.
  enum Start {
    /// The line goes on in the container it opened.
    case container
    case wholeLine
  }

  /// Whether the line could go on with the open paragraph, which fewer blocks interrupt.
  private var goesOnWithParagraph: Bool {
    matched == containers.count && leaf?.isParagraph == true
  }

  /// Whether another container may open.
  private var hasRoom: Bool {
    var nesting = 0
    for container in containers.prefix(matched) {
      switch container.kind {
      case .document, .list: break
      case .item, .quote: nesting += 1
      }
    }
    return nesting < Self.deepestNesting
  }

  /// Opens the block that starts at the line's text, if one does.
  mutating func startBlock() -> Start? {
    guard line.indent < 4 else {
      guard leaf?.isParagraph != true else {
        return nil
      }
      openLeaf(.indentedCode)
      line.skipColumns(4, in: bytes)
      appendLine()
      return .wholeLine
    }
    let byte = bytes[line.text]
    switch byte {
    case MarkdownByte.closeAngle:
      return startQuote()
    case MarkdownByte.hash:
      return startHeading()
    case MarkdownByte.backtick, MarkdownByte.tilde:
      return startFence()
    case MarkdownByte.openAngle:
      return startHTML()
    case MarkdownByte.dollar, MarkdownByte.backslash:
      return startMath()
    case MarkdownByte.equals:
      return underlineHeading()
    case MarkdownByte.colon, MarkdownByte.pipe:
      return startTable()
    case MarkdownByte.dash:
      return underlineHeading() ?? startRule() ?? startItem() ?? startTable()
    case MarkdownByte.star, MarkdownByte.underscore:
      return startRule() ?? startItem()
    default:
      return byte == MarkdownByte.plus || MarkdownByte.isDigit(byte) ? startItem() : nil
    }
  }

  private mutating func startQuote() -> Start? {
    guard hasRoom else {
      return nil
    }
    prepareForBlock()
    openContainer(.quote)
    _ = readQuoteMark()
    return .container
  }

  private mutating func startHeading() -> Start? {
    let marksEnd = markEnd(from: line.text)
    let level = marksEnd - line.text
    guard level <= 6, marksEnd == line.end || MarkdownByte.isBlank(bytes[marksEnd]) else {
      return nil
    }
    var text = bytes.trimmingMarkdownBlanks(marksEnd..<line.end)
    var closing = text.upperBound
    while closing > text.lowerBound, bytes[closing - 1] == MarkdownByte.hash {
      closing -= 1
    }
    if closing == text.lowerBound || MarkdownByte.isBlank(bytes[closing - 1]) {
      text = bytes.trimmingMarkdownBlanks(text.lowerBound..<closing)
    }
    prepareForBlock()
    let prose = MarkdownDraft.Prose(
      text: MarkdownText(bytes, text), isOpen: isGrowing && line.isPartial)
    append(.heading(level: level, prose), lines: number..<number + 1)
    return .wholeLine
  }

  /// Makes the open paragraph a heading, if the line is a rule below it.
  private mutating func underlineHeading() -> Start? {
    guard goesOnWithParagraph, isBlank(from: markEnd(from: line.text)) else {
      return nil
    }
    if isGrowing, line.isPartial {
      // A single dash may yet be an item, and any number of them a table.
      return .wholeLine
    }
    takeDefinitions()
    guard let paragraph = leaf else {
      return nil
    }
    leaf = nil
    append(
      .heading(
        level: bytes[line.text] == MarkdownByte.equals ? 1 : 2,
        MarkdownDraft.Prose(text: paragraph.text)),
      lines: paragraph.start..<number + 1)
    return .wholeLine
  }

  private mutating func startFence() -> Start? {
    let marksEnd = markEnd(from: line.text)
    let mark = bytes[line.text]
    let info = bytes.trimmingMarkdownBlanks(marksEnd..<line.end)
    guard marksEnd - line.text >= 3,
      mark == MarkdownByte.tilde || !bytes[info].contains(MarkdownByte.backtick)
    else {
      return nil
    }
    openLeaf(
      .fence(
        MarkdownFence(
          mark: mark, count: marksEnd - line.text, indent: line.indent,
          info: MarkdownEntities.unescaped(bytes, info))))
    leaf?.end = number + 1
    return .wholeLine
  }

  private mutating func startHTML() -> Start? {
    guard
      let end = MarkdownHTML.blockEnd(
        in: bytes, from: line.text, lineEnd: line.end,
        interrupts: leaf?.isParagraph == true)
    else {
      return nil
    }
    openLeaf(.html(end))
    appendHTMLLine(end)
    return .wholeLine
  }

  private mutating func startRule() -> Start? {
    let mark = bytes[line.text]
    var count = 0
    for byte in bytes[line.text..<line.end] {
      if byte == mark {
        count += 1
      } else if !MarkdownByte.isBlank(byte) {
        return nil
      }
    }
    guard count >= 3 else {
      return nil
    }
    prepareForBlock()
    append(.rule, lines: number..<number + 1)
    return .wholeLine
  }

  private mutating func startItem() -> Start? {
    var end = line.text
    var marker = MarkdownListMarker(mark: bytes[end])
    if MarkdownByte.isDigit(marker.mark) {
      var value = 0
      while end < line.end, end - line.text < 9, MarkdownByte.isDigit(bytes[end]) {
        value = value * 10 + Int(bytes[end] - UInt8(ascii: "0"))
        end += 1
      }
      guard end < line.end,
        bytes[end] == MarkdownByte.dot || bytes[end] == MarkdownByte.closeParen
      else {
        return nil
      }
      marker = MarkdownListMarker(mark: bytes[end], start: value)
    } else if marker.mark == MarkdownByte.underscore {
      return nil
    }
    end += 1
    guard end == line.end || MarkdownByte.isBlank(bytes[end]), hasRoom else {
      return nil
    }
    if goesOnWithParagraph, isBlank(from: end) || (marker.start ?? 1) != 1 {
      return nil
    }
    prepareForBlock(item: marker)
    if case .list = containers[containers.count - 1].kind {
    } else {
      openContainer(.list(marker))
    }
    let markerWidth = line.indent + end - line.text
    line.skipMarks(end - line.text, in: bytes)
    // Five blanks or more are one, and the indent of code.
    let gap = line.isBlank || line.indent > 4 ? 1 : line.indent
    line.skipColumns(gap, in: bytes)
    openContainer(.item(width: markerWidth + gap))
    return .container
  }

  /// Makes the last line of the open paragraph the header of a table, if the line sets as
  /// many columns as that line has cells.
  private mutating func startTable() -> Start? {
    guard goesOnWithParagraph, let paragraph = leaf else {
      return nil
    }
    let alignments = MarkdownTableRow.alignments(in: bytes, line.text..<line.end)
    guard !alignments.isEmpty else {
      return nil
    }
    let headerStart = paragraph.lastLine
    let header = MarkdownTableRow.cells(
      of: paragraph.text[headerStart..<paragraph.text.bytes.count],
      limit: alignments.count + 1, isOpen: false)
    guard header.count == alignments.count else {
      return nil
    }
    if headerStart > 0 {
      leaf?.text = paragraph.text[0..<headerStart - 1]
      leaf?.end -= 1
    } else {
      leaf = nil
    }
    // The header is text only because of the paragraph before it, so reading starts
    // there.
    let start = openStart
    openLeaf(.table)
    openStart = start
    leaf?.start = number - 1
    leaf?.end = number + 1
    leaf?.table = MarkdownDraft.Table(alignments: alignments, header: header, rows: [])
    return .wholeLine
  }

  private mutating func startMath() -> Start? {
    guard let marks = MarkdownMath.blockMarks(in: bytes, line.text..<line.end) else {
      return nil
    }
    let rest = bytes.trimmingMarkdownBlanks(marks.openerEnd..<line.end)
    let closer = bytes.firstMarkdown(marks.closer, in: rest)
    if let closer {
      guard closer > rest.lowerBound, closer + marks.closer.count == rest.upperBound
      else {
        return nil
      }
    } else if !rest.isEmpty, goesOnWithParagraph || marks.closer == Array("\\]".utf8) {
      // Text after the mark is more likely an escaped bracket, or a sentence.
      return nil
    } else if number < formulaFloor {
      return nil
    }
    openFormula(closer: marks.closer)
    line.skipBlanks()
    appendLine()
    if closer != nil {
      closeLeaf()
    }
    return .wholeLine
  }
}

/// The cells of a line of a table.
enum MarkdownTableRow {
  /// The cells between the pipes of `line`, at most `limit` of them. An escaped pipe is
  /// text. When `isOpen`, the last cell may go on.
  static func cells(
    of line: MarkdownText,
    limit: Int,
    isOpen: Bool
  ) -> [MarkdownDraft.Prose] {
    let bytes = line.bytes
    var cells: [MarkdownDraft.Prose] = []
    var cell = MarkdownText()
    let row = bytes.trimmingMarkdownBlanks(bytes.indices)
    var index = row.lowerBound
    if index < row.upperBound, bytes[index] == MarkdownByte.pipe {
      index += 1
    }
    // The text of the cell that is not in it yet.
    var start = index
    while index < row.upperBound, cells.count < limit {
      if bytes[index] == MarkdownByte.pipe {
        cell.append(line, start..<index)
        cells.append(prose(cell))
        cell = MarkdownText()
        start = index + 1
      } else if bytes[index] == MarkdownByte.backslash, index + 1 < row.upperBound {
        if bytes[index + 1] == MarkdownByte.pipe {
          cell.append(line, start..<index)
          start = index + 1
        }
        index += 1
      }
      index += 1
    }
    cell.append(line, start..<max(start, row.upperBound))
    if !cell.bytes.isEmpty, cells.count < limit {
      cells.append(prose(cell))
      cells[cells.count - 1].isOpen = isOpen
    }
    return cells
  }

  /// The alignments the line below a header sets; none when it is no such line.
  static func alignments(in bytes: [UInt8], _ line: Range<Int>) -> [HorizontalAlignment?]
  {
    let isRow = bytes[line].allSatisfy { byte in
      byte == MarkdownByte.dash || byte == MarkdownByte.colon || byte == MarkdownByte.pipe
        || MarkdownByte.isBlank(byte)
    }
    guard isRow else {
      return []
    }
    var alignments: [HorizontalAlignment?] = []
    for cell in cells(of: MarkdownText(bytes, line), limit: .max, isOpen: false) {
      let cell = cell.text
      let isLeading = cell.bytes.first == MarkdownByte.colon
      let isTrailing = cell.bytes.last == MarkdownByte.colon
      let dashes = cell.bytes.dropFirst(isLeading ? 1 : 0).dropLast(isTrailing ? 1 : 0)
      guard !dashes.isEmpty, dashes.allSatisfy({ $0 == MarkdownByte.dash }) else {
        return []
      }
      switch (isLeading, isTrailing) {
      case (false, false): alignments.append(nil)
      case (false, true): alignments.append(.trailing)
      case (true, false): alignments.append(.leading)
      case (true, true): alignments.append(.center)
      }
    }
    return alignments
  }

  private static func prose(_ cell: MarkdownText) -> MarkdownDraft.Prose {
    MarkdownDraft.Prose(text: cell[cell.bytes.trimmingMarkdownBlanks(cell.bytes.indices)])
  }
}

/// The marks around a formula.
enum MarkdownMath {
  /// The marks of a displayed formula that opens at the start of `range`: the index after
  /// the opening one, and the closing one.
  static func blockMarks(
    in bytes: [UInt8],
    _ range: Range<Int>
  ) -> (openerEnd: Int, closer: [UInt8])? {
    let start = range.lowerBound
    if bytes.hasMarkdown("$$", at: start) {
      return (start + 2, Array("$$".utf8))
    }
    if bytes.hasMarkdown("\\[", at: start) {
      return (start + 2, Array("\\]".utf8))
    }
    let nameStart = start + 7
    guard bytes.hasMarkdown("\\begin{", at: start), nameStart < range.upperBound,
      let nameEnd = bytes[nameStart..<range.upperBound].firstIndex(of: UInt8(ascii: "}")),
      nameEnd > nameStart
    else {
      return nil
    }
    return (nameEnd + 1, Array("\\end{".utf8) + bytes[nameStart...nameEnd])
  }
}
