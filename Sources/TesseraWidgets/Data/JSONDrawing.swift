@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where the parts of a ``JSON``'s rows stand in a width: which values stand whole in their
/// row and which fold, and the rows of text an unfolded one has under its key.
///
/// Every answer reads only the value asked about, and of that no more than a row can show,
/// except the rows of text, which are asked of an unfolded value alone.
struct JSONLayout: Sendable {
  /// The cells before the first level: the bar and a blank.
  static let gutter = 2
  /// The cells one level takes, and the chevron and its blank.
  static let indent = 2
  /// The blanks between a key and its value.
  static let gap = 2
  /// The most cells an object or a list takes and still stands whole in its row.
  static let wholeLimit = 60

  let tree: JSONTree
  /// The cells the rows have.
  let width: Int
  let wording: Wording

  static func hasLineBreak(_ string: String) -> Bool {
    string.utf8.contains { $0 == UInt8(ascii: "\n") || $0 == UInt8(ascii: "\r") }
  }

  /// How many lines `string` has, a break at its end starting none.
  static func lineCount(of string: String) -> Int {
    var count = 0
    var isOpen = false
    for character in string {
      if character == "\n" || character == "\r\n" || character == "\r" {
        count += 1
        isOpen = false
      } else {
        isOpen = true
      }
    }
    return count + (isOpen ? 1 : 0)
  }

  /// `string` as cells can hold it: a tab is a blank, a carriage return that is not before
  /// a line feed is a break, and any other character that steers a terminal is written as
  /// its escape.
  private static func drawable(_ string: String) -> String {
    var drawable = String.UnicodeScalarView()
    var isAfterReturn = false
    for scalar in string.unicodeScalars {
      defer { isAfterReturn = scalar == "\r" }
      switch scalar {
      case "\n":
        if !isAfterReturn {
          drawable.append(scalar)
        }
      case "\r":
        drawable.append("\n")
      case "\t":
        drawable.append(" ")
      default:
        if scalar.steersTerminal {
          drawable.append(contentsOf: JSONTree.escape(control: scalar).unicodeScalars)
        } else {
          drawable.append(scalar)
        }
      }
    }
    return String(drawable)
  }

  /// The count of entries or of lines that follows the key of a value that folds, nil when
  /// it has none.
  func count(of value: Int) -> String? {
    let node = tree.nodes[value]
    switch node.value {
    case .array where node.childCount > 0:
      return "(\(node.childCount))"
    case .string(let string) where Self.hasLineBreak(string):
      let lines = Self.lineCount(of: string)
      return lines > 1 ? wording.lines.inText(lines) : nil
    default:
      return nil
    }
  }

  /// The key of the value at `value` as its row shows it, and the cells its column takes: a
  /// list's index right-aligned, an object's name as wide as the widest beside it. The
  /// outermost value has none.
  func key(of value: Int) -> (text: String, cells: Int, isIndex: Bool) {
    let node = tree.nodes[value]
    guard let parent = node.parent else {
      return ("", 0, false)
    }
    switch node.key {
    case .index(let index):
      let text = String(index)
      let cells = String(max(tree.nodes[parent].childCount - 1, 0)).count
      return (
        String(repeating: " ", count: max(cells - text.count, 0)) + text, cells, true
      )
    case .name(let name):
      return (JSONTree.written(name: name), tree.nodes[parent].nameColumn, false)
    case nil:
      return ("", 0, false)
    }
  }

  /// Whether the name of the value at `value` is wider than a tree's column of names.
  func hasLongKey(_ value: Int) -> Bool {
    guard case .name(let name)? = tree.nodes[value].key else {
      return false
    }
    let written = JSONTree.written(name: name)
    let shown = written.prefix(JSONTree.widestName + 1)
    // A name cut here is taken as too wide, as characters may take no cell.
    return shown.endIndex < written.endIndex
      || cellWidth(of: String(shown)) > JSONTree.widestName
  }

  /// The cells a row of the key of an unfolded value has when its name is too wide for the
  /// column: those after the chevron, less what its count takes on the first row.
  func keyRoom(of value: Int) -> Int {
    let count = count(of: value).map { Self.gap + cellWidth(of: $0) } ?? 0
    let column = chevronColumn(level: tree.level(of: value)) + Self.indent
    return max(width - column - count, 1)
  }

