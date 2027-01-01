@_spi(Kinds) import TesseraCore
import TesseraTerminalCore

/// What a ``Diff`` draws: its patch as read, the lines of each column as a block of code that
/// wraps and moves sideways as ``Code``'s lines do, and the rows those make at a width.
package struct DiffState: Equatable, Sendable {
  /// A line as one column shows it.
  package struct Line: Equatable, Sendable {
    package let kind: DiffPatch.Line.Kind
    package let number: Int?
    /// The UTF-8 ranges of the words that differ from the line's partner.
    package let changed: [Range<Int>]
    /// The line's place among the lines of its column.
    package let index: Int
  }

  /// What one row shows, or several when a line wraps.
  package enum Entry: Equatable, Sendable {
    /// A file that is not text.
    case binary
    /// The start of a further file.
    case file(String)
    /// The lines the diff leaves out before a hunk.
    case gap(skipped: Int?, heading: String?)
    /// A line of the first column, of the second, or of both.
    case lines(Line?, Line?)
    /// A file that was renamed, or copied.
    case moved(isCopy: Bool, from: String, to: String)
    /// The lines above end their files with no line break, in the columns named.
    case noNewline(first: Bool, second: Bool)
  }

  /// One row: a part of an entry.
  package struct Row: Equatable, Sendable {
    package let entry: Int
    package let part: Int
  }

  /// A column's place in the block.
  package struct Column: Equatable, Sendable {
    /// Its cells, which the fill of a changed line covers.
    package let cells: Range<Int>
    /// The cell its gutter starts in.
    package let gutter: Int
  }

  /// What the patch and its colours were read from.
  private struct Request: Equatable, Sendable {
    var text: String?
    var hunks: [DiffHunk]
    var language: String?
    var path: String?
    var highlighter: (any SyntaxHighlighter)?

    static func == (lhs: Self, rhs: Self) -> Bool {
      let isSameHighlighter =
        if let left = lhs.highlighter, let right = rhs.highlighter {
          left.isSame(as: right)
        } else {
          lhs.highlighter == nil && rhs.highlighter == nil
        }
      return isSameHighlighter && lhs.text == rhs.text && lhs.hunks == rhs.hunks
        && lhs.language == rhs.language && lhs.path == rhs.path
    }
  }

  /// The colours of a line as the old file has it and as the new one does.
  private struct LineTokens: Equatable, Sendable {
    var old: [SyntaxToken] = []
    var new: [SyntaxToken] = []
  }

  /// What a layout was made for.
  private struct Placement: Equatable, Sendable {
    var width: Int?
    var tabWidth: Int
    var wraps: Bool
    var scrollsSideways: Bool
  }

  /// The narrowest block ``DiffMode/auto`` draws in two columns.
  private static let autoSplitColumns = 112

  /// The patch as a text, for the clipboard.
  package private(set) var source = ""
  /// The lines of each column: one, or the old file's and the new file's.
  package private(set) var blocks: [CodeState] = []
  package private(set) var columns: [Column] = []
  package private(set) var entries: [Entry] = []
  package private(set) var rows: [Row] = []
  /// The cells of the widest line number.
  package private(set) var digits = 1
  var copyConfirmation = CopyConfirmation()

  private var request: Request?
  private var patch = DiffPatch("")
  /// The colours of every line of the patch, in its order.
  private var tokens: [LineTokens] = []
  /// Whether every line of the patch came, or every one went.
  private var isOneSided = false
  /// The columns ``entries`` are laid out in; none until they are.
  private var columnCount = 0
  /// The source of each block, and its colours.
  private var texts: [String] = []
  private var textTokens: [[SyntaxToken]] = []
  /// The first row each line of each block takes, and after the last, the block's rows.
  private var lineRows: [[Int]] = []
  private var placement: Placement?

  /// The cells of the gutter: the number, a blank, the sign and a blank.
  package var gutterWidth: Int {
    digits + 3
  }

  /// The rows without the bar, the row that says there are no changes included.
  package var rowCount: Int {
    max(rows.count, 1)
  }

  /// Whether a line is too long for its column and the bar has a row under the lines.
  package var hasBar: Bool {
    blocks.first?.hasBar ?? false
  }

  /// How far the lines of every column have moved. It outlasts the blocks, which a new patch
  /// or a change of columns makes afresh, and every block is given it.
  package private(set) var sideways = SidewaysScroll()

  package init() {}

  /// The row of `block` that shows `part` of its line `index`, `nil` past the line's last.
  package func row(ofLine index: Int, part: Int, in block: Int) -> Int? {
    let row = lineRows[block][index] + part
    return row < lineRows[block][index + 1] ? row : nil
  }

  /// Whether the rows are laid out for `width`.
  package func isPlaced(width: Int) -> Bool {
    placement?.width == width
  }

  /// Takes a new pass of `diff`, `width` cells wide: `nil` for as wide as the diff likes,
  /// which is one column.
  package mutating func reconcile(
    with diff: Diff,
    highlighter: (any SyntaxHighlighter)?,
    tabWidth: Int,
    width: Int?
  ) {
    let request = Request(
      text: diff.hunks.isEmpty ? diff.text : nil, hunks: diff.hunks,
      language: diff.language,
      path: diff.path, highlighter: highlighter)
    if request != self.request {
      self.request = request
      read(diff, with: highlighter)
      columnCount = 0
    }
    let count = splits(diff.mode, width: width) ? 2 : 1
    if count != columnCount {
      compose(split: count == 2)
      columnCount = count
      placement = nil
    }
    place(
      Placement(
        width: width, tabWidth: tabWidth, wraps: diff.wraps,
        scrollsSideways: diff.scrollsSideways ?? true))
  }

  /// The cells `diff` takes at `width`, `nil` for as wide as it likes. It moves nothing.
  package func size(
    of diff: Diff,
    highlighter: (any SyntaxHighlighter)?,
    tabWidth: Int,
    charset: Charset,
    width: Int?
  ) -> TerminalSize {
    var asked = self
    asked.reconcile(
      with: diff, highlighter: highlighter, tabWidth: tabWidth, width: width)
    // A row that stands for lines not shown spans the block. The note that a file ends
    // without a line break stands where a line's source does.
    var spanning = 0
    var note = 0
    for entry in asked.entries {
      guard let label = entry.label(words: diff.wording.diff, charset: charset) else {
        continue
      }
      if case .noNewline = entry {
        note = cellWidth(of: label)
      } else {
        spanning = max(spanning, cellWidth(of: label))
      }
    }
    let natural =
      asked.rows.isEmpty
      ? cellWidth(of: diff.wording.diff.noChanges)
      : asked.gutterWidth + max(asked.blocks.first?.longest ?? 0, note, spanning)
    // Side by side, each column takes its gutter and the longest line of either, and a
    // rule between two blanks parts them.
    let longest = max(asked.blocks.map(\.longest).max() ?? 0, note)
    let paired =
      asked.columns.count == 2 && !asked.rows.isEmpty
      ? 2 * (asked.gutterWidth + longest) + 3 : 0
    let columns = width ?? max(natural, paired)
    // With no width the lines were laid out in one column. Under `auto` a diff that wide
    // is drawn in two, so its rows are those of two.
    if width == nil, asked.splits(diff.mode, width: columns) != (asked.columnCount == 2) {
      asked.reconcile(
        with: diff, highlighter: highlighter, tabWidth: tabWidth, width: columns)
    }
    return TerminalSize(
      columns: columns, rows: asked.rowCount + (asked.hasBar ? 1 : 0))
  }

  /// Moves the lines of every column for an event of the sideways keys or the wheel; `nil`
  /// for any other event, and while every line fits.
  package mutating func moveSideways(_ event: DescribedEvent) -> EventDisposition? {
    guard sideways.canMove, let disposition = sideways.take(event) else {
      return nil
    }
    moveBlocks()
    return disposition
  }

  private mutating func moveBlocks() {
    for block in blocks.indices {
      blocks[block].sideways = sideways
    }
  }

  private func splits(_ mode: DiffMode, width: Int?) -> Bool {
    guard !isOneSided else {
      return false
    }
    return switch mode {
    case .auto: width.map { $0 >= Self.autoSplitColumns } ?? false
    case .split: true
    case .unified: false
    }
  }
}

