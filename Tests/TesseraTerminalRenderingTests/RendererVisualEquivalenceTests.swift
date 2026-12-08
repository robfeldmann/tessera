import InlineSnapshotTesting
import SnapshotTesting
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import TesseraTerminalTestSupport
import Testing

@testable import TesseraTerminalRendering

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render is visually equivalent for ascii edits`() {
  var previous = Buffer(size: TerminalSize(columns: 5, rows: 2))
  previous.write("hello", at: TerminalPosition(column: 0, row: 0))
  previous.write("old", at: TerminalPosition(column: 0, row: 1))
  var current = previous
  current.write("a", at: TerminalPosition(column: 1, row: 0))
  current.write("new", at: TerminalPosition(column: 0, row: 1))

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """
    hallo
    new
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render is visually equivalent for styled text`() {
  var previous = Buffer(size: TerminalSize(columns: 3, rows: 1))
  previous.write("abc", at: TerminalPosition(column: 0, row: 0))
  var current = previous
  current.write(
    "b",
    at: TerminalPosition(column: 1, row: 0),
    style: Style(foreground: .ansi(.red), attributes: [.bold])
  )

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalStyledGrid(trim: .none)) {
    """
    ── chars ──
    abc
    ── style ──
    TCT
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render is visually equivalent for wide grapheme replacement`() {
  var previous = Buffer(size: TerminalSize(columns: 4, rows: 1))
  previous.write("你好", at: TerminalPosition(column: 0, row: 0))
  var current = Buffer(size: TerminalSize(columns: 4, rows: 1))
  current.write("你x", at: TerminalPosition(column: 0, row: 0))

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """
    你x
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render is visually equivalent for row changes`() {
  var previous = Buffer(size: TerminalSize(columns: 4, rows: 3))
  previous.write("top", at: TerminalPosition(column: 0, row: 0))
  previous.write("mid", at: TerminalPosition(column: 0, row: 1))
  previous.write("end", at: TerminalPosition(column: 0, row: 2))
  var current = previous
  current.write("X", at: TerminalPosition(column: 3, row: 0))
  current.write("Y", at: TerminalPosition(column: 3, row: 2))

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """
    topX
    mid
    endY
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render is visually equivalent for visible raw payloads`() {
  let previous = Buffer(size: TerminalSize(columns: 4, rows: 1))
  var current = previous
  current.writeRaw(
    RawTerminalPayload(bytes: Array("XY".utf8), declaredWidth: 2),
    at: TerminalPosition(column: 1, row: 0),
    occupying: Rect(column: 1, row: 0, columns: 2, rows: 1)
  )

  let snapshot = snapshotAfterDamage(previous: previous, current: current)
  let expectedText = " XY"

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """
    \(expectedText)
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `damage render preserves opaque regions`() {
  var previous = Buffer(size: TerminalSize(columns: 5, rows: 1))
  previous.write("abcde", at: TerminalPosition(column: 0, row: 0))
  var current = previous
  current.write("A", at: TerminalPosition(column: 0, row: 0))
  current.markOpaque(Rect(column: 1, row: 0, columns: 3, rows: 1))
  current.write("E", at: TerminalPosition(column: 4, row: 0))

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """
    AbcdE
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `invalidated render erases before repainting`() {
  var previous = Buffer(size: TerminalSize(columns: 4, rows: 1))
  previous.write("stale", at: TerminalPosition(column: 0, row: 0))
  var current = Buffer(size: TerminalSize(columns: 4, rows: 1))
  current.write("ok", at: TerminalPosition(column: 0, row: 0))
  let terminal = terminalPainted(with: previous)
  var renderer = Renderer()
  var bytes: [UInt8] = []

  renderer.invalidate()
  renderer.encodeFrame(
    previous: previous,
    current: current,
    wrapInSynchronizedOutput: false,
    colorCapability: .truecolor,
    into: &bytes
  )
  terminal.feed(bytes)

  assertInlineSnapshot(of: terminal.snapshot(), as: .terminalText()) {
    """
    ok
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `synchronized damage render is visually equivalent`() {
  let previous = Buffer(size: TerminalSize(columns: 3, rows: 1))
  var current = previous
  current.write("x", at: TerminalPosition(column: 1, row: 0))
  let terminal = terminalPainted(with: previous)
  var renderer = Renderer()
  var bytes: [UInt8] = []

  renderer.encodeFrame(
    previous: previous,
    current: current,
    wrapInSynchronizedOutput: true,
    colorCapability: .truecolor,
    into: &bytes
  )
  terminal.feed(bytes)
  let expectedText = " x"

  assertInlineSnapshot(of: terminal.snapshot(), as: .terminalText()) {
    """
    \(expectedText)
    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  )
)
func `zero width raw control payload does not affect visual state`() {
  let previous = Buffer(size: TerminalSize(columns: 3, rows: 1))
  var current = previous
  current.writeRaw(
    RawTerminalPayload(bytes: [0x1B, 0x5B, 0x30, 0x6D], declaredWidth: 0),
    at: TerminalPosition(column: 1, row: 0),
    occupying: Rect(column: 1, row: 0, columns: 0, rows: 0)
  )

  let snapshot = snapshotAfterDamage(previous: previous, current: current)

  assertInlineSnapshot(of: snapshot, as: .terminalText()) {
    """

    """
  }
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  .timeLimit(.minutes(1)),
  arguments: unclusteredSamples
)
func `a full frame keeps the row on a terminal that does not cluster`(
  sample: UnclusteredSample
) {
  var current = Buffer(size: TerminalSize(columns: 9, rows: 1))
  current.write("ab\(sample.grapheme)xyz", at: TerminalPosition(column: 0, row: 0))
  let terminal = unclusteredTerminal(columns: 9, rows: 1)

  terminal.feed(unclusteredFrame(previous: nil, current: current))

  sample.expectRow(of: terminal, row: 0, matching: current)
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  .timeLimit(.minutes(1)),
  arguments: unclusteredSamples
)
func
  `a frame that changes only the grapheme keeps the row on a terminal that does not cluster`(
    sample: UnclusteredSample
  )
{
  var previous = Buffer(size: TerminalSize(columns: 9, rows: 1))
  previous.write("abpqxyz", at: TerminalPosition(column: 0, row: 0))
  var current = previous
  current.write(sample.grapheme, at: TerminalPosition(column: 2, row: 0))
  let terminal = unclusteredTerminal(columns: 9, rows: 1)
  terminal.feed(unclusteredFrame(previous: nil, current: previous))

  terminal.feed(unclusteredFrame(previous: previous, current: current))

  sample.expectRow(of: terminal, row: 0, matching: current)
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  .timeLimit(.minutes(1)),
  arguments: unclusteredSamples
)
func `a frame that changes only a cell before the grapheme leaves the row as it was`(
  sample: UnclusteredSample
) {
  var previous = Buffer(size: TerminalSize(columns: 9, rows: 1))
  previous.write("ab\(sample.grapheme)xyz", at: TerminalPosition(column: 0, row: 0))
  var current = previous
  current.write("A", at: TerminalPosition(column: 0, row: 0))
  let terminal = unclusteredTerminal(columns: 9, rows: 1)
  terminal.feed(unclusteredFrame(previous: nil, current: previous))

  terminal.feed(unclusteredFrame(previous: previous, current: current))

  sample.expectRow(of: terminal, row: 0, matching: current)
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  .timeLimit(.minutes(1)),
  arguments: unclusteredSamples
)
func
  `a frame with a second grapheme in reach keeps both on a terminal that does not cluster`(
    sample: UnclusteredSample
  )
{
  var previous = Buffer(size: TerminalSize(columns: 12, rows: 1))
  previous.write("abpqxyzuvw", at: TerminalPosition(column: 0, row: 0))
  var current = previous
  current.write(sample.grapheme, at: TerminalPosition(column: 2, row: 0))
  current.write(sample.grapheme, at: TerminalPosition(column: 4, row: 0))
  let terminal = unclusteredTerminal(columns: 12, rows: 1)
  terminal.feed(unclusteredFrame(previous: nil, current: previous))

  terminal.feed(unclusteredFrame(previous: previous, current: current))

  sample.expectRow(of: terminal, row: 0, matching: current)
}

@Test(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."
  ),
  .timeLimit(.minutes(1)),
  arguments: unclusteredSamples
)
func
  `a grapheme at the last two columns neither wraps nor scrolls on a terminal that does not cluster`(
    sample: UnclusteredSample
  )
{
  var current = Buffer(size: TerminalSize(columns: 4, rows: 2))
  current.write("top!", at: TerminalPosition(column: 0, row: 0))
  current.write("ab\(sample.grapheme)", at: TerminalPosition(column: 0, row: 1))
  let terminal = unclusteredTerminal(columns: 4, rows: 2)

  terminal.feed(unclusteredFrame(previous: nil, current: current))

  #expect(terminal.text(row: 0) == "top!")
  if sample.reachesPastTheMargin {
    #expect(terminal.text(row: 1) == "ab  ")
  } else {
    sample.expectRow(of: terminal, row: 1, matching: current)
  }
}

struct UnclusteredSample: CustomTestStringConvertible, Sendable {
  var name: String
  var grapheme: String
  /// Whether a terminal that draws each code point on its own would carry the cursor past
  /// a right margin that the grapheme's cells end at.
  var reachesPastTheMargin: Bool

  var testDescription: String { name }

  /// Checks every cell of `row`: the cells outside the grapheme match `buffer`, and the
  /// grapheme's cells hold its first code point followed by blanks.
  func expectRow(of terminal: VirtualTerminal, row: Int, matching buffer: Buffer) {
    var column = 0
    while column < buffer.size.columns {
      let cell = buffer[row, column]
      let actual = terminal.cell(row: row, column: column).character
      switch cell.content {
      case .blank, .continuation:
        #expect(actual == " ", "column \(column)")
        column += 1
      case .grapheme(let text) where text.unicodeScalars.count > 1:
        #expect(
          actual.unicodeScalars.first == text.unicodeScalars.first, "column \(column)")
        for tail in 1..<max(cell.width, 1) {
          #expect(
            terminal.cell(row: row, column: column + tail).character == " ",
            "column \(column + tail)")
        }
        column += max(cell.width, 1)
      case .grapheme(let text):
        #expect(actual == Character(text), "column \(column)")
        column += 1
      case .raw:
        column += 1
      }
    }
  }
}