  /// The rows such a key takes, the whole of it wrapped.
  func keyRows(of value: Int) -> [String] {
    let written = key(of: value).text
    return TextRows(written).wrappedRows(in: keyRoom(of: value)).map {
      String(written[$0])
    }
  }

  /// The column of the chevron of a value at `level`.
  func chevronColumn(level: Int) -> Int {
    Self.gutter + Self.indent * level
  }

  /// The column the value at `value` starts in, after its key.
  func valueColumn(of value: Int) -> Int {
    let cells = key(of: value).cells
    return chevronColumn(level: tree.level(of: value)) + Self.indent
      + (cells == 0 ? 0 : cells + Self.gap)
  }

  /// Whether the value at `value` has a chevron: it does not stand whole in its row.
  func folds(_ value: Int) -> Bool {
    if hasLongKey(value) {
      return true
    }
    let node = tree.nodes[value]
    var limit = max(width - valueColumn(of: value), 0)
    switch node.value {
    case .array, .object:
      guard node.childCount > 0 else {
        return false
      }
      limit = min(limit, Self.wholeLimit)
    case .string(let string):
      if Self.hasLineBreak(string) {
        return true
      }
    case .bool, .null, .number:
      break
    }
    var written = JSONSummary(limit: limit)
    written.write(value, of: tree, isWhole: true)
    return written.isCut || written.width > limit
  }

  /// The rows under the first row of the value at `value` while it is unfolded: what a
  /// long name has left, then the value's own rows.
  func rows(under value: Int) -> [String] {
    (hasLongKey(value) ? Array(keyRows(of: value).dropFirst()) : []) + text(of: value)
  }

  /// The rows of text of the value at `value`: a string wrapped at words with its breaks
  /// kept, or another value that did not fit its row. An object or a list with entries has
  /// none, its entries following.
  private func text(of value: Int) -> [String] {
    let node = tree.nodes[value]
    let column = chevronColumn(level: tree.level(of: value) + 1) + Self.gap
    let room = max(width - column, 1)
    let written: String
    switch node.value {
    case .array: return node.childCount > 0 ? [] : ["[]"]
    case .object: return node.childCount > 0 ? [] : ["{}"]
    case .string(let string): written = string.isEmpty ? "\"\"" : Self.drawable(string)
    case .bool(let bool): written = "\(bool)"
    case .null: written = "null"
    case .number(let spelling): written = spelling
    }
    var rows = TextRows(written).wrappedRows(in: room).map {
      String(written[$0])
    }
    // A break at the end starts no line.
    if written.last == "\n", rows.count > 1 {
      rows.removeLast()
    }
    return rows
  }

  /// What ``JSONState`` asks of the value at `value`: nil when it stands whole, else what
  /// makes the rows under its first.
  func fit(_ value: Int) -> (() -> [String])? {
    folds(value) ? { rows(under: value) } : nil
  }
}

/// The styles of the parts of a value written on a row.
struct JSONStyles: Sendable {
  var constant = Style()
  var key = Style()
  var mark = Style()
  var punctuation = Style()
  var string = Style()
  /// What a cut or a fold leaves out, in the charset.
  var ellipsis = Charset.unicode.truncationMark

  init() {}

  init(_ environment: EnvironmentValues) {
    let roles = environment.styleRoles
    constant = roles[.syntaxConstant]
    key = roles[.primary]
    mark = roles[.secondary]
    punctuation = roles[.syntaxPunctuation]
    string = roles[.syntaxString]
    ellipsis = environment.charset.truncationMark
  }
}

/// A value written on one line, up to the first part that passes a limit of cells.
struct JSONSummary {
  private struct Part {
    var line: RowLine
    /// Whether a cut leaves the part out rather than splitting it.
    var isAtomic: Bool
  }

  private var parts: [Part] = []
  private(set) var width = 0
  /// Whether a name, a number or a string was too long to be written whole.
  private(set) var isCut = false
  private let limit: Int
  private let styles: JSONStyles

  private var isFull: Bool { width > limit }

  init(limit: Int, styles: JSONStyles = JSONStyles()) {
    self.limit = limit
    self.styles = styles
  }

  mutating func add(_ text: String, _ style: Style) {
    add(RowLine([RowRun(text: text, style: style)]), isAtomic: false)
  }

