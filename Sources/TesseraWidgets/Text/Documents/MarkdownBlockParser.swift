import TesseraLayout

/// Reads the block structure of Markdown, line by line, and leaves the text of each block
/// as source.
///
/// The blocks a line may still go on with are the open containers, outermost first, and
/// at most one leaf in the innermost. A line first matches the open containers, then
/// opens new blocks, and what is left of it is text.
struct MarkdownBlockParser {
  struct Container {
    enum Kind {
      case document
      /// An item whose text starts `width` columns in.
      case item(width: Int)
      case list(MarkdownListMarker)
      case quote
    }

    var kind: Kind
    var start: Int
    /// The line after the last that belongs to the container.
    var end: Int
    var blocks: [MarkdownDraft] = []
    var items: [MarkdownDraft.Item] = []
  }

  struct Leaf {
    enum Kind {
      case fence(MarkdownFence)
      case html(MarkdownHTML.BlockEnd)
      case indentedCode
      /// A formula that ends at a line which ends in `closer`.
      case math(closer: [UInt8])
      case paragraph
      case table
    }

    var kind: Kind
    var start: Int
    var end: Int
    var text: [UInt8] = []
    /// Whether `text` holds a line, which may be empty.
    var hasText = false
    /// Where the leaf's last line starts in its text.
    var lastLine = 0
    /// The length of the text up to its last line that is not blank, and the line after
    /// it.
    var lastText = (count: 0, end: 0)
    var table = MarkdownDraft.Table(alignments: [], header: [], rows: [])

    var isParagraph: Bool {
      if case .paragraph = kind { true } else { false }
    }
  }

  /// How deep quotes and list items nest. The marks of any further in are text.
  static let deepestNesting = 32

  let bytes: [UInt8]
  /// Whether more source is on its way.
  let isGrowing: Bool

  /// The definitions of the link references, in order.
  var definitions: [(label: String, definition: MarkdownDefinition)] = []
  /// The number of definitions in blocks that are finished.
  var finishedDefinitionCount = 0
  /// Whether the source ended inside a fence.
  var isFenceOpen = false

  var containers = [Container(kind: .document, start: 0, end: 0)]
  var leaf: Leaf?
  var line: MarkdownLine
  /// The number of the line, counted from 0.
  var number: Int
  /// The number of open containers the line goes on with.
  var matched = 1
  /// Where reading can start again: at the outermost open block, at the paragraph an open
  /// table took its header from, or at the next line when no block is open.
  var openStart: (offset: Int, line: Int)

  /// The blocks that are closed and in no other block.
  var blocks: [MarkdownDraft] {
    containers[0].blocks
  }

  /// A parser of `bytes` from `offset`, where line `number` starts and no block is open.
  init(_ bytes: [UInt8], from offset: Int, line number: Int, isGrowing: Bool) {
    self.bytes = bytes
    self.isGrowing = isGrowing
    self.number = number
    openStart = (offset, number)
    line = MarkdownLine(bytes, start: offset, end: offset)
  }

  /// Reads every line that ends in a line break. What is closed after that is finished:
  /// more source cannot change it.
  mutating func readWholeLines() {
    var start = openStart.offset
    while let end = bytes[start...].firstIndex(of: MarkdownByte.newline) {
      read(MarkdownLine(bytes, start: start, end: end))
      start = end + 1
      number += 1
      if containers.count == 1, leaf == nil {
        openStart = (start, number)
      }
    }
    line = MarkdownLine(bytes, start: start, end: start)
  }

  /// Reads the line without a break at the end of the source, and closes every block.
  mutating func finish() {
    if line.start < bytes.count {
      read(MarkdownLine(bytes, start: line.start, end: bytes.count))
    }
    if let leaf, case .fence = leaf.kind {
      isFenceOpen = true
    }
    closeLeaf(isLast: true)
    while containers.count > 1 {
      closeContainer()
    }
  }

  private mutating func read(_ line: MarkdownLine) {
    self.line = line
    matchContainers()
    guard matched < containers.count || !readIntoLeaf() else {
      return
    }
    starts: while !self.line.isBlank {
      switch startBlock() {
      case .container:
        continue
      case .wholeLine:
        return
      case nil:
        break starts
      }
    }
    if self.line.isBlank {
      closeUnmatched()
    } else if leaf?.isParagraph == true {
      // Text goes on with an open paragraph even where the marks of its containers are
      // left out.
      appendParagraphLine()
    } else {
      closeUnmatched()
      if leaf == nil {
        openLeaf(.paragraph)
        appendParagraphLine()
      } else {
        appendRow()
      }
    }
  }

  /// Counts the open containers the line goes on with, and reads their marks.
  private mutating func matchContainers() {
    matched = 1
    while matched < containers.count {
      switch containers[matched].kind {
      case .document, .list:
        break
      case .item(let width):
        let isEmpty =
          matched == containers.count - 1 && leaf == nil
          && containers[matched].blocks.isEmpty
        if line.isBlank, isEmpty {
          return
        }
        if line.indent >= width {
          line.skipColumns(width, in: bytes)
        } else if line.isBlank {
          line.skipBlanks()
        } else {
          return
        }
      case .quote:
        guard readQuoteMark() else {
          return
        }
        containers[matched].end = number + 1
      }
      matched += 1
    }
  }

