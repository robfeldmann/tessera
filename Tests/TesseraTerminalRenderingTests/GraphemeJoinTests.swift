import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraTerminalRendering

/// Clusters that a terminal joins when it receives them one after the other.
private struct Neighbours: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(testDescription: "flag", graphemes: ["🇺", "🇸"]),
    Self(testDescription: "three flag letters", graphemes: ["🇺", "🇸", "🇮"]),
    Self(testDescription: "flag letter before a flag", graphemes: ["🇺", "🇩🇪"]),
    Self(testDescription: "skin tone", graphemes: ["👍", "🏽"]),
    Self(testDescription: "joiner sequence", graphemes: ["👨\u{200D}", "👩"]),
    Self(testDescription: "Hangul leading consonants", graphemes: ["ᄀ", "ᄁ"]),
    Self(testDescription: "Hangul syllable", graphemes: ["ᄀ", "가"]),
    Self(testDescription: "Thai vowel", graphemes: ["ก", "\u{0E33}"]),
    Self(testDescription: "halfwidth sound mark", graphemes: ["ｶ", "\u{FF9E}"]),
    Self(testDescription: "vowel sign after ASCII", graphemes: ["a", "\u{0E33}"]),
    Self(testDescription: "sound mark after a blank", graphemes: [" ", "\u{FF9E}"]),
    Self(testDescription: "Khmer stacked consonant", graphemes: ["ខ្", "ម"]),
    Self(testDescription: "sound mark after box drawing", graphemes: ["─", "\u{FF9E}"]),
  ]

  var testDescription: String
  var graphemes: [String]
}

private enum Placement: CaseIterable, Sendable {
  case rowEnd
  case rowStart
}

/// Where the graphemes of a pair come from: one string, with the character between them
/// that the buffer drops, or a write each, as two views make them.
private enum Source: CaseIterable, Sendable {
  case oneText
  case separateWrites
}

private func buffer(
  _ graphemes: [String], from source: Source, at placement: Placement,
  replacing replaced: Int? = nil
) -> Buffer {
  var graphemes = graphemes
  let widths = graphemes.map { terminalCellWidth(of: $0) }
  if let replaced {
    // Not ASCII, so a mark after it is kept apart as it is after any other letter.
    graphemes[replaced] = widths[replaced] == 2 ? "漢" : "é"
  }
  let columns = 10
  var column = placement == .rowStart ? 0 : columns - widths.reduce(0, +)
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: 2))
  switch source {
  case .oneText:
    buffer.write(
      graphemes.joined(separator: "\u{2066}"),
      at: TerminalPosition(column: column, row: 0))
  case .separateWrites:
    for (grapheme, width) in zip(graphemes, widths) {
      buffer.write(grapheme, at: TerminalPosition(column: column, row: 0))
      column += width
    }
  }
  return buffer
}

private func expectedRow(_ buffer: Buffer) -> [String] {
  (0..<buffer.size.columns).map { column in
    switch buffer[0, column].content {
    case .blank: " "
    case .grapheme(let grapheme): grapheme
    case .continuation, .raw: ""
    }
  }
}

private func bytes(
  previous: Buffer?, current: Buffer, terminalClustersGraphemes: Bool = true
) -> [UInt8] {
  var renderer = Renderer()
  var bytes: [UInt8] = []
  renderer.encodeFrame(
    previous: previous,
    current: current,
    wrapInSynchronizedOutput: false,
    colorCapability: .truecolor,
    terminalClustersGraphemes: terminalClustersGraphemes,
    into: &bytes
  )
  return bytes
}

@Test(
  arguments: Neighbours.all, Placement.allCases)
private func `neighbouring cells keep their own clusters`(
  neighbours: Neighbours, placement: Placement
) {
  for source in Source.allCases {
    let current = buffer(neighbours.graphemes, from: source, at: placement)
    // A full repaint, then a frame for each cell in which only that one changed.
    let previous =
      [Buffer?.none]
      + neighbours.graphemes.indices.map {
        buffer(neighbours.graphemes, from: .separateWrites, at: placement, replacing: $0)
      }
    for comparison in [ModelTerminal.Comparison.cellBeforeCursor, .cellLastWritten] {
      for (index, previous) in previous.enumerated() {
        var terminal = ModelTerminal(size: current.size, comparingWith: comparison)
        if let previous {
          terminal.feed(bytes(previous: nil, current: previous))
          #expect(terminal.row(0) == expectedRow(previous))
        }
        terminal.feed(bytes(previous: previous, current: current))

        #expect(
          terminal.row(0) == expectedRow(current), "\(source) \(comparison) \(index)")
      }
    }
  }
}