  /// No more of `text` than the limit can show, noting what is left out. A character may
  /// take no cell, so what is left can measure as fitting.
  mutating func head(of text: String) -> String {
    let head = text.prefix(max(limit, 0) + 1)
    isCut = isCut || head.endIndex < text.endIndex
    return String(head)
  }

  private mutating func add(_ line: RowLine, isAtomic: Bool) {
    guard !isFull else {
      return
    }
    width += line.width
    parts.append(Part(line: line, isAtomic: isAtomic))
  }

  /// Writes the value at `value` of `tree`: in full when `isWhole`, else an object or a
  /// list inside it as `{…}` or `[…]`.
  mutating func write(
    _ value: Int, of tree: JSONTree, isWhole: Bool, isInside: Bool = false
  ) {
    let node = tree.nodes[value]
    switch node.value {
    case .array, .object:
      let isObject = node.value == .object
      let open = isObject ? "{" : "["
      let close = isObject ? "}" : "]"
      if node.childCount == 0 {
        add(
          RowLine([RowRun(text: open + close, style: styles.punctuation)]), isAtomic: true
        )
        return
      }
      if isInside && !isWhole {
        add(
          RowLine([
            RowRun(text: open, style: styles.punctuation),
            RowRun(text: styles.ellipsis, style: styles.mark),
            RowRun(text: close, style: styles.punctuation),
          ]), isAtomic: true)
        return
      }
      add(open, styles.punctuation)
      var isFirst = true
      for child in tree.children(of: value) {
        guard !isFull else {
          return
        }
        if !isFirst {
          add(",", styles.punctuation)
          add(" ", Style())
        }
        isFirst = false
        if case .name(let name)? = tree.nodes[child].key {
          let name = head(of: name)
          add(JSONTree.written(name: name), styles.key)
          add(":", styles.punctuation)
          add(" ", Style())
        }
        write(child, of: tree, isWhole: isWhole, isInside: true)
      }
      add(close, styles.punctuation)
    case .bool(let bool):
      add("\(bool)", styles.constant)
    case .null:
      add("null", styles.constant)
    case .number(let spelling):
      let spelling = head(of: spelling)
      add(spelling, styles.constant)
    case .string(let string):
      let string = head(of: string)
      add(JSONTree.quoted(string), styles.string)
    }
  }

  /// The line in `room` cells. One that is too long is cut with the mark in the last cell,
  /// a part that cannot be split leaving blanks in its place.
  func line(in room: Int) -> RowLine {
    var line = RowLine()
    guard room > 0 else {
      return line
    }
    guard isCut || width > room else {
      for part in parts {
        line.append(part.line)
      }
      return line
    }
    let kept = room - cellWidth(of: styles.ellipsis)
    var used = 0
    for part in parts {
      let cells = part.line.width
      guard used + cells <= kept else {
        if !part.isAtomic {
          line.append(part.line.cropped(to: kept - used))
        }
        break
      }
      line.append(part.line)
      used += cells
    }
    line = line.padded(to: kept)
    line.append(styles.ellipsis, styles.mark)
    return line
  }
}

/// The sizes measured of one tree with some folds and words.
struct JSONMeasures {
  enum Measure: Hashable {
    case lineCount(width: Int)
    case naturalWidth(cutMark: String)
  }

  var unfolded: Set<Int> = []
  var lines: Wording.Lines?
  var sizes: [Measure: Int] = [:]
}

/// The rows of a ``JSON`` drawn in a state: those in view, each built from its value alone,
/// and the scroll mark beside them when the rows overflow the height.
struct JSONDrawing: Equatable, Sendable {
  /// The fewest cells the rows leave a scroll mark in: a cell of row, a blank and the
  /// mark's.
  static let markCells = 3
  /// The width the rows are measured at when none is offered.
  static let unofferedWidth = 80

  /// Told of each row built, for a test that counts them.
  @TaskLocal static var onRow: (@Sendable () -> Void)?

  /// Where `content` comes from, which keeps the sizes measured of it.
  var source: JSON.Source?
  let content: Result<JSONTree, JSONTree.Failure>
  let open: Int
  let state: JSONState
  let isFocused: Bool
  var wording = Wording()

