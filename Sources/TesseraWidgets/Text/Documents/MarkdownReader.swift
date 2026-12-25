/// Reads Markdown that may still be growing, and reads again only what changed.
///
/// The reader keeps the finished blocks of the last source. A source that starts with the
/// same text is read on from the first block that was not finished, so a long document
/// that grows costs what its last block costs. Any other source is read whole.
package struct MarkdownReader: Sendable {
  /// The source after the kept blocks, with its text unread.
  private struct Draft {
    var finished: ArraySlice<MarkdownDraft>
    var provisional: ArraySlice<MarkdownDraft>
    /// Where the finished blocks end.
    var end: (offset: Int, line: Int)
    /// The definitions that count.
    var definitions: ArraySlice<(label: String, definition: MarkdownDefinition)>
    var areDefinitionsFinished: Bool
    var isFenceOpen: Bool
  }

  /// The last source read, as blocks.
  package private(set) var document = MarkdownDocument()

  /// The source of the kept blocks, which are the first of the document.
  private var keptSource: [UInt8] = []
  private var keptLines = 0
  private var keptCount = 0
  private var definitions: [String: MarkdownDefinition] = [:]
  /// The labels in the kept blocks that name no definition.
  private var missing: Set<String> = []

  package init() {}

  /// The bytes of `source` with a line feed for each line break.
  private static func bytes(of source: String) -> [UInt8] {
    let bytes = Array(source.utf8)
    guard bytes.contains(0x0D) else {
      return bytes
    }
    var lines: [UInt8] = []
    lines.reserveCapacity(bytes.count)
    for (index, byte) in bytes.enumerated() {
      if byte == 0x0D {
        lines.append(MarkdownByte.newline)
      } else if byte != MarkdownByte.newline || index == 0 || bytes[index - 1] != 0x0D {
        lines.append(byte)
      }
    }
    return lines
  }

  /// Reads `source`.
  ///
  /// When `isGrowing`, more source is on its way, and the end reads as what it is likely
  /// to become: emphasis and code without a closing mark reach to the end, a link or an
  /// image whose address is cut off has no destination, and marks at the very end that
  /// may be the start of others are left out. A link reference counts once the block that
  /// defines it is finished. Otherwise the source is whole, and a mark without a partner
  /// is text.
  package mutating func read(_ source: String, isGrowing: Bool = false) {
    let bytes = Self.bytes(of: source)
    if !bytes.starts(with: keptSource) {
      forget()
    }
    var draft = draft(of: bytes, isGrowing: isGrowing)
    if draft.definitions.contains(where: { missing.contains($0.label) }) {
      // A finished block names a definition that has only now arrived.
      forget()
      draft = self.draft(of: bytes, isGrowing: isGrowing)
    }
    var known = definitions
    for (label, definition) in draft.definitions where known[label] == nil {
      known[label] = definition
    }

    var writer = MarkdownBlockWriter(definitions: known)
    document.blocks.removeSubrange(keptCount...)
    document.blocks.append(contentsOf: draft.finished.compactMap { writer.block($0) })
    let finishedCount = document.blocks.count
    // A definition in an unfinished block may change, and with it the text read here.
    if draft.areDefinitionsFinished {
      keptSource.append(contentsOf: bytes[keptSource.count..<draft.end.offset])
      keptLines = draft.end.line
      keptCount = finishedCount
      definitions = known
      missing.formUnion(writer.missing)
    }
    document.blocks.append(contentsOf: draft.provisional.compactMap { writer.block($0) })
    document.finishedCount = isGrowing ? finishedCount : document.blocks.count
    document.isFenceOpen = draft.isFenceOpen
  }

  private func draft(of bytes: [UInt8], isGrowing: Bool) -> Draft {
    var parser = MarkdownBlockParser(
      bytes, from: keptSource.count, line: keptLines, isGrowing: isGrowing)
    parser.readWholeLines()
    let end = parser.openStart
    let blockCount =
      parser.blocks.lastIndex { $0.lines.lowerBound < end.line }.map { $0 + 1 } ?? 0
    let definitionCount = parser.finishedDefinitionCount
    parser.finish()
    let definitions =
      isGrowing ? parser.definitions[..<definitionCount] : parser.definitions[...]
    return Draft(
      finished: parser.blocks[..<blockCount],
      provisional: parser.blocks[blockCount...],
      end: end,
      definitions: definitions,
      areDefinitionsFinished: definitions.count == definitionCount,
      isFenceOpen: parser.isFenceOpen)
  }

  private mutating func forget() {
    self = Self()
  }

}

