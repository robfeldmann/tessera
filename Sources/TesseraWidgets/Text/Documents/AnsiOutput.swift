import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer

/// What a program printed, as lines of styled text.
///
/// Escape sequences become styles and links, and those that move the cursor along its line
/// or erase in it have the line written over, as a carriage return and a backspace do. A tab
/// goes to the next multiple of eight cells. There is no screen: a sequence that moves the
/// cursor to another line or does anything else is dropped, as is every other control
/// character. A line is as long as the program made it.
package struct AnsiOutput: Equatable, Sendable {
  /// The part of a sequence the reader is in between two characters.
  private enum Mode: Equatable, Sendable {
    /// After `ESC [`; the parameters gather in `sequence`.
    case controlSequence
    /// After `ESC P`; dropped up to its terminator.
    case deviceString
    /// After `ESC`.
    case escape
    /// After `ESC` and an intermediate, such as the `(` that picks a character set.
    case escapeIntermediate
    /// After `ESC X`, `ESC ^` or `ESC _`; dropped up to its terminator or the line's end.
    case ignoredString
    /// After `ESC ]`; the command gathers in `sequence`.
    case operatingSystemCommand
    case text
  }

  /// One cell of the line being written.
  private struct Cell: Equatable, Sendable {
    /// A cell nothing was printed to. It draws as a blank, and not at all at a line's end.
    static let empty = Self(text: "", pen: 0)
    /// The second cell of the wide character before it.
    static let tail = Self(text: "", pen: -1)

    var text: String
    /// An index into `pens`.
    var pen: Int32

    var isTail: Bool { pen < 0 }
  }

  /// What a reading changed.
  package enum Change: Equatable, Sendable {
    /// Text was added: the first `keeping` lines are as they were.
    case appended(keeping: Int)
    /// The text is another, read from the top.
    case replaced
    /// No text was added.
    case unchanged
  }

  /// What characters are printed with.
  struct Pen: Equatable, Sendable {
    var style = Style()
    /// Whether a blank is drawn for each cell of a character.
    var isConcealed = false
  }

  private static let tabStop = 8
  /// The column at which a move to the right ends, and the most cells one sequence blanks.
  /// Programs move to columns of a terminal, and few are as wide as this. Without a bound a
  /// sequence of ten characters could ask for a million cells.
  private static let furthestColumn = 500
  /// Enough for any emoji. A character that goes on for longer loses the rest.
  private static let longestCharacter = 32
  /// A sequence longer than this is dropped whole.
  private static let longestSequence = 4_096

  /// The lines, without their ends. The one the program is still writing is the last, once
  /// it shows anything.
  package private(set) var lines: [[TextSpan]] = []

  private var text = ""
  private var mode = Mode.text
  private var sequence = ""
  private var sequenceLength = 0
  private var showsOpenLine = false

  private var cells: [Cell] = []
  /// Where the next character goes: at most one past the last cell.
  private var column = 0
  /// The cells at the start of the line that are known to be empty.
  private var emptyPrefix = 0
  /// Where the last character was printed, until the cursor moves.
  private var lastCharacter: Int?

  private var pen = Pen()
  /// The pens of `cells`, the plain one first.
  private(set) var pens = [Pen()]
  /// The pen's place in `pens`, once a cell of the line was printed with it.
  private var penIndex: Int32?

  /// How many of the lines are ended, which no output that goes on from this changes.
  package var endedCount: Int {
    lines.count - (showsOpenLine ? 1 : 0)
  }

  /// The output `text`, escape sequences included.
  package init(_ text: String = "") {
    update(to: text)
  }

  /// Reads `text`: from where the last one ended when it goes on from that, and from the top
  /// when it does not.
  @discardableResult
  package mutating func update(to text: String) -> Change {
    guard text.goesOn(from: self.text) else {
      self = Self(text)
      return .replaced
    }
    guard text.utf8.count > self.text.utf8.count else {
      return .unchanged
    }
    if showsOpenLine {
      lines.removeLast()
    }
    let kept = lines.count
    let start = text.utf8.index(text.startIndex, offsetBy: self.text.utf8.count)
    self.text = text
    for scalar in text.unicodeScalars[start...] {
      read(scalar)
    }
    let open = spans()
    showsOpenLine = open.isEmpty == false
    if showsOpenLine {
      lines.append(open)
    }
    return .appended(keeping: kept)
  }
}