  /// Reads the mark of a quote and the blank after it, if the line goes on with one.
  mutating func readQuoteMark() -> Bool {
    guard !line.isBlank, line.indent < 4, bytes[line.text] == MarkdownByte.closeAngle
    else {
      return false
    }
    line.skipMarks(1, in: bytes)
    line.skipColumns(1, in: bytes)
    return true
  }
}

// MARK: Opening and closing

extension MarkdownBlockParser {
  /// Closes the containers the line does not go on with, and the leaf in them.
  private mutating func closeUnmatched() {
    guard matched < containers.count else {
      return
    }
    closeLeaf()
    while containers.count > matched {
      closeContainer()
    }
  }

  /// Makes room for a block that starts on the line, which `marker` says is an item.
  mutating func prepareForBlock(item marker: MarkdownListMarker? = nil) {
    closeUnmatched()
    closeLeaf()
    if case .list(let open) = containers[containers.count - 1].kind, open != marker {
      closeContainer()
    }
    if containers.count == 1 {
      openStart = (line.start, number)
    }
    matched = containers.count
  }

  mutating func openContainer(_ kind: Container.Kind) {
    containers.append(Container(kind: kind, start: number, end: number + 1))
    matched = containers.count
  }

  mutating func openLeaf(_ kind: Leaf.Kind) {
    prepareForBlock()
    leaf = Leaf(kind: kind, start: number, end: number)
  }

  mutating func append(_ content: MarkdownDraft.Content, lines: Range<Int>) {
    let last = containers.count - 1
    containers[last].blocks.append(MarkdownDraft(content: content, lines: lines))
    containers[last].end = max(containers[last].end, lines.upperBound)
    if last == 0 {
      finishedDefinitionCount = definitions.count
    }
  }

  private mutating func closeContainer() {
    let container = containers.removeLast()
    let lines = container.start..<container.end
    switch container.kind {
    case .document:
      break
    case .item:
      let last = containers.count - 1
      containers[last].items.append(
        MarkdownDraft.Item(blocks: container.blocks, lines: lines))
      containers[last].end = max(containers[last].end, container.end)
    case .list(let marker):
      append(
        .list(container.items, start: marker.start, isTight: container.isTight),
        lines: lines)
    case .quote:
      append(.quote(container.blocks), lines: lines)
    }
  }

  /// Closes the open leaf, if any. When `isLast`, the source ends in it.
  mutating func closeLeaf(isLast: Bool = false) {
    guard let closing = leaf else {
      return
    }
    let lines = closing.start..<closing.end
    let isOpen = isLast && isGrowing
    switch closing.kind {
    case .fence(let fence):
      append(
        .code(MarkdownCode(closing.string, fence: fence.lines(isClosed: false))),
        lines: lines)
    case .html:
      append(.html(closing.string), lines: lines)
    case .indentedCode:
      let text = MarkdownText.string(closing.text[..<closing.lastText.count], .lines)
      append(
        .code(MarkdownCode(text, fence: nil)), lines: closing.start..<closing.lastText.end
      )
    case .math:
      if isOpen {
        append(.math(closing.string), lines: lines)
      } else {
        leaf?.becomeParagraph()
        closeParagraph(isOpen: false)
      }
    case .paragraph:
      closeParagraph(isOpen: isOpen)
    case .table:
      append(.table(closing.table), lines: lines)
    }
    leaf = nil
  }

  private mutating func closeParagraph(isOpen: Bool) {
    takeDefinitions()
    if let leaf {
      append(
        .paragraph(MarkdownDraft.Prose(bytes: leaf.text, isOpen: isOpen)),
        lines: leaf.start..<leaf.end)
    }
  }

  /// Moves the definitions at the start of the open paragraph out of it. A paragraph of
  /// nothing else is gone.
  mutating func takeDefinitions() {
    guard let paragraph = leaf else {
      return
    }
    var end = 0
    while let next = MarkdownLinkScanner.definition(in: paragraph.text, from: end) {
      definitions.append((next.label, next.definition))
      end = next.end
    }
    guard end > 0 else {
      return
    }
    guard end < paragraph.text.count else {
      append(.definitions, lines: paragraph.start..<paragraph.end)
      leaf = nil
      return
    }
    let breaks = paragraph.text[..<end].reduce(0) {
      $0 + ($1 == MarkdownByte.newline ? 1 : 0)
    }
    append(.definitions, lines: paragraph.start..<paragraph.start + breaks)
    leaf?.text.removeFirst(end)
    leaf?.start += breaks
  }
}

// MARK: Lines of a leaf