@Test(arguments: ["ಕನ್ನಡ", "ကန်မက"])
func `letters after a virama that joins nothing are sent in one stretch`(
  text: String
) throws {
  var current = Buffer(size: TerminalSize(columns: 10, rows: 1))
  current.write(text, at: TerminalPosition(column: 0, row: 0))

  let sent = try #require(
    String(validating: bytes(previous: nil, current: current), as: UTF8.self))

  #expect(sent.unicodeScalars.contains(text.unicodeScalars))
}

// A letter past U+FFFF, and two old Korean jamo: Foundation composes both wrongly.
@Test(arguments: ["\u{10041}\u{301}", "\u{1113}\u{1176}", "\u{1100}\u{1176}"])
func `no grapheme is sent as a different character`(grapheme: String) throws {
  var current = Buffer(size: TerminalSize(columns: 4, rows: 1))
  current.write(grapheme, at: TerminalPosition(column: 0, row: 0))

  let sent = try #require(
    String(validating: bytes(previous: nil, current: current), as: UTF8.self))

  #expect(sent.unicodeScalars.contains(grapheme.unicodeScalars))
}

@Test
func `a cell that could join the first of a group is kept apart after it`() {
  // The syllable does not join the consonant after it, but the first consonant would.
  var current = Buffer(size: TerminalSize(columns: 8, rows: 1))
  for (grapheme, column) in [("ᄀ", 0), ("가", 2), ("ᄁ", 4)] {
    current.write(grapheme, at: TerminalPosition(column: column, row: 0))
  }
  var terminal = ModelTerminal(size: current.size, comparingWith: .cellLastWritten)

  terminal.feed(bytes(previous: nil, current: current))

  #expect(terminal.row(0) == expectedRow(current))
}

@Test(
  arguments: [CellDiffPolicy.alwaysRepaint, .normal, .opaque], [["🇺"], ["🇺", "🇸"]])
func `cells on both sides of a raw region are not neighbours`(
  policy: CellDiffPolicy, before: [String]
) {
  // The second row of the region holds only continuation cells.
  let column = before.count * 2
  let drawing = "\u{1B}[1;\(column + 1)HBBB\u{1B}[2;\(column + 1)HBBB"
  let letters = before + ["🇮"]
  let columns = before.indices.map { $0 * 2 } + [column + 3]

  func frame(replacing replaced: Set<Int> = []) -> Buffer {
    var buffer = Buffer(size: TerminalSize(columns: 10, rows: 2))
    buffer.writeRaw(
      RawTerminalPayload(bytes: Array(drawing.utf8), declaredWidth: 3),
      at: TerminalPosition(column: column, row: 0),
      occupying: Rect(column: column, row: 0, columns: 3, rows: 2),
      repaintPolicy: policy
    )
    for (index, letter) in letters.enumerated() {
      buffer.write(
        replaced.contains(index) ? "漢" : letter,
        at: TerminalPosition(column: columns[index], row: 1))
    }
    return buffer
  }

  var expected = before.flatMap { [$0, ""] } + ["B", "B", "B", "🇮", ""]
  expected += Array(repeating: " ", count: 10 - expected.count)

  for replaced in [[letters.count - 1], Set(letters.indices)] {
    let previous = frame(replacing: replaced)
    var terminal = ModelTerminal(size: previous.size, comparingWith: .cellBeforeCursor)
    terminal.feed(bytes(previous: nil, current: previous))
    // An opaque region is drawn by the application.
    terminal.feed(Array(drawing.utf8))
    terminal.feed(bytes(previous: previous, current: frame()))

    #expect(terminal.row(1) == expected, "\(replaced)")
  }
}