  /// The state with its lines laid out for `width` cells and `height` lines, every line
  /// when `height` is nil. Rows that overflow the height leave two cells for the mark.
  func laid(width: Int, height: Int?) -> JSONState {
    func laid(_ cells: Int) -> JSONState {
      var rows = state
      let tree = (try? content.get()) ?? rows.tree ?? JSONTree(.null)
      let layout = JSONLayout(tree: tree, width: cells, wording: wording)
      rows.update(
        content, open: open, width: cells, height: height, wording: wording,
        fit: layout.fit)
      return rows
    }
    guard let height, width >= Self.markCells else {
      return laid(width)
    }
    let narrow = width - 2
    if isKnownToOverflow(width: width, height: height) {
      return laid(narrow)
    }
    // The full width is tried on a copy: its rows may hold a cursor and folds otherwise
    // than those beside a mark.
    let full = laid(width)
    guard full.lines.count > height else {
      return full
    }
    var rows = laid(narrow)
    rows.overflowed = TerminalSize(columns: width, rows: height)
    return rows
  }

  /// Whether the rows are known to take more than `height` lines in `width` cells, as they
  /// did the last time they were laid out, with nothing laid out to learn it.
  func isKnownToOverflow(width: Int, height: Int) -> Bool {
    guard case .success(let tree) = content, tree == state.tree, open == state.open,
      let overflowed = state.overflowed
    else {
      return false
    }
    return overflowed.columns == width && height <= overflowed.rows
  }

  /// The widest row at ``unofferedWidth``, every row read.
  func naturalWidth(in environment: EnvironmentValues) -> Int {
    measured(.naturalWidth(cutMark: environment.charset.truncationMark)) {
      let state = laid(width: Self.unofferedWidth, height: nil)
      return state.lines.indices.map {
        row(at: $0, of: state, width: nil, in: environment).width
      }.max() ?? 0
    }
  }

  /// The lines the rows take in `width` cells, all of them in view.
  func lineCount(width: Int) -> Int {
    measured(.lineCount(width: width)) { laid(width: width, height: nil).lines.count }
  }

  /// What `make` reads from every row, kept from one layout to the next: a stack asks for
  /// it at each key, and a cursor move changes none of it. Before the state has this tree
  /// and these folds there is nothing to keep it by.
  private func measured(_ measure: JSONMeasures.Measure, _ make: () -> Int) -> Int {
    guard let source, case .success(let tree) = content, tree == state.tree,
      open == state.open
    else { return make() }
    return source.measured(
      measure, unfolded: state.unfolded, lines: wording.lines, make)
  }

