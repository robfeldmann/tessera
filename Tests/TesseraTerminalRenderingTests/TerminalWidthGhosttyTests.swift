import Foundation
import TesseraTerminalBuffer
import TesseraTerminalSnapshotSupport
import TesseraTerminalTestSupport
import Testing

/// `terminalCellWidth` against how far Ghostty moves its cursor, with grapheme clustering
/// (mode 2027) on.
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
      return text.count == 1 && !isClusterException(scalars)
        // A cell holds no more than two.
        && terminalCellWidth(of: text) != min(ghostty.advance(of: text), 2)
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
}

private let seeds: Range<UInt64> = {
  let setting = ProcessInfo.processInfo.environment["TESSERA_RANDOM_SEEDS"]
  return 0..<(setting.flatMap(UInt64.init) ?? 8)
}()

/// The characters whose width is not Ghostty's, each for a reason.
private enum ScalarException {
  /// The Kirat Rai vowel signs join like Hangul vowels, but are letters of one cell to a
  /// terminal that goes by East Asian Width.
  case kiratRaiVowel
  /// No cell stores a mark by itself: a terminal would draw it into the cell before.
  case loneMark
  /// The two and three em dashes: Ghostty draws two cells, `wcwidth` and with it most
  /// terminals one.
  case longDash

  init?(_ scalar: Unicode.Scalar) {
    switch scalar.value {
    case 0x2E3A, 0x2E3B:
      self = .longDash
    case 0x16D63, 0x16D67...0x16D6A:
      self = .kiratRaiVowel
    default:
      guard scalar.properties.generalCategory == .spacingMark else {
        return nil
      }
      self = .loneMark
    }
  }
}

/// Whether the width of a cluster of `scalars` may differ from Ghostty's.
private func isClusterException(_ scalars: [Unicode.Scalar]) -> Bool {
  guard let first = scalars.first else {
    return true
  }
  // A cluster that starts with a mark takes no cell, as `ScalarException.loneMark`.
  if first.properties.generalCategory == .spacingMark
    || first.properties.generalCategory == .nonspacingMark
  {
    return true
  }
  // A skin tone after a character that takes none: Swift keeps them one cluster, and a
  // terminal draws them apart, past the two cells a cell can hold.
  if zip(scalars, scalars.dropFirst()).contains(where: {
    !$0.properties.isEmojiModifierBase && $1.properties.isEmojiModifier
  }) {
    return true
  }
  // `U+FE0E` after a pictograph with emoji presentation past U+1F000: a few have a text form,
  // which no Unicode property tells, and most terminals leave all of them two cells.
  if scalars.count > 1, scalars[1].value == 0xFE0E, first.value >= 0x1F000,
    first.properties.isEmojiPresentation
  {
    return true
  }
  // `U+FE0E` later than second, after a joiner: Ghostty narrows the whole cluster for the
  // character before the selector, and other terminals go by the first.
  if scalars.dropFirst(2).contains(where: { $0.value == 0xFE0E }) {
    return true
  }
  // A prepended mark takes a cell of its own in Ghostty, so a variation selector then picks
  // the width of the character after it.
  return (first.value == 0x0600 || first.value == 0x0D4E)
    && scalars.contains { $0.value == 0xFE0E || $0.value == 0xFE0F }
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

private func hex(_ text: String) -> String {
  text.unicodeScalars.map { String($0.value, radix: 16, uppercase: true) }
    .joined(separator: " ")
}
