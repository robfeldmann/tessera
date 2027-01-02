import Foundation
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalSnapshotSupport
import TesseraTerminalTestSupport
import Testing

@testable import TesseraTerminalRendering

/// `terminalCellWidth` against how far Ghostty moves its cursor with grapheme clustering
/// (mode 2027) on, and rows of text as the renderer writes them, with clustering on and off.
///
/// To look further than a normal run does, set `TESSERA_RANDOM_SEEDS` to the number of seeds
/// to try.
@Suite(
  .disabled(
    if: VirtualTerminal.isGhosttyUnavailable,
    "Ghostty virtual terminal support is unavailable in this build."))
struct TerminalWidthGhosttyTests {
  @Test
  func `every character takes the cells Ghostty gives it`() {
    let ghostty = GhosttyCursor()
    var differing: [String] = []
    for value in 0...0x10FFFF as ClosedRange<UInt32> {
      guard let scalar = Unicode.Scalar(value), !scalar.steersTerminal,
        scalar.properties.generalCategory != .unassigned
      else {
        continue
      }
      let text = String(scalar)
      let expected = terminalCellWidth(of: text)
      let actual = ghostty.advance(of: text)
      if actual != expected, ScalarException(scalar) == nil {
        differing.append("\(hex(text)): \(expected), Ghostty \(actual)")
      }
    }
    #expect(differing.isEmpty, "\(differing.count) differ: \(differing.prefix(20))")
  }

  @Test(arguments: seeds)
  func `a cluster takes the cells Ghostty gives it`(seed: UInt64) {
    let ghostty = GhosttyCursor()
    var random = RandomCluster(seed: seed)
    func differs(_ scalars: [Unicode.Scalar]) -> Bool {
      let text = String(String.UnicodeScalarView(scalars))
      guard text.count == 1, !isClusterException(scalars) else {
        return false
      }
      let width = terminalCellWidth(of: text)
      let actual = ghostty.advance(of: text)
      // Where terminals differ, the renderer places the cursor again, and needs only to
      // know how far it can have gone.
      return uncertainAdvance(of: text, width: width).map { actual > $0 }
        ?? (actual != width)
    }

    for _ in 0..<2_000 {
      var scalars = random.scalars()
      guard differs(scalars) else {
        continue
      }
      var index = 0
      while index < scalars.count {
        var shorter = scalars
        shorter.remove(at: index)
        if differs(shorter) {
          scalars = shorter
        } else {
          index += 1
        }
      }
      let text = String(String.UnicodeScalarView(scalars))
      Issue.record(
        """
        Seed \(seed), cluster \(hex(text)): \(terminalCellWidth(of: text)), Ghostty \
        \(ghostty.advance(of: text))
        """)
      return
    }
  }

  @Test(arguments: [
    "\u{261D}\u{FE0F}\u{1F3FD}", "a\u{1F3FD}", "\u{2E3A}", "\u{2E3B}", "\u{600}\u{2E3A}",
  ])
  func `a cluster drawn wider than counted leaves the screen unscrolled`(cluster: String)
  {
    let size = TerminalSize(columns: 4, rows: 2)
    var buffer = Buffer(size: size)
    buffer.write("x", at: TerminalPosition(column: 0, row: 0))
    let column = size.columns - terminalCellWidth(of: cluster)
    buffer.write(cluster, at: TerminalPosition(column: column, row: 1))
    let terminal = VirtualTerminal.ghosttyOrUnavailable(
      cols: size.columns, rows: size.rows)

    terminal.feed(repaint(buffer, clusters: true))

    #expect(terminal.cell(row: 0, column: 0).text == "x")
  }

  @Test(arguments: ["👍\u{FE0E}", "\u{16D63}", "a\u{1F3FD}", "\u{261D}\u{FE0F}\u{1F3FD}"])
  func `text after a cluster that terminals differ on is where the buffer has it`(
    cluster: String
  ) {
    let size = TerminalSize(columns: 12, rows: 1)
    var buffer = Buffer(size: size)
    // The marker starts the cells after the cluster.
    buffer.write(cluster, at: TerminalPosition(column: 0, row: 0))
    let column = terminalCellWidth(of: cluster)
    buffer.write("|||||", at: TerminalPosition(column: column, row: 0))
    let terminal = VirtualTerminal.ghosttyOrUnavailable(
      cols: size.columns, rows: size.rows)

    terminal.feed(repaint(buffer, clusters: true))

    let cells = terminal.snapshot().cells[0]
    #expect(cells.lastIndex { $0.character == "|" } == column + 4)
  }