  /// The rows of a view of `width` by `height`. Only those in `seen`, the rows of the view
  /// that are in sight, are built; the rows before them are left empty.
  func frame(
    width: Int, height: Int, seen: Range<Int>? = nil, in environment: EnvironmentValues
  ) -> [RowLine] {
    let state = laid(width: width, height: height)
    let count = state.lines.count
    let first = state.offset
    let rows = max(min(height, count - first), 0)
    let built = (seen ?? 0..<rows).clamped(to: 0..<rows)
    let hasMark = count > height && width >= Self.markCells
    let filled = hasMark ? width - 1 : width
    var lines = [RowLine](repeating: RowLine(), count: built.lowerBound)
    lines += built.map { line in
      row(at: first + line, of: state, width: filled, in: environment)
    }
    guard hasMark else {
      return lines
    }
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: count, viewportExtent: height,
      effectiveOffset: first)
    let thumb = indicator.thumb(track: rows)
    for row in built {
      // The rows are drawn on no fill but their own, and the bar with them.
      let mark = indicator.cell(row, of: thumb, on: .default, in: environment)
      lines[row] =
        lines[row].padded(to: filled)
        + RowLine([RowRun(text: mark.text, style: mark.style)])
    }
    return lines
  }

  /// The line `line` of `state`, with the fill of the cursor or of the pointer over
  /// `filled` cells, or as long as what it holds when `filled` is nil.
  private func row(
    at line: Int, of state: JSONState, width filled: Int?,
    in environment: EnvironmentValues
  ) -> RowLine {
    Self.onRow?()
    let lines = state.lines
    guard let tree = state.tree else {
      return RowLine()
    }
    let value = lines[line]
    let node = tree.nodes[value]
    let layout = JSONLayout(tree: tree, width: state.width, wording: wording)
    let roles = environment.styleRoles
    let charset = environment.charset
    let styles = JSONStyles(environment)
    let level = tree.level(of: value)
    let span = state.span(of: value)
    let isHead = line == span.lowerBound
    let isCursor = isHead && value == state.cursor
    let isHovered = !isCursor && filled != nil && line == environment.hoveredPart

    var row = RowLine()
    row.append(
      isCursor ? GlyphMark.selectionBar.glyph(in: charset).text : " ",
      isCursor ? roles.currentRowBar(isFocused: isFocused) : Style())
    row.append(" ")
    let rail = GlyphMark.rail.glyph(in: charset).text
    for _ in 0..<(isHead ? level : level + 1) {
      row.append(rail, roles[.border])
      row.append(" ")
    }

    if !isHead {
      let index = line - span.lowerBound - 1
      let text = state.text(of: value)[index]
      let keyRows = layout.hasLongKey(value) ? layout.keyRows(of: value).count - 1 : 0
      if index < keyRows {
        row.append(text, styles.key)
      } else {
        row.append(String(repeating: " ", count: JSONLayout.gap))
        let style =
          switch node.value {
          case .array, .object: styles.punctuation
          case .string: styles.string
          case .bool, .null, .number: styles.constant
          }
        row.append(text, style)
      }
    } else {
      let folds = layout.folds(value)
      // Unfolded and foldable: a value that has lines of its own or entries below it.
      let isUnfolded = folds && state.unfolded.contains(value)
      if folds {
        let mark =
          isUnfolded ? GlyphMark.disclosureExpanded : GlyphMark.disclosureCollapsed
        row.append(mark.glyph(in: charset).text, styles.mark)
      } else {
        row.append(" ", styles.mark)
      }
      row.append(" ")
      appendKey(
        of: value, in: layout, unfolded: isUnfolded, to: &row,
        hover: isHovered ? roles.hovered(Style(), isLabel: true) : nil, styles: styles)
      appendValue(
        value, in: layout, folds: folds, unfolded: isUnfolded, to: &row, styles: styles)
    }

    guard let filled else {
      return row
    }
    row = row.cropped(to: filled)
    if isCursor {
      return row.filled(roles.currentRowFill(isFocused: isFocused), from: 1, to: filled)
    }
    return isHovered ? row.hovered(to: filled, roles: roles) : row
  }

  /// The key of the value at `value` and the blanks after it. A name wider than the column
  /// is cut in it, and once the value is unfolded starts here and is written whole.
  private func appendKey(
    of value: Int, in layout: JSONLayout, unfolded: Bool, to row: inout RowLine,
    hover: Style?, styles: JSONStyles
  ) {
    let key = layout.key(of: value)
    guard key.cells > 0 else {
      return
    }
    let style = key.isIndex ? styles.mark : styles.key
    var label = RowLine([RowRun(text: key.text, style: style)])
    var cells = key.cells
    if layout.hasLongKey(value) {
      if unfolded {
        label = RowLine([RowRun(text: layout.keyRows(of: value)[0], style: style)])
        cells = min(cells, layout.keyRoom(of: value))
      } else {
        var written = JSONSummary(limit: cells, styles: styles)
        let head = written.head(of: key.text)
        written.add(head, style)
        label = written.line(in: cells)
      }
    }
    label = label.padded(to: cells, style: style)
    if let hover {
      label = label.restyled(hover, from: 0)
    }
    row.append(label)
    row.append(String(repeating: " ", count: JSONLayout.gap))
  }

  /// What follows the key: the value whole or its start, or, once unfolded, only the count
  /// of a list's entries or of a string's lines.
  private func appendValue(
    _ value: Int, in layout: JSONLayout, folds: Bool, unfolded: Bool,
    to row: inout RowLine,
    styles: JSONStyles
  ) {
    let count = folds ? layout.count(of: value) : nil
    if unfolded {
      if let count {
        row.append(count, styles.mark)
      }
      return
    }
    let room = max(layout.width - row.width, 0)
    var written = JSONSummary(limit: room, styles: styles)
    if let count {
      written.add(count, styles.mark)
      written.add(String(repeating: " ", count: JSONLayout.gap), Style())
    }
    written.write(value, of: layout.tree, isWhole: !folds)
    row.append(written.line(in: room))
  }
}