extension DiffState.Entry {
  /// The words of a row that is not a line of the patch, on one line; `nil` for a line.
  func label(words: Wording.Diff, charset: Charset) -> String? {
    let label: String
    switch self {
    case .lines:
      return nil
    case .noNewline:
      label = words.noNewline
    case .binary:
      label = words.binaryFilesDiffer
    case .file(let path):
      label = path
    case .moved(let isCopy, let from, let to):
      let change = "\(from)\(charset == .ascii ? " -> " : " → ")\(to)"
      label = isCopy ? words.copied(change) : words.renamed(change)
    case .gap(let skipped, let heading):
      label = [skipped.map(words.unchanged), heading].compactMap(\.self)
        .joined(separator: charset == .ascii ? " - " : " · ")
    }
    // A name or a heading from a patch can hold tabs and control characters.
    return String(label.map { $0.asciiValue.map { $0 < 0x20 } == true ? " " : $0 })
  }
}

// MARK: - Reading

extension DiffState {
  /// `hunks` as a unified diff. With a `path`, the two lines that name that file come
  /// first, as git writes them.
  static func text(of hunks: [DiffHunk], path: String? = nil) -> String {
    var body = ""
    // Whether every hunk says the old file, or the new one, has no line at all.
    var creates = true
    var deletes = true
    for hunk in hunks {
      let lines = hunk.signedLines
      guard !lines.isEmpty else {
        continue
      }
      let (old, new) = hunk.ranges
      creates = creates && old == (0, 0)
      deletes = deletes && new == (0, 0)
      body += "@@ -\(old.start),\(old.count) +\(new.start),\(new.count) @@\n"
      for line in lines {
        body += line
        body += "\n"
      }
    }
    guard let path, !body.isEmpty else {
      return body
    }
    return "--- \(creates ? "/dev/null" : name(path, under: "a"))\n"
      + "+++ \(deletes ? "/dev/null" : name(path, under: "b"))\n" + body
  }