extension String {
  /// Whether the text starts with the bytes of `start`, compared eight at a time: a program
  /// that prints a lot has all of its output compared for each part that it adds.
  fileprivate func goesOn(from start: String) -> Bool {
    let count = start.utf8.count
    guard utf8.count >= count else {
      return false
    }
    let isSame = utf8.withContiguousStorageIfAvailable { bytes in
      start.utf8.withContiguousStorageIfAvailable { startBytes in
        let bytes = UnsafeRawBufferPointer(bytes)
        let startBytes = UnsafeRawBufferPointer(startBytes)
        let wordsEnd = count - count % 8
        for offset in stride(from: 0, to: wordsEnd, by: 8)
        where bytes.loadUnaligned(fromByteOffset: offset, as: UInt64.self)
          != startBytes.loadUnaligned(fromByteOffset: offset, as: UInt64.self)
        {
          return false
        }
        return bytes[wordsEnd..<count].elementsEqual(startBytes[wordsEnd..<count])
      }
    }
    return isSame.flatMap(\.self) ?? utf8.starts(with: start.utf8)
  }
}

// MARK: - Sequences

extension AnsiOutput {
  /// The numbers between `;`, each with those after its `:`; one that is left out is 0.
  /// None for a private sequence, which has other characters too.
  private static func parameters(of sequence: String) -> [[Int]] {
    var parameters = [[0]]
    for scalar in sequence.unicodeScalars {
      let last = parameters.count - 1
      switch scalar {
      case "0"..."9":
        let part = parameters[last].count - 1
        let digit = Int(scalar.value - 0x30)
        parameters[last][part] = min(parameters[last][part] * 10 + digit, 1_000_000)
      case ":":
        parameters[last].append(0)
      case ";":
        parameters.append([0])
      default:
        return []
      }
    }
    return parameters
  }
  private mutating func read(_ scalar: Unicode.Scalar) {
    switch mode {
    case .controlSequence:
      readControlSequence(scalar)
    case .deviceString, .ignoredString, .operatingSystemCommand:
      readString(scalar)
    case .escape:
      readEscape(scalar)
    case .escapeIntermediate:
      mode = .text
      switch scalar.value {
      case 0x20...0x2F:
        mode = .escapeIntermediate
      case 0x30...0x7E:
        break
      default:
        readText(scalar)
      }
    case .text:
      readText(scalar)
    }
  }

  private mutating func readText(_ scalar: Unicode.Scalar) {
    switch scalar.value {
    case 0x20...0x7E:
      write(scalar)
    case 0x08:
      move(to: column - 1)
    case 0x09:
      tab()
    case 0x0A...0x0C, 0x84, 0x85:
      endLine()
    case 0x0D:
      move(to: 0)
    case 0x1B:
      mode = .escape
    case 0x90:
      mode = .deviceString
    case 0x98, 0x9E, 0x9F:
      mode = .ignoredString
    case 0x9B:
      begin(.controlSequence)
    case 0x9D:
      begin(.operatingSystemCommand)
    case 0x00...0x1F, 0x7F...0x9F:
      break
    default:
      write(scalar)
    }
  }

  private mutating func readEscape(_ scalar: Unicode.Scalar) {
    mode = .text
    switch scalar {
    case "[":
      begin(.controlSequence)
    case "]":
      begin(.operatingSystemCommand)
    case "D", "E":
      endLine()
    case "P":
      mode = .deviceString
    case "X", "^", "_":
      mode = .ignoredString
    case " "..."/":
      mode = .escapeIntermediate
    case "0"..."~":
      break
    default:
      readText(scalar)
    }
  }