  @Test(arguments: seeds)
  func `a row of text in many scripts ends where the buffer does`(seed: UInt64) {
    var random = RandomRow(seed: seed)
    let size = TerminalSize(columns: 80, rows: 2)
    let terminals = [true, false].map { clusters in
      let terminal = VirtualTerminal.ghosttyOrUnavailable(
        cols: size.columns, rows: size.rows)
      if !clusters {
        terminal.feed("\u{1B}[?2027l")
      }
      return (clusters: clusters, terminal: terminal)
    }

    /// Where the marker after `scalars` is in the buffer and on each screen, if not one
    /// column.
    func problem(_ scalars: [Unicode.Scalar]) -> String? {
      let text = String(String.UnicodeScalarView(scalars)) + "|"
      // A prepended mark takes the marker into its own cell.
      guard text.last == "|" else {
        return nil
      }
      var buffer = Buffer(size: size)
      buffer.write(text, at: TerminalPosition(column: 0, row: 0))
      let expected = (0..<size.columns).first { buffer[0, $0].content == .grapheme("|") }
      for (clusters, terminal) in terminals {
        terminal.feed(repaint(buffer, clusters: clusters))
        let actual = terminal.snapshot().cells[0].firstIndex { $0.character == "|" }
        if actual != expected {
          return """
            clustering \(clusters ? "on" : "off"): the marker is at column \
            \(expected ?? -1) of the buffer and \(actual ?? -1) of the screen
            """
        }
      }
      return nil
    }

    for _ in 0..<500 {
      var scalars = random.scalars()
      guard problem(scalars) != nil else {
        continue
      }
      var index = 0
      while index < scalars.count {
        var shorter = scalars
        shorter.remove(at: index)
        if problem(shorter) != nil {
          scalars = shorter
        } else {
          index += 1
        }
      }
      Issue.record(
        """
        Seed \(seed), row \(hex(String(String.UnicodeScalarView(scalars)))): \
        \(problem(scalars) ?? "")
        """)
      return
    }
  }
}

private func repaint(_ buffer: Buffer, clusters: Bool) -> [UInt8] {
  var renderer = Renderer()
  var bytes: [UInt8] = []
  renderer.encodeFrame(
    previous: nil, current: buffer, wrapInSynchronizedOutput: false,
    colorCapability: .truecolor, terminalClustersGraphemes: clusters, into: &bytes)
  return bytes
}

private let seeds: Range<UInt64> = {
  let setting = ProcessInfo.processInfo.environment["TESSERA_RANDOM_SEEDS"]
  return 0..<(setting.flatMap(UInt64.init) ?? 8)
}()

/// The characters whose width is not Ghostty's, each for a reason.
private enum ScalarException {
  /// The Kirat Rai vowel signs join like Hangul vowels, but are letters of one cell to a
  /// terminal that goes by East Asian Width. The renderer places the cursor again after
  /// them.
  case kiratRaiVowel
  /// A mark that is drawn on the character before it. By itself it has none, and no cell
  /// stores it.
  case loneMark
  /// The two and three em dashes: Ghostty draws two cells, `wcwidth` and with it most
  /// terminals one. The renderer places the cursor again after them.
  case longDash

  init?(_ scalar: Unicode.Scalar) {
    switch scalar.value {
    case 0x2E3A, 0x2E3B:
      self = .longDash
    case 0x16D63, 0x16D67...0x16D6A:
      self = .kiratRaiVowel
    default:
      guard scalar.properties.generalCategory == .spacingMark, isDrawnOnPrevious(scalar)
      else {
        return nil
      }
      self = .loneMark
    }
  }
}

/// Whether a mark is drawn on the character before it, unlike a Burmese vowel such as `ာ`.
private func isDrawnOnPrevious(_ scalar: Unicode.Scalar) -> Bool {
  "က\(scalar)".count == 1
}

/// Whether the width of a cluster of `scalars` may differ from Ghostty's.
private func isClusterException(_ scalars: [Unicode.Scalar]) -> Bool {
  guard let first = scalars.first else {
    return true
  }
  // A cluster that starts with a mark takes no cell, as `ScalarException.loneMark`.
  switch first.properties.generalCategory {
  case .nonspacingMark:
    return true
  case .spacingMark where isDrawnOnPrevious(first):
    return true
  default:
    return false
  }
}

/// A Ghostty screen asked only how far text moves its cursor.
private struct GhosttyCursor {
  let terminal = VirtualTerminal.ghosttyOrUnavailable(cols: 40, rows: 1)

  func advance(of text: String) -> Int {
    terminal.feed("\r\u{1B}[2K" + text)
    return terminal.cursorPosition().column
  }
}

/// Clusters built from the characters that decide a width, whole and not.
private struct RandomCluster: RandomNumberGenerator {
  private static let bases: [Unicode.Scalar] = Array(
    "a1#©中あか한ᄀᅟᅡ각ｶกກकকക்ا؀ൎမកᮅ𑄃😀🕵✌❤✓✅🇺🏴☝👩🈚".unicodeScalars)