  /// `path` as a `---` or `+++` line of git names it: under `side`, in quotes and with C
  /// escapes when it holds a quote, a backslash, a control character or a byte outside
  /// ASCII, and with a tab after it when it holds a space.
  private static func name(_ path: String, under side: String) -> String {
    var name = "\(side)/\(path.drop { $0 == "/" })"
    let isPlain = name.utf8.allSatisfy { byte in
      (0x20..<0x7F).contains(byte) && byte != UInt8(ascii: "\"")
        && byte != UInt8(ascii: "\\")
    }
    if !isPlain {
      var quoted = "\""
      for byte in name.utf8 {
        switch byte {
        case 0x07...0x0D:
          let letters: [Character] = ["a", "b", "t", "n", "v", "f", "r"]
          quoted += "\\\(letters[Int(byte - 0x07)])"
        case UInt8(ascii: "\""), UInt8(ascii: "\\"):
          quoted += "\\\(Character(UnicodeScalar(byte)))"
        case 0x20..<0x7F:
          quoted.unicodeScalars.append(UnicodeScalar(byte))
        default:
          // Three octal digits.
          quoted += "\\\(byte >> 6)\((byte >> 3) & 7)\(byte & 7)"
        }
      }
      name = quoted + "\""
    }
    return path.contains(" ") ? name + "\t" : name
  }

  private mutating func read(_ diff: Diff, with highlighter: (any SyntaxHighlighter)?) {
    patch = diff.hunks.isEmpty ? DiffPatch(diff.text ?? "") : DiffPatch(hunks: diff.hunks)
    source =
      diff.hunks.isEmpty ? diff.text ?? "" : Self.text(of: diff.hunks, path: diff.path)

    tokens = []
    var kinds: Set<DiffPatch.Line.Kind> = []
    var largest = 0
    for file in patch.files {
      var code = Code("")
      code.language = diff.language
      code.path = diff.path ?? file.newPath ?? file.oldPath
      let grammar = code.grammar
      for hunk in file.hunks {
        let first = tokens.count
        tokens.append(contentsOf: repeatElement(LineTokens(), count: hunk.lines.count))
        for line in hunk.lines {
          kinds.insert(line.kind)
          largest = max(largest, line.oldNumber ?? 0, line.newNumber ?? 0)
        }
        guard let highlighter, let grammar else {
          continue
        }
        func colour(
          leavingOut kind: DiffPatch.Line.Kind,
          into side: WritableKeyPath<LineTokens, [SyntaxToken]>
        ) {
          let places = hunk.lines.indices.filter { hunk.lines[$0].kind != kind }
          let text = places.map { hunk.lines[$0].text + "\n" }.joined()
          let lines = SyntaxLines(
            text, tokens: highlighter.tokens(for: text, language: grammar)
          ).lines
          for (place, line) in zip(places, lines) {
            tokens[first + place][keyPath: side] = line.tokens
          }
        }
        colour(leavingOut: .added, into: \.old)
        colour(leavingOut: .removed, into: \.new)
      }
    }
    digits = String(largest).count
    isOneSided = kinds == [.added] || kinds == [.removed]
  }