private let unclusteredSamples = [
  UnclusteredSample(
    name: "ZWJ sequence", grapheme: "\u{1F469}\u{200D}\u{1F4BB}",
    reachesPastTheMargin: true),
  UnclusteredSample(
    name: "flag", grapheme: "\u{1F1EB}\u{1F1F7}", reachesPastTheMargin: true),
  UnclusteredSample(
    name: "skin tone", grapheme: "\u{1F44D}\u{1F3FD}", reachesPastTheMargin: true),
  UnclusteredSample(
    name: "emoji presentation", grapheme: "\u{2764}\u{FE0F}", reachesPastTheMargin: false),
  UnclusteredSample(
    name: "keycap", grapheme: "1\u{FE0F}\u{20E3}", reachesPastTheMargin: false),
]

private func unclusteredTerminal(columns: Int, rows: Int) -> VirtualTerminal {
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: columns, rows: rows)
  terminal.feed("\u{1B}[?2027l")
  return terminal
}

private func unclusteredFrame(previous: Buffer?, current: Buffer) -> [UInt8] {
  var renderer = Renderer()
  var bytes: [UInt8] = []
  renderer.encodeFrame(
    previous: previous,
    current: current,
    wrapInSynchronizedOutput: false,
    colorCapability: .truecolor,
    terminalClustersGraphemes: false,
    into: &bytes
  )
  return bytes
}

private func snapshotAfterDamage(previous: Buffer, current: Buffer) -> ScreenSnapshot {
  let terminal = terminalPainted(with: previous)
  terminal.feed(Renderer.render(previous: previous, current: current))
  return terminal.snapshot()
}

private func terminalPainted(with buffer: Buffer) -> VirtualTerminal {
  let terminal = VirtualTerminal.ghosttyOrUnavailable(
    cols: buffer.size.columns,
    rows: buffer.size.rows
  )
  terminal.feed(Renderer.render(buffer))
  return terminal
}