  private mutating func readControlSequence(_ scalar: Unicode.Scalar) {
    switch scalar.value {
    case 0x20...0x3F:
      gather(scalar)
    case 0x40...0x7E:
      mode = .text
      if sequenceLength <= Self.longestSequence {
        perform(scalar)
      }
    case 0x7F:
      break
    default:
      // A sequence cut short: what follows it is output again.
      mode = .text
      readText(scalar)
    }
  }

  private mutating func readString(_ scalar: Unicode.Scalar) {
    switch scalar.value {
    case 0x07, 0x1B, 0x9C:
      if mode == .operatingSystemCommand, sequenceLength <= Self.longestSequence {
        performCommand()
      }
      mode = scalar.value == 0x1B ? .escape : .text
    case 0x18, 0x1A:
      mode = .text
    case 0x0A, 0x0D:
      // Only a picture's data goes on over lines. Anywhere else the terminator is missing,
      // and the lines that follow are output.
      if mode != .deviceString {
        mode = .text
        readText(scalar)
      }
    default:
      if mode == .operatingSystemCommand {
        gather(scalar)
      }
    }
  }

  private mutating func begin(_ mode: Mode) {
    self.mode = mode
    sequence.removeAll(keepingCapacity: true)
    sequenceLength = 0
  }

  private mutating func gather(_ scalar: Unicode.Scalar) {
    guard sequenceLength <= Self.longestSequence else {
      return
    }
    sequenceLength += 1
    sequence.unicodeScalars.append(scalar)
  }

  private mutating func perform(_ final: Unicode.Scalar) {
    let parameters = Self.parameters(of: sequence)
    guard let first = parameters.first else {
      return
    }
    let count = max(first[0], 1)
    switch final {
    case "C":
      move(to: column + count)
    case "D":
      move(to: column - count)
    case "G", "`":
      move(to: count - 1)
    case "J" where first[0] == 0, "K":
      erase(first[0])
    case "X":
      blank(count)
    case "m":
      pen.apply(parameters)
      penIndex = nil
    default:
      break
    }
  }

  /// An `8;…;uri` command opens a link, and one with an empty address closes it.
  private mutating func performCommand() {
    let parts = sequence.split(
      separator: ";", maxSplits: 2, omittingEmptySubsequences: false
    )
    guard parts.count == 3, parts[0] == "8" else {
      return
    }
    let uri = String(parts[2])
    let id = parts[1].split(separator: ":").first { $0.hasPrefix("id=") }?.dropFirst(3)
    penIndex = nil
    pen.style.hyperlink =
      uri.unicodeScalars.contains { (0x80...0x9F).contains($0.value) }
      ? nil
      : (try? Hyperlink(uri: uri, id: id.map { String($0) }))
        ?? (try? Hyperlink(uri: uri))
  }
}

// MARK: - The line

extension AnsiOutput {
  private mutating func write(_ scalar: Unicode.Scalar) {
    if let last = lastCharacter, join(scalar, to: last) {
      return
    }
    let text = String(scalar)
    guard let width = storedCellWidth(of: text) else {
      return
    }
    place(text, width: width, pen: currentPen(), at: column)
  }

  /// Whether `scalar` belongs to the character at `index`, which then has it.
  private mutating func join(_ scalar: Unicode.Scalar, to index: Int) -> Bool {
    var text = cells[index].text
    if scalar.isASCII, text.utf8.count == 1 {
      return false
    }
    text.unicodeScalars.append(scalar)
    guard text.index(after: text.startIndex) == text.endIndex else {
      return false
    }
    if text.unicodeScalars.count <= Self.longestCharacter,
      let width = storedCellWidth(of: text)
    {
      place(text, width: width, pen: cells[index].pen, at: index)
    }
    return true
  }