  /// Lays the lines of the patch out in one column, or in two.
  private mutating func compose(split: Bool) {
    entries = []
    texts = Array(repeating: "", count: split ? 2 : 1)
    textTokens = Array(repeating: [], count: texts.count)
    var counts = [Int](repeating: 0, count: texts.count)
    var next = 0

    /// The line at `place` of the patch, added to `block` with its number on `side`.
    func add(
      _ line: DiffPatch.Line, at place: Int, to block: Int, isOld: Bool
    ) -> Line {
      let start = texts[block].utf8.count
      texts[block] += line.text
      texts[block] += "\n"
      for token in isOld ? tokens[place].old : tokens[place].new {
        textTokens[block].append(
          SyntaxToken(
            range: (start + token.range.lowerBound)..<(start + token.range.upperBound),
            role: token.role))
      }
      defer { counts[block] += 1 }
      return Line(
        kind: line.kind, number: isOld ? line.oldNumber : line.newNumber,
        changed: line.changed, index: counts[block])
    }

    for (fileIndex, file) in patch.files.enumerated() {
      let isMoved = file.change == .renamed || file.change == .copied
      if isMoved, let from = file.oldPath, let to = file.newPath {
        entries.append(.moved(isCopy: file.change == .copied, from: from, to: to))
      } else if fileIndex > 0 {
        entries.append(.file(file.newPath ?? file.oldPath ?? ""))
      }
      if file.isBinary {
        entries.append(.binary)
      }
      for (hunkIndex, hunk) in file.hunks.enumerated() {
        if hunkIndex > 0, hunk.skippedLines != 0 {
          entries.append(.gap(skipped: hunk.skippedLines, heading: hunk.heading))
        }
        let first = next
        next += hunk.lines.count
        guard split else {
          for (offset, line) in hunk.lines.enumerated() {
            let shown = add(line, at: first + offset, to: 0, isOld: line.kind == .removed)
            entries.append(.lines(shown, nil))
            if line.endsWithoutNewline {
              entries.append(.noNewline(first: true, second: false))
            }
          }
          continue
        }
        var index = 0
        while index < hunk.lines.count {
          let line = hunk.lines[index]
          if line.kind == .context {
            let old = add(line, at: first + index, to: 0, isOld: true)
            let new = add(line, at: first + index, to: 1, isOld: false)
            entries.append(.lines(old, new))
            if line.endsWithoutNewline {
              entries.append(.noNewline(first: true, second: true))
            }
            index += 1
            continue
          }
          var removed: [Int] = []
          var added: [Int] = []
          while index < hunk.lines.count, hunk.lines[index].kind != .context {
            if hunk.lines[index].kind == .removed {
              removed.append(index)
            } else {
              added.append(index)
            }
            index += 1
          }
          for pair in 0..<max(removed.count, added.count) {
            let old = pair < removed.count ? removed[pair] : nil
            let new = pair < added.count ? added[pair] : nil
            entries.append(
              .lines(
                old.map { add(hunk.lines[$0], at: first + $0, to: 0, isOld: true) },
                new.map { add(hunk.lines[$0], at: first + $0, to: 1, isOld: false) }))
            let endsOld = old.map { hunk.lines[$0].endsWithoutNewline } ?? false
            let endsNew = new.map { hunk.lines[$0].endsWithoutNewline } ?? false
            if endsOld || endsNew {
              entries.append(.noNewline(first: endsOld, second: endsNew))
            }
          }
        }
      }
    }
    blocks = Array(repeating: CodeState(), count: texts.count)
  }
}

// MARK: - Layout

extension DiffState {
  private mutating func place(_ placement: Placement) {
    guard placement != self.placement else {
      return
    }
    self.placement = placement
    let width = placement.width ?? .max
    let gutter = gutterWidth
    let room: Int
    if blocks.count == 2 {
      // The divider takes a cell, and a blank stands on each side of it. A column too
      // narrow for its gutter is cut at its edge.
      let divider = max((width - 1) / 2, 0)
      columns = [
        Column(cells: 0..<divider, gutter: 0),
        Column(cells: min(divider + 1, width)..<width, gutter: divider + 2),
      ]
      room = min(divider - gutter - 1, width - divider - 2 - gutter)
    } else {
      columns = [Column(cells: 0..<width, gutter: 0)]
      room = width - gutter
    }

    func lay(_ block: Int, beside: Int) {
      var code = Code(texts[block])
      code.wraps = placement.wraps
      code.scrollsSideways = placement.scrollsSideways
      blocks[block].reconcile(
        with: code, tokens: textTokens[block], tabWidth: placement.tabWidth,
        width: max(room, 0), height: nil, longestBeside: beside)
    }
    lay(0, beside: 0)
    if blocks.count == 2 {
      lay(1, beside: blocks[0].longest)
      lay(0, beside: blocks[1].longest)
    }
    // The first block was laid beside the other's longest line, so it knows the widest of
    // all, and each column has the same room.
    if let first = blocks.first {
      sideways.fit(content: first.sideways.content, viewport: first.sideways.viewport)
      moveBlocks()
    }

    lineRows = blocks.map { block in
      var starts: [Int] = []
      for row in 0..<block.rowCount {
        if case .line(_, part: 0) = block.row(at: row) {
          starts.append(row)
        }
      }
      starts.append(block.rowCount)
      return starts
    }

    rows = []
    for (index, entry) in entries.enumerated() {
      var parts = 1
      if case .lines(let first, let second) = entry {
        for (block, line) in [first, second].enumerated() {
          if let line {
            parts = max(
              parts, lineRows[block][line.index + 1] - lineRows[block][line.index])
          }
        }
      }
      for part in 0..<parts {
        rows.append(Row(entry: index, part: part))
      }
    }
  }
}
