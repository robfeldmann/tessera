import Foundation
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import TesseraTerminalTestSupport
import Testing

@testable import TesseraTerminalRendering

/// Random screens drawn one after another through Ghostty's library: drawing what changed
/// must leave the screen that drawing it all from nothing leaves.
///
/// To look further than a normal run does, set `TESSERA_RANDOM_SEEDS` to the number of seeds
/// to try.
@Suite(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."))
struct RendererRandomTests {
  @Test(arguments: seeds)
  func `a redraw leaves the screen a full repaint does`(seed: UInt64) {
    check(seed: seed, clusters: true)
  }

  @Test(arguments: seeds)
  func `a redraw leaves the screen a full repaint does without clustering`(seed: UInt64) {
    check(seed: seed, clusters: false)
  }

  private func check(seed: UInt64, clusters: Bool) {
    var random = RandomScreens(seed: seed)
    for _ in 0..<40 {
      var frames = random.frames()
      guard problem(with: frames, clusters: clusters) != nil else {
        continue
      }
      shorten(&frames) { problem(with: $0, clusters: clusters) != nil }
      Issue.record(
        """
        Seed \(seed): \(problem(with: frames, clusters: clusters) ?? "")
        \(frames.map(\.description).joined(separator: "\n"))
        """)
      return
    }
  }
}

private let seeds: Range<UInt64> = {
  let setting = ProcessInfo.processInfo.environment["TESSERA_RANDOM_SEEDS"]
  return 0..<(setting.flatMap(UInt64.init) ?? 32)
}()

/// What is wrong with the screens that drawing `frames` one after another leaves, or `nil`.
private func problem(with frames: [ScreenChange], clusters: Bool) -> String? {
  var renderer = Renderer()
  var previous: Buffer?
  var size = TerminalSize(columns: 1, rows: 1)
  let terminal = screen(size: size, clusters: clusters)

  for (number, change) in frames.enumerated() {
    var buffer = previous ?? Buffer(size: change.size)
    if change.clears || buffer.size != change.size {
      buffer = Buffer(size: change.size)
    }
    for write in change.writes {
      buffer.write(write.text, at: write.position, style: write.style)
    }
    // A terminal that draws the first wide has the second in a cell the first covers, and
    // joins the two there, which nothing in the buffer describes.
    if buffer.coversJoiningText {
      return nil
    }
    if size != buffer.size {
      size = buffer.size
      try? terminal.resize(to: size)
    }

    var bytes: [UInt8] = []
    renderer.encodeFrame(
      previous: previous, current: buffer, wrapInSynchronizedOutput: false,
      colorCapability: .truecolor, terminalClustersGraphemes: clusters, into: &bytes)
    terminal.feed(bytes)

    var fresh = Renderer()
    var repaint: [UInt8] = []
    fresh.encodeFrame(
      previous: nil, current: buffer, wrapInSynchronizedOutput: false,
      colorCapability: .truecolor, terminalClustersGraphemes: clusters, into: &repaint)
    let full = screen(size: size, clusters: clusters)
    full.feed(repaint)

    let expected = full.snapshot().cells
    let actual = terminal.snapshot().cells
    for row in 0..<size.rows {
      for column in 0..<size.columns {
        if actual[row][column] != expected[row][column] {
          return """
            frame \(number), row \(row), column \(column): a redraw leaves \
            \(describe(actual[row][column])), a full repaint \
            \(describe(expected[row][column]))
            """
        }
        // A terminal that does not cluster draws a grapheme of several code points apart,
        // and Ghostty attaches no mark to a character in a screen of one column.
        guard clusters, size.columns > 1, buffer.isShownWhole(column, row: row) else {
          continue
        }
        let written: String =
          if case .grapheme(let grapheme) = buffer[row, column].content {
            grapheme.precomposedStringWithCanonicalMapping
          } else {
            " "
          }
        if expected[row][column].text != written {
          return """
            frame \(number), row \(row), column \(column): a full repaint draws \
            \(describe(expected[row][column])) for \(hex(written))
            """
        }
      }
    }
    previous = buffer
  }
  return nil
}

private func screen(size: TerminalSize, clusters: Bool) -> VirtualTerminal {
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: size.columns, rows: size.rows)
  if !clusters {
    terminal.feed("\u{1B}[?2027l")
  }
  return terminal
}

/// Leaves out of `frames` every frame, write, and style without which they still fail.
private func shorten(
  _ frames: inout [ScreenChange],
  while fails: ([ScreenChange]) -> Bool
) {
  func keep(_ candidate: [ScreenChange]) -> Bool {
    guard fails(candidate) else {
      return false
    }
    frames = candidate
    return true
  }

  var frame = 0
  while frame < frames.count {
    var shorter = frames
    shorter.remove(at: frame)
    if !keep(shorter) {
      frame += 1
    }
  }
  for frame in frames.indices {
    var write = 0
    while write < frames[frame].writes.count {
      var shorter = frames
      shorter[frame].writes.remove(at: write)
      if keep(shorter) {
        continue
      }
      var plain = frames
      plain[frame].writes[write].style = Style()
      _ = keep(plain)
      write += 1
    }
  }
}

private struct ScreenChange: CustomStringConvertible {
  var size: TerminalSize
  /// Whether the screen starts blank instead of from the one before.
  var clears: Bool
  var writes: [Write]