  private mutating func place(
    _ text: String, width: Int, pen: Int32, at start: Int
  ) {
    clearHalf(before: start)
    clearHalf(from: start + width)
    for offset in 0..<width {
      let cell = offset == 0 ? Cell(text: text, pen: pen) : .tail
      if start + offset < cells.count {
        cells[start + offset] = cell
      } else {
        cells.append(cell)
      }
    }
    emptyPrefix = min(emptyPrefix, start)
    lastCharacter = start
    column = start + width
  }

  /// Empties the first half of a wide character whose second half is at `index`.
  private mutating func clearHalf(before index: Int) {
    if index < cells.count, cells[index].isTail {
      cells[index - 1] = .empty
    }
  }

  /// Empties the second half of a wide character at `index`, whose first half goes.
  private mutating func clearHalf(from index: Int) {
    if index < cells.count, cells[index].isTail {
      cells[index] = .empty
    }
  }

  private mutating func currentPen() -> Int32 {
    if let penIndex {
      return penIndex
    }
    if pens[pens.count - 1] != pen {
      pens.append(pen)
    }
    let index = Int32(pens.count - 1)
    penIndex = index
    return index
  }

  private mutating func move(to target: Int) {
    if target > column {
      column = max(column, min(target, Self.furthestColumn - 1))
      fillToColumn()
    } else {
      column = max(target, 0)
    }
    lastCharacter = nil
  }

  private mutating func tab() {
    column = (column / Self.tabStop + 1) * Self.tabStop
    lastCharacter = nil
    fillToColumn()
  }

  private mutating func fillToColumn() {
    while cells.count < column {
      cells.append(.empty)
    }
  }

  /// Empties `count` cells from the cursor on, and moves nothing.
  private mutating func blank(_ count: Int) {
    lastCharacter = nil
    let end = min(column + min(count, Self.furthestColumn), cells.count)
    guard column < end else {
      return
    }
    clearHalf(before: column)
    clearHalf(from: end)
    for index in column..<end {
      cells[index] = .empty
    }
    if emptyPrefix >= column {
      emptyPrefix = max(emptyPrefix, end)
    }
  }

  /// Empties the line from the cursor on for 0, up to it for 1, and all of it for 2.
  private mutating func erase(_ part: Int) {
    guard (0...2).contains(part) else {
      return
    }
    lastCharacter = nil
    if part != 1 {
      clearHalf(before: column)
      cells.removeLast(cells.count - column)
    }
    if part != 0 {
      let end = min(column + 1, cells.count)
      clearHalf(from: end)
      for index in min(emptyPrefix, end)..<end {
        cells[index] = .empty
      }
      emptyPrefix = max(emptyPrefix, end)
    }
    emptyPrefix = min(emptyPrefix, cells.count)
  }

  private mutating func endLine() {
    lines.append(spans())
    cells.removeAll(keepingCapacity: true)
    pens.removeSubrange(1...)
    penIndex = nil
    move(to: 0)
    emptyPrefix = 0
  }

  private func spans() -> [TextSpan] {
    var spans: [TextSpan] = []
    var content = ""
    var penIndex = 0
    var pen = pens[0]
    let count = cells.lastIndex { $0 != .empty }.map { $0 + 1 } ?? 0
    for cell in cells.prefix(count) {
      if cell.isTail {
        content += pen.isConcealed ? " " : ""
        continue
      }
      // A pen is large to copy, and most cells have the pen of the cell before.
      if Int(cell.pen) != penIndex {
        let next = pens[Int(cell.pen)]
        if content.isEmpty == false, next.style != pen.style {
          spans.append(TextSpan(content, style: pen.style))
          content = ""
        }
        pen = next
        penIndex = Int(cell.pen)
      }
      content += cell.text.isEmpty || pen.isConcealed ? " " : cell.text
    }
    if content.isEmpty == false {
      spans.append(TextSpan(content, style: pen.style))
    }
    return spans
  }
}

// MARK: - Styles