extension MarkdownBlockParser {
  /// Reads the line into the open leaf where that decides what the line is. It does not
  /// where the line may start a block.
  private mutating func readIntoLeaf() -> Bool {
    switch leaf?.kind {
    case .fence(let fence):
      readFenceLine(fence)
    case .html(let end):
      if case .blankLine = end, line.isBlank {
        closeLeaf()
      } else {
        appendHTMLLine(end)
      }
    case .indentedCode:
      guard line.indent >= 4 || line.isBlank else {
        closeLeaf()
        return false
      }
      line.skipColumns(4, in: bytes)
      appendLine()
    case .math(let closer):
      readMathLine(closer)
    case .paragraph, .table:
      guard line.isBlank else {
        return false
      }
      closeLeaf()
    case nil:
      return false
    }
    return true
  }

  private mutating func readFenceLine(_ fence: MarkdownFence) {
    if !line.isBlank, line.indent < 4, bytes[line.text] == fence.mark {
      let end = markEnd(from: line.text)
      if end == line.end, line.isPartial, isGrowing, end - line.text < fence.count {
        // The start of a closing fence, whose other marks have yet to arrive.
        return
      }
      if end - line.text >= fence.count, isBlank(from: end), let leaf {
        self.leaf = nil
        append(
          .code(MarkdownCode(leaf.string, fence: fence.lines(isClosed: true))),
          lines: leaf.start..<number + 1)
        return
      }
    }
    line.skipColumns(fence.indent, in: bytes)
    appendLine()
  }

  mutating func appendHTMLLine(_ end: MarkdownHTML.BlockEnd) {
    let rest = line.index..<line.end
    appendLine()
    if MarkdownHTML.contains(end, in: bytes, rest) {
      closeLeaf()
    }
  }

  /// Reads a line of a formula. One that says more after the formula's end makes the
  /// whole a paragraph, as a blank line before the end does.
  private mutating func readMathLine(_ closer: [UInt8]) {
    guard !line.isBlank else {
      leaf?.becomeParagraph()
      closeLeaf()
      return
    }
    appendLine()
    let rest = bytes.trimmingMarkdownBlanks(line.text..<line.end)
    guard let start = bytes.firstMarkdown(closer, in: rest) else {
      return
    }
    if start + closer.count == rest.upperBound, let leaf {
      self.leaf = nil
      append(.math(leaf.string), lines: leaf.start..<leaf.end)
    } else {
      leaf?.becomeParagraph()
    }
  }

  /// Appends the rest of the line to the open leaf.
  mutating func appendLine() {
    guard var leaf = leaf.take() else {
      return
    }
    if leaf.hasText {
      leaf.text.append(MarkdownByte.newline)
    }
    leaf.lastLine = leaf.text.count
    line.appendRest(of: bytes, to: &leaf.text)
    leaf.hasText = true
    leaf.end = number + 1
    if !line.isBlank {
      leaf.lastText = (leaf.text.count, leaf.end)
    }
    self.leaf = leaf
  }

  private mutating func appendParagraphLine() {
    line.skipBlanks()
    appendLine()
  }

  private mutating func appendRow() {
    guard var leaf = leaf.take() else {
      return
    }
    let isOpen = isGrowing && line.isPartial
    leaf.table.rows.append(
      MarkdownTableRow.cells(
        of: bytes[line.text..<line.end], limit: leaf.table.alignments.count,
        isOpen: isOpen))
    leaf.end = number + 1
    self.leaf = leaf
  }

  /// The index after the run of the byte at `start`.
  func markEnd(from start: Int) -> Int {
    var index = start
    while index < line.end, bytes[index] == bytes[start] {
      index += 1
    }
    return index
  }

  /// Whether the line holds only blanks from `index` on.
  func isBlank(from index: Int) -> Bool {
    bytes[index..<line.end].allSatisfy(MarkdownByte.isBlank)
  }
}

extension MarkdownBlockParser.Container {
  /// Whether no blank line parts the items, or the blocks in one of them.
  fileprivate var isTight: Bool {
    for index in items.indices {
      if index > 0, items[index].lines.lowerBound > items[index - 1].lines.upperBound {
        return false
      }
      let blocks = items[index].blocks
      for next in blocks.indices.dropFirst()
      where blocks[next].lines.lowerBound > blocks[next - 1].lines.upperBound {
        return false
      }
    }
    return true
  }
}

extension MarkdownBlockParser.Leaf {
  /// The text with its lines and tabs.
  fileprivate var string: String {
    MarkdownText.string(text[...], .lines)
  }

  /// Makes a formula that turned out to be none a paragraph.
  fileprivate mutating func becomeParagraph() {
    kind = .paragraph
    var stripped: [UInt8] = []
    stripped.reserveCapacity(text.count)
    for line in text.split(separator: MarkdownByte.newline) {
      if !stripped.isEmpty {
        stripped.append(MarkdownByte.newline)
      }
      lastLine = stripped.count
      stripped.append(contentsOf: line.drop(while: MarkdownByte.isBlank))
    }
    text = stripped
  }
}