@Test
func `joining cells are written from the last into erased cells`() {
  var current = Buffer(size: TerminalSize(columns: 4, rows: 1))
  current.write("🇺", at: TerminalPosition(column: 0, row: 0))
  current.write("🇸", at: TerminalPosition(column: 2, row: 0))

  let expected =
    "\u{1B}[1;1H \u{1B}[1;1H\u{1B}[2X"
    + "\u{1B}[1;3H\u{1B}[0m🇸"
    + "\u{1B}[1;1H \u{1B}[1;1H\u{1B}[1X🇺"
    + "\u{1B}[0m"

  #expect(
    text(bytes(previous: current, current: current)) == "\u{1B}[0m")
  var previous = current
  previous.write("xx", at: TerminalPosition(column: 2, row: 0))
  #expect(text(bytes(previous: previous, current: current)) == expected)
}

@Test
func `a group first met at its second cell has the first written once`() {
  var current = Buffer(size: TerminalSize(columns: 5, rows: 1))
  current.write("a", at: TerminalPosition(column: 0, row: 0))
  current.write(
    "🇺", at: TerminalPosition(column: 1, row: 0), style: Style(attributes: [.bold]))
  current.write("🇸", at: TerminalPosition(column: 3, row: 0))

  let expected =
    "\u{1B}[2J\u{1B}[1;1H\u{1B}[0ma"
    + " \u{1B}[1;2H\u{1B}[2X"
    + "\u{1B}[1;4H🇸"
    + "\u{1B}[1;2H \u{1B}[1;2H\u{1B}[1X\u{1B}[1m🇺"
    + "\u{1B}[0m"

  #expect(text(bytes(previous: nil, current: current)) == expected)
}

@Test(arguments: [
  ["漢", "字"], ["─", "│"], ["é", "é"], ["a", "🏽"], ["😀", "😀"], ["🇺🇸", "🇮"],
])
func `cells that cannot join are written in order`(graphemes: [String]) {
  var current = Buffer(size: TerminalSize(columns: 8, rows: 1))
  var column = 0
  for grapheme in graphemes {
    current.write(grapheme, at: TerminalPosition(column: column, row: 0))
    column += terminalCellWidth(of: grapheme)
  }

  let written = text(bytes(previous: nil, current: current))

  #expect(written.contains(graphemes.joined()))
}

@Test
func `letters taken to stand alone join nothing of their kind`() {
  let joined = (0...0x1FFFF).compactMap(Unicode.Scalar.init).filter { scalar in
    guard scalar.standsAlone else {
      return false
    }
    let letter = String(scalar)
    return ["a" + letter, letter + "a", "가" + letter, letter + "각"].contains {
      $0.count != 2
    }
  }

  #expect(joined.isEmpty)
}

@Test
func `a grapheme drawn past its cells is not written after its neighbour`() {
  // A terminal that does not cluster draws the family over the cells after it.
  var current = Buffer(size: TerminalSize(columns: 8, rows: 1))
  current.write("👨\u{200D}👩\u{200D}", at: TerminalPosition(column: 0, row: 0))
  current.write("👦", at: TerminalPosition(column: 2, row: 0))

  let written = bytes(previous: nil, current: current, terminalClustersGraphemes: false)

  #expect(!text(written).contains("X"))
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  arguments: Neighbours.all, Placement.allCases)
private func `neighbouring cells keep their own clusters in Ghostty`(
  neighbours: Neighbours, placement: Placement
) {
  let current = buffer(neighbours.graphemes, from: .separateWrites, at: placement)
  let previous =
    [Buffer?.none]
    + neighbours.graphemes.indices.map {
      buffer(neighbours.graphemes, from: .separateWrites, at: placement, replacing: $0)
    }
  for (index, previous) in previous.enumerated() {
    let terminal = VirtualTerminal.ghostty(
      cols: current.size.columns, rows: current.size.rows)
    // Grapheme clustering, DEC private mode 2027.
    terminal.feed("\u{1B}[?2027h")
    if let previous {
      terminal.feed(bytes(previous: nil, current: previous))
    }
    terminal.feed(bytes(previous: previous, current: current))

    for column in 0..<current.size.columns {
      guard case .grapheme(let grapheme) = current[0, column].content else { continue }
      #expect(
        String(terminal.cell(row: 0, column: column).character) == grapheme,
        "\(index) \(column)")
    }
  }
}