  private static let extensions: [Unicode.Scalar] = [
    0x0301, 0x093F, 0x094D, 0x09BE, 0x09CD, 0x0D4D, 0x0BBE, 0x3099, 0x17D2, 0x1039,
    0x1B44,
    0x0E33, 0x0EB3, 0x0E47, 0xFE0E, 0xFE0F, 0x200C, 0x200D, 0x20E3, 0x302E, 0xFF9E,
    0xFF9F,
    0x1100, 0x1161, 0x11A8, 0xAC00, 0x0915, 0x0937, 0x0995, 0x2640, 0x1F1F8, 0x1F3FD,
    0x1F600,
    0xE0067, 0xE007F,
  ].compactMap(Unicode.Scalar.init)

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

  mutating func scalars() -> [Unicode.Scalar] {
    var scalars = [Self.bases[Int.random(in: Self.bases.indices, using: &self)]]
    for _ in 0..<Int.random(in: 1...4, using: &self) {
      scalars.append(
        Self.extensions[Int.random(in: Self.extensions.indices, using: &self)])
    }
    return scalars
  }
}

/// Rows of letters and marks, each from one script, with the joiners and selectors.
private struct RandomRow: RandomNumberGenerator {
  private static let scripts: [[Unicode.Scalar]] = [
    0x0041...0x007A, 0x00C0...0x036F, 0x0370...0x052F, 0x0531...0x058A, 0x0591...0x05F4,
    0x0600...0x06FF, 0x0710...0x074A, 0x0780...0x07B1, 0x07C0...0x07FA, 0x0900...0x097F,
    0x0980...0x09FF, 0x0A00...0x0A7F, 0x0A80...0x0AFF, 0x0B00...0x0B7F, 0x0B80...0x0BFF,
    0x0C00...0x0C7F, 0x0C80...0x0CFF, 0x0D00...0x0D7F, 0x0D80...0x0DFF, 0x0E00...0x0E7F,
    0x0E80...0x0EFF, 0x0F00...0x0FDA, 0x1000...0x109F, 0x10A0...0x10FF, 0x1100...0x11FF,
    0x1200...0x139F, 0x1700...0x177F, 0x1780...0x17FF, 0x1800...0x18AA, 0x1900...0x194F,
    0x1950...0x19DF, 0x1A00...0x1A1F, 0x1A20...0x1AAD, 0x1B00...0x1B7F, 0x1B80...0x1BBF,
    0x1BC0...0x1BFF, 0x1C00...0x1C4F, 0x1CC0...0x1CFA, 0x3041...0x30FF, 0x4E00...0x4E40,
    0xA800...0xA82F, 0xA880...0xA8D9, 0xA8E0...0xA8FF, 0xA900...0xA97F, 0xA980...0xA9DF,
    0xA9E0...0xAA7F, 0xAA80...0xAADF, 0xAAE0...0xAAF6, 0xABC0...0xABF9, 0xAC00...0xAC40,
    0xFF61...0xFF9F, 0x10A00...0x10A58, 0x11000...0x1107F, 0x11080...0x110CD,
    0x11100...0x11147, 0x11180...0x111DF, 0x11200...0x11241, 0x112B0...0x112F9,
    0x11300...0x11374, 0x11380...0x113E2, 0x11400...0x11461, 0x11480...0x114D9,
    0x11580...0x115DD, 0x11600...0x11659, 0x11680...0x116C9, 0x11700...0x11746,
    0x11800...0x1183B, 0x11900...0x11959, 0x119A0...0x119E4, 0x11A00...0x11A47,
    0x11A50...0x11AA2, 0x11C00...0x11C6C, 0x11C70...0x11CB6, 0x11D00...0x11D59,
    0x11D60...0x11DA9, 0x11EE0...0x11EF8, 0x11F00...0x11F59, 0x16100...0x16139,
    0x16D40...0x16D79,
  ].map { (range: ClosedRange<UInt32>) in
    range.compactMap(Unicode.Scalar.init).filter {
      !$0.steersTerminal && $0.properties.generalCategory != .unassigned
    }
  }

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

  private mutating func pick(_ scalars: [Unicode.Scalar]) -> Unicode.Scalar {
    scalars[Int.random(in: scalars.indices, using: &self)]
  }

  mutating func scalars() -> [Unicode.Scalar] {
    let script = Self.scripts[Int.random(in: Self.scripts.indices, using: &self)]
    // The marks that stack the next letter, which decide where clusters end.
    let viramas = script.filter { $0.properties.canonicalCombiningClass == .virama }
    return (0..<Int.random(in: 1...12, using: &self)).map { _ in
      switch Int.random(in: 0..<20, using: &self) {
      case 0:
        pick(["\u{200C}", "\u{200D}", "\u{FE0F}", " "])
      case 1...5 where !viramas.isEmpty:
        pick(viramas)
      default:
        pick(script)
      }
    }
  }
}

private func hex(_ text: String) -> String {
  text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }
    .joined(separator: " ")
}