/// A text that is not JSON, as ``Code`` draws it, and, unless more of it is coming, what is
/// wrong and where, with that line marked. The words stand above the code, or below it for a
/// text that was seen arriving. Where the code has less height than its lines, it scrolls,
/// takes the focus and starts with the wrong line in view.
struct JSONText: View {
  /// `nil` while more of the text is coming.
  let failure: JSONTree.Failure?
  /// The text without its byte order mark, which is what ``JSONTree/Failure`` counts in.
  let text: String
  let isExplainedBelow: Bool
  /// The same number for a text and for one that goes on from it.
  let reading: Int

  var body: some View {
    EnvironmentReader { environment in
      // The code keeps its place among these children, and with it its scroll.
      JSONMistakeLayout(isMessageBelow: isExplainedBelow) {
        if let failure, !isExplainedBelow {
          message(failure, in: environment)
        }
        code(in: environment)
        if let failure, isExplainedBelow {
          message(failure, in: environment)
        }
      }
      .frame(maxWidth: .max, alignment: .leading)
    }
  }

  private func code(in environment: EnvironmentValues) -> Code {
    guard let failure else {
      var code = Code(text).language("json").lineNumbers()
      code.reading = reading
      return code
    }
    let excerpt = failure.excerpt(of: text, mark: environment.charset.truncationMark)
    var spot = CodeSpot(line: failure.line, column: excerpt.column)
    // What was on screen while the text arrived does not move to say what is wrong.
    spot.leavesLineInView = isExplainedBelow
    var code = Code(excerpt.text).language("json").lineNumbers()
      .marks([CodeMark(line: failure.line, tone: .error)])
      .showing(spot)
    code.reading = reading
    return code
  }

  private func message(
    _ failure: JSONTree.Failure, in environment: EnvironmentValues
  ) -> some View {
    let mark = Tone.error.mark(in: environment.charset)
    let style = environment.styleRoles[.error]
    return HStack(alignment: .top, spacing: 0) {
      TextRows(mark.beforeLabel, style: style)
      TextRows(environment.wording.json.message(failure), style: style)
    }
  }
}

/// The message of a mistake and the code, a blank row between. A block too low for all of it
/// gives up the blank row, then the code: what is wrong is what stays.
private struct JSONMistakeLayout: Layout {
  let isMessageBelow: Bool

  /// The message, `nil` while there is none, and the code.
  private func parts(
    of subviews: Subviews
  ) -> (message: Subviews.Subview?, code: Subviews.Subview) {
    guard subviews.count > 1 else {
      return (nil, subviews[0])
    }
    return isMessageBelow ? (subviews[1], subviews[0]) : (subviews[0], subviews[1])
  }

  /// The blank row and the rows of the code, in `height` rows with `message` of them taken.
  private func split(_ height: Int, message: Int) -> (gap: Int, code: Int) {
    let gap = height - message >= 2 ? 1 : 0
    return (gap, max(height - message - gap, 0))
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let (message, code) = parts(of: subviews)
    guard let message else {
      return code.sizeThatFits(proposal)
    }
    let said = message.sizeThatFits(ProposedSize(width: proposal.width, height: nil))
    let room = proposal.height.map { split($0, message: said.rows) }
    let shown = code.sizeThatFits(ProposedSize(width: proposal.width, height: room?.code))
    let rows = said.rows + (room?.gap ?? 1) + min(shown.rows, room?.code ?? shown.rows)
    return TerminalSize(
      columns: max(said.columns, shown.columns),
      rows: min(rows, proposal.height ?? rows))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let (message, code) = parts(of: subviews)
    let width = bounds.size.columns
    guard let message else {
      code.place(
        at: bounds.origin,
        proposal: ProposedSize(width: width, height: bounds.size.rows))
      return
    }
    let said = message.sizeThatFits(ProposedSize(width: width, height: nil)).rows
    let room = split(bounds.size.rows, message: said)
    let shown = min(
      code.sizeThatFits(ProposedSize(width: width, height: room.code)).rows, room.code)
    func row(_ offset: Int) -> TerminalPosition {
      TerminalPosition(column: bounds.origin.column, row: bounds.origin.row + offset)
    }
    let codeAt = row(isMessageBelow ? 0 : said + room.gap)
    let messageAt = row(isMessageBelow ? shown + room.gap : 0)
    code.place(at: codeAt, proposal: ProposedSize(width: width, height: shown))
    message.place(
      at: messageAt,
      proposal: ProposedSize(width: width, height: min(said, bounds.size.rows)))
  }
}

