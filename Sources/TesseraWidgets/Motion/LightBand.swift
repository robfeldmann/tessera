import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The band of light that passes over a line of cells: two cells of the middle step, four
/// of the high one and two of the middle again, eight in all.
///
/// Its place follows from the clock and the width of what it passes over, so views of one
/// width light up together. A pass takes 25 frames of 80 ms: the band starts before the
/// first cell and ends past the last, whatever the width.
struct LightBand: Equatable {
  /// How long the band stands in one place.
  static let frame = Duration.milliseconds(80)

  private static let cells = 8
  private static let pass = 25

  /// The column of the band's first cell, left of zero while it enters.
  let start: Int

  /// The band over `width` cells at `now`, moving as `variant` says.
  init(over width: Int, at now: Duration, variant: ShimmerVariant = .classic) {
    let frames = Int(truncatingIfNeeded: now.attoseconds / Self.frame.attoseconds)
    let step: Int
    switch variant {
    case .classic:
      step = frames % Self.pass
    case .kitt:
      let there = frames % (2 * Self.pass)
      step = there > Self.pass ? 2 * Self.pass - there : there
    }
    start = step * (width + Self.cells) / Self.pass - Self.cells
  }

  /// The columns below `width` the band stands on.
  func columns(below width: Int) -> Range<Int> {
    let lower = min(max(start, 0), width)
    return lower..<min(max(start + Self.cells, lower), width)
  }

  /// Whether `column`, one the band stands on, is one of its four brightest.
  func isHigh(_ column: Int) -> Bool {
    (2..<Self.cells - 2).contains(column - start)
  }
}