  var description: String {
    let writes = writes.map { write in
      let styled = write.style == Style() ? "" : " \(write.style)"
      return
        "\(hex(write.text)) at \(write.position.column),\(write.position.row)\(styled)"
    }
    return "\(size.columns)x\(size.rows)\(clears ? " cleared" : ""): \(writes)"
  }
}

private struct Write {
  var text: String
  var position: TerminalPosition
  var style: Style
}

private struct RandomScreens: RandomNumberGenerator {
  /// Narrow, wide, and joined characters, and the halves of clusters, which a terminal joins
  /// when they land in neighbouring cells.
  private static let texts = [
    "a", "b", " ", "│", "你", "🙂", "👨\u{200D}👩\u{200D}👧", "🇺🇸", "e\u{301}", "é", "ก็",
    "กำ", "ｶﾞ", "कि", "क्ष", "क", "ष", "क\u{94D}", "한", "ᄀ", "❤\u{FE0F}", "❤", "🕵", "☝🏽",
    "👍", "🏽", "🇺", "🇸", "👩\u{200D}", "\u{FF9E}", "\u{E33}", "\u{600}", "\u{D4E}",
    "ខ្មែរ", "ꦲꦏ꧀ꦱꦫ", "ᬓ᭄ᬱ", "☝️🏽", "👍\u{FE0E}", "⸺", "⸻", "မြန်မာ", "a🏽",
  ]

  private var state: UInt64

  init(seed: UInt64) {
    state = seed
  }

  /// SplitMix64, the same on every platform.
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    return value ^ (value >> 31)
  }

  private mutating func number(_ range: ClosedRange<Int>) -> Int {
    Int.random(in: range, using: &self)
  }

  private mutating func pick<Value>(_ values: [Value]) -> Value {
    values[number(0...values.count - 1)]
  }

  private mutating func chance(_ one: Int) -> Bool {
    number(1...one) == 1
  }

  mutating func frames() -> [ScreenChange] {
    var size = size()
    return (0..<number(2...5)).map { _ in
      if chance(10) {
        size = self.size()
      }
      let writes = (0..<number(0...(chance(4) ? 12 : 4))).map { _ in write(in: size) }
      return ScreenChange(size: size, clears: chance(6), writes: writes)
    }
  }

  private mutating func size() -> TerminalSize {
    TerminalSize(columns: number(1...10), rows: number(1...3))
  }

  private mutating func write(in size: TerminalSize) -> Write {
    let text = (0..<(chance(3) ? number(2...6) : 1)).map { _ in pick(Self.texts) }
    return Write(
      text: text.joined(),
      position: TerminalPosition(
        column: number(0...size.columns - 1), row: number(0...size.rows - 1)),
      style: chance(2) ? Style() : style())
  }

  private mutating func style() -> Style {
    var style = Style()
    if chance(2) {
      style.foreground = pick([.default, .ansi(.red), .rgb(1, 2, 3)])
    }
    if chance(2) {
      style.background = pick([.default, .ansi(.blue), .indexed(200)])
    }
    if chance(3) {
      style.attributes = pick([
        [.bold], [.dim], [.italic, .bold], [.reverse], [.strikethrough],
      ])
    }
    if chance(4) {
      style.underlineStyle = pick([.single, .curly])
      style.underlineColor = pick([.default, .ansi(.green)])
    }
    if chance(5) {
      style.hyperlink = try? Hyperlink(uri: "https://a.example")
    }
    return style
  }
}

extension Buffer {
  /// Whether some terminals draw a grapheme over a later one of its row that joins it.
  fileprivate var coversJoiningText: Bool {
    (0..<size.rows).contains { row in
      (0..<size.columns).contains { column in
        guard case .grapheme(let wide) = self[row, column].content,
          let reach = uncertainAdvance(of: wide, width: self[row, column].width)
        else {
          return false
        }
        return (column + self[row, column].width..<min(column + reach, size.columns))
          .contains { covered in
            guard case .grapheme(let grapheme) = self[row, covered].content else {
              return false
            }
            return graphemesMayJoin(wide, grapheme)
          }
      }
    }
  }

  /// Whether the terminal shows in one cell what the buffer holds at `column`. It draws
  /// apart a prepended mark and the character after it, which a terminal that keeps to
  /// UAX #29 does not. Terminals differ on the graphemes of `uncertainAdvance(of:width:)`,
  /// and one that draws such a grapheme wide covers the cells after it.
  fileprivate func isShownWhole(_ column: Int, row: Int) -> Bool {
    let leading =
      column > 0 && self[row, column].content == .continuation ? column - 1 : column
    return (0...leading).allSatisfy { other in
      guard case .grapheme(let grapheme) = self[row, other].content else {
        return true
      }
      let uncertain = uncertainAdvance(of: grapheme, width: self[row, other].width)
      guard other == leading else {
        return uncertain.map { other + $0 <= leading } ?? true
      }
      let scalars = grapheme.unicodeScalars
      let isPrepended =
        scalars.count > 1 && (scalars.first == "\u{600}" || scalars.first == "\u{D4E}")
      return !isPrepended && uncertain == nil
    }
  }
}

private func describe(_ cell: RenderedCell) -> String {
  cell == .blank ? "a blank" : "\(hex(String(cell.character))) \(cell)"
}

private func hex(_ text: String) -> String {
  text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }
    .joined(separator: " ")
}