extension JSONTree.Failure {
  /// `text` as ``Code`` is given it, and the column of the mistake there.
  ///
  /// `Code` draws only the first ``CodeState/lineByteLimit`` bytes of a line. A mistake
  /// near that limit or past it has its line cut to the stretch around it, between whole
  /// characters, with `mark` at each end that is cut.
  func excerpt(of text: String, mark: String) -> (text: String, column: Int) {
    let limit = CodeState.lineByteLimit
    let utf8 = text.utf8
    var start = utf8.startIndex
    for _ in 1..<line {
      guard let newline = utf8[start...].firstIndex(of: 0x0A) else {
        return (text, column)
      }
      start = utf8.index(after: newline)
    }
    let end = utf8[start...].firstIndex(of: 0x0A) ?? utf8.endIndex
    guard utf8.distance(from: start, to: end) > limit else {
      return (text, column)
    }
    let whole = Substring(utf8[start..<end])
    let spot =
      whole.index(whole.startIndex, offsetBy: column - 1, limitedBy: whole.endIndex)
      ?? whole.endIndex
    let offset = whole.utf8.distance(from: whole.startIndex, to: spot)
    // Near the limit, what follows the mistake would be left out.
    guard offset > limit - limit / 16 else {
      return (text, column)
    }
    // Half for each side, less the marks.
    let reach = limit / 2 - 16
    /// The start of the character that holds the byte at `offset` of the line.
    func boundary(_ offset: Int) -> String.Index {
      let index = whole.utf8.index(whole.startIndex, offsetBy: offset)
      return index == whole.endIndex
        ? index : whole.index(before: whole.index(after: index))
    }
    let from = boundary(offset - reach)
    let to = boundary(min(offset + reach, whole.utf8.count))
    let head = from == whole.startIndex ? "" : mark
    let tail = to == whole.endIndex ? "" : mark
    var cut = String(text[..<start])
    cut += head
    cut += whole[from..<to]
    cut += tail
    cut += text[end...]
    return (cut, head.count + whole[from..<spot].count + 1)
  }
}

extension Wording.JSON {
  /// Where `failure` is and why, in one sentence.
  func message(_ failure: JSONTree.Failure) -> String {
    let reason =
      switch failure.reason {
      case .blank: ""
      case .bracketMismatch: bracketMismatch
      case .colonMissing: colonMissing
      case .commaExtra: commaExtra
      case .commaMissing: commaMissing
      case .notAValue: notAValue
      case .quoteMissing: quoteMissing
      case .textAfterEnd: textAfterEnd
      case .tooDeep: tooDeep
      case .unclosed: unclosed
      case .unexpected: unexpected
      case .valueMissing: valueMissing
      }
    return mistake(failure.line, failure.column, reason)
  }
}

/// A JSON tree drawn in the cells it is given: the width it is offered, and the height it is
/// offered down to one row, scrolling the rows that do not fit.
struct JSONLeaf: Equatable, LeafView {
  typealias Body = Never

  let drawing: JSONDrawing

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    // Rows known to overflow take the height they are offered, and none is laid out.
    if let width = proposal.width, let height = proposal.height,
      drawing.isKnownToOverflow(width: width, height: height)
    {
      return TerminalSize(columns: width, rows: max(height, 1))
    }
    let width = proposal.width ?? drawing.naturalWidth(in: environment)
    let natural = drawing.lineCount(width: proposal.width ?? JSONDrawing.unofferedWidth)
    let height = proposal.height.map { max(min(natural, $0), min(natural, 1)) } ?? natural
    // The scroll mark takes two cells of its own, so a tree of no set width is that wider.
    let mark = proposal.width == nil && natural > height ? 2 : 0
    return TerminalSize(columns: width + mark, rows: height)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard let seen = region.visibleBounds else {
      return
    }
    let lines = drawing.frame(
      width: size.columns, height: size.rows,
      seen: seen.origin.row..<seen.origin.row + seen.size.rows, in: environment)
    for (row, line) in lines.enumerated() where row < size.rows {
      var column = 0
      for run in line.runs {
        region.write(
          run.text, at: TerminalPosition(column: column, row: row), style: run.style)
        column += cellWidth(of: run.text)
      }
    }
  }
}