/// Turns drafts into blocks by reading their text.
private struct MarkdownBlockWriter {
  let definitions: [String: MarkdownDefinition]
  /// The labels that name no definition.
  var missing: Set<String> = []

  init(definitions: [String: MarkdownDefinition]) {
    self.definitions = definitions
  }

  /// The box `prose` starts with. A blank and text follow it, unless they have yet to
  /// arrive.
  private static func task(_ prose: MarkdownDraft.Prose) -> MarkdownList.Task? {
    let bytes = prose.bytes
    guard bytes.count > 4 ? MarkdownByte.isBlank(bytes[3]) : prose.isOpen else {
      return nil
    }
    if bytes.hasMarkdown("[ ]", at: 0) {
      return .open
    }
    return bytes.hasMarkdown("[x]", at: 0) || bytes.hasMarkdown("[X]", at: 0)
      ? .done : nil
  }

  /// The block of `draft`, or `nil` when it draws nothing.
  mutating func block(_ draft: MarkdownDraft) -> MarkdownBlock? {
    let content: MarkdownBlock.Content
    switch draft.content {
    case .code(let code):
      content = .code(code)
    case .definitions:
      return nil
    case .heading(let level, let prose):
      content = .heading(level: level, spans(prose))
    case .html(let text):
      content = .html(text)
    case .list(let items, let start, let isTight):
      content = .list(
        MarkdownList(items.map { item($0) }, start: start, isTight: isTight))
    case .math(let text):
      content = .math(text)
    case .paragraph(let prose):
      let spans = spans(prose)
      guard !spans.isEmpty else {
        return nil
      }
      if spans.count == 1, spans[0].link == nil, case .image(let image) = spans[0].form {
        content = .image(image)
      } else {
        content = .paragraph(spans)
      }
    case .quote(let drafts):
      content = quote(drafts)
    case .rule:
      content = .rule
    case .table(let table):
      content = .table(
        MarkdownTable(
          alignments: table.alignments,
          header: table.header.map { cell($0) },
          rows: table.rows.map { row in row.map { cell($0) } }))
    }
    return MarkdownBlock(content, lines: draft.lines)
  }

  private mutating func spans(_ prose: MarkdownDraft.Prose) -> [MarkdownSpan] {
    var parser = MarkdownInlineParser(prose, definitions: definitions)
    let spans = parser.spans()
    missing.formUnion(parser.missing)
    return spans
  }

  private mutating func cell(_ prose: MarkdownDraft.Prose) -> MarkdownTable.Cell {
    MarkdownTable.Cell(spans(prose))
  }

  private mutating func item(_ item: MarkdownDraft.Item) -> MarkdownList.Item {
    var drafts = item.blocks
    var task: MarkdownList.Task?
    if case .paragraph(var prose) = drafts.first?.content, let box = Self.task(prose) {
      task = box
      prose.bytes.removeFirst(min(4, prose.bytes.count))
      drafts[0].content = .paragraph(prose)
    }
    return MarkdownList.Item(
      drafts.compactMap { block($0) }, task: task, lines: item.lines)
  }

  private mutating func quote(_ drafts: [MarkdownDraft]) -> MarkdownBlock.Content {
    guard let first = drafts.first, case .paragraph(var prose) = first.content,
      prose.bytes.hasMarkdown("[!", at: 0)
    else {
      return .quote(drafts.compactMap { block($0) })
    }
    let end = prose.bytes.firstIndex(of: MarkdownByte.newline) ?? prose.bytes.count
    let mark = prose.bytes[prose.bytes.trimmingMarkdownBlanks(0..<end)]
    guard mark.last == MarkdownByte.closeBracket,
      let callout = MarkdownCallout(
        rawValue: String(markdown: mark.dropFirst(2).dropLast())
          .lowercased())
    else {
      return .quote(drafts.compactMap { block($0) })
    }
    var drafts = drafts
    if end < prose.bytes.count {
      prose.bytes.removeFirst(end + 1)
      drafts[0] = MarkdownDraft(
        content: .paragraph(prose),
        lines: first.lines.lowerBound + 1..<first.lines.upperBound)
    } else {
      drafts.removeFirst()
    }
    return .callout(callout, drafts.compactMap { block($0) })
  }
}