private func text(_ bytes: [UInt8]) -> String {
  // swiftlint:disable:next optional_data_string_conversion
  String(decoding: bytes, as: UTF8.self)
}

/// The part of a clustering terminal that the renderer's bytes reach: cursor position,
/// erasing, and printing, where a character joins a cell already written when no grapheme
/// cluster boundary lies between them.
private struct ModelTerminal {
  enum Comparison {
    /// Ghostty, Kitty, foot, iTerm2 and Windows Terminal.
    case cellBeforeCursor
    /// Contour.
    case cellLastWritten
  }

  private static let empty = ""
  private static let continuation = "\0"

  private var cells: [[String]]
  private var column = 0
  private var line = 0
  private var wrapPending = false
  private var lastWritten: (line: Int, column: Int)?
  private let comparison: Comparison

  init(size: TerminalSize, comparingWith comparison: Comparison) {
    cells = Array(
      repeating: Array(repeating: Self.empty, count: size.columns), count: size.rows)
    self.comparison = comparison
  }

  func row(_ index: Int) -> [String] {
    cells[index].map {
      switch $0 {
      case Self.empty: " "
      case Self.continuation: ""
      default: $0
      }
    }
  }

  mutating func feed(_ bytes: [UInt8]) {
    var scalars = text(bytes).unicodeScalars[...]
    while let scalar = scalars.popFirst() {
      guard scalar == "\u{1B}" else {
        draw(scalar)
        continue
      }
      #expect(scalars.popFirst() == "[")
      var parameters = ""
      while let next = scalars.popFirst() {
        if ("@"..."~").contains(next) {
          perform(next, parameters.split(separator: ";").map { Int($0) ?? 0 })
          break
        }
        parameters.unicodeScalars.append(next)
      }
    }
  }

  private mutating func perform(_ command: Unicode.Scalar, _ parameters: [Int]) {
    switch command {
    case "H":
      line = parameters[0] - 1
      column = parameters[1] - 1
      wrapPending = false
    case "X":
      for erased in column..<min(column + parameters[0], cells[line].count) {
        clear(erased)
      }
    case "J":
      cells = cells.map { $0.map { _ in Self.empty } }
    default:
      break
    }
  }

  /// Empties the cell at `column` and the rest of the grapheme it belongs to.
  private mutating func clear(_ column: Int) {
    var start = column
    while cells[line][start] == Self.continuation {
      start -= 1
    }
    cells[line][start] = Self.empty
    var next = start + 1
    while next < cells[line].count, cells[line][next] == Self.continuation {
      cells[line][next] = Self.empty
      next += 1
    }
  }

  private mutating func draw(_ scalar: Unicode.Scalar) {
    var target: (line: Int, column: Int)?
    switch comparison {
    case .cellBeforeCursor:
      var before = wrapPending ? column : column - 1
      while before >= 0, cells[line][before] == Self.continuation {
        before -= 1
      }
      if before >= 0 {
        target = (line, before)
      }
    case .cellLastWritten:
      target = lastWritten
    }
    if let target, cells[target.line][target.column] != Self.empty {
      var joined = cells[target.line][target.column]
      joined.unicodeScalars.append(scalar)
      // Terminals that follow Unicode 16 or later also join a letter to the Khmer coeng.
      let stacks =
        cells[target.line][target.column].unicodeScalars.last == "\u{17D2}"
        && scalar.properties.isAlphabetic
      if joined.count == 1 || stacks {
        cells[target.line][target.column] = joined
        return
      }
    }
    let width = terminalCellWidth(of: String(scalar))
    #expect(!wrapPending, "the renderer never wraps")
    for covered in column..<column + width {
      clear(covered)
    }
    cells[line][column] = String(scalar)
    for covered in column + 1..<column + width {
      cells[line][covered] = Self.continuation
    }
    lastWritten = (line, column)
    column += width
    if column == cells[line].count {
      column -= 1
      wrapPending = true
    }
  }
}