extension AnsiOutput.Pen {
  /// Changes the pen by the parameters of one `m` sequence. An unknown one does nothing.
  fileprivate mutating func apply(_ parameters: [[Int]]) {
    var rest = parameters[...]
    while let parameter = rest.popFirst() {
      switch parameter[0] {
      case 0:
        self = Self(style: Style(hyperlink: style.hyperlink))
      case 8:
        isConcealed = true
      case 28:
        isConcealed = false
      default:
        style.apply(parameter, rest: &rest)
      }
    }
  }
}

extension Style {
  /// Changes the style by one parameter, which can take what it needs from `rest`.
  fileprivate mutating func apply(_ parameter: [Int], rest: inout ArraySlice<[Int]>) {
    switch parameter[0] {
    case 1:
      attributes.insert(.bold)
    case 2:
      attributes.insert(.dim)
    case 3:
      attributes.insert(.italic)
    case 4:
      underlineStyle = UnderlineStyle(parameter: parameter.dropFirst().first ?? 1)
    case 7:
      attributes.insert(.reverse)
    case 9:
      attributes.insert(.strikethrough)
    case 21:
      underlineStyle = .double
    case 22:
      attributes.subtract([.bold, .dim])
    case 23:
      attributes.remove(.italic)
    case 24:
      underlineStyle = .none
    case 27:
      attributes.remove(.reverse)
    case 29:
      attributes.remove(.strikethrough)
    case 30...37, 90...97:
      foreground = Color(parameter: parameter[0])
    case 38:
      foreground = Color(extended: parameter, rest: &rest) ?? foreground
    case 39:
      foreground = .default
    case 40...47, 100...107:
      background = Color(parameter: parameter[0] - 10)
    case 48:
      background = Color(extended: parameter, rest: &rest) ?? background
    case 49:
      background = .default
    case 58:
      underlineColor = Color(extended: parameter, rest: &rest) ?? underlineColor
    case 59:
      underlineColor = .default
    default:
      break
    }
  }
}

extension UnderlineStyle {
  /// The style of `4:parameter`.
  fileprivate init(parameter: Int) {
    switch parameter {
    case 0:
      self = .none
    case 2:
      self = .double
    case 3:
      self = .curly
    case 4:
      self = .dotted
    case 5:
      self = .dashed
    default:
      self = .single
    }
  }
}

extension Color {
  private static let palette: [ANSIColor] = [
    .black, .red, .green, .yellow, .blue, .magenta, .cyan, .white,
    .brightBlack, .brightRed, .brightGreen, .brightYellow, .brightBlue, .brightMagenta,
    .brightCyan, .brightWhite,
  ]

  /// The colour of a text parameter from 30 to 37 or 90 to 97.
  fileprivate init(parameter: Int) {
    self = .ansi(Self.palette[parameter < 90 ? parameter - 30 : parameter - 82])
  }

  /// The colour after a 38, 48 or 58: `5` and an index, or `2` and three parts, which stand
  /// in `parameter` itself after colons, or else are taken from `rest`. Nil when they are
  /// not all there or not from 0 to 255.
  fileprivate init?(extended parameter: [Int], rest: inout ArraySlice<[Int]>) {
    var values = Array(parameter.dropFirst())
    if values.isEmpty {
      let space = rest.popFirst()?.first
      let count = space == 5 ? 1 : space == 2 ? 3 : 0
      values = [space ?? 0] + rest.prefix(count).map { $0[0] }
      rest = rest.dropFirst(count)
    } else if values[0] == 2, values.count > 4 {
      // The colour space's own number, which nothing reads.
      values.remove(at: 1)
    }
    let parts = values.dropFirst().compactMap { UInt8(exactly: $0) }
    switch (values[0], parts.count, values.count) {
    case (2, 3..., _):
      self = .rgb(parts[0], parts[1], parts[2])
    case (5, 1, 2):
      self = .indexed(parts[0])
    default:
      return nil
    }
  }
}
