import TesseraCore
import TesseraLayout

/// What a ``SplitView`` keeps for its node: the shares the person gave the panes, and the cells
/// the last layout gave them.
///
/// The shares are those of the split's children, in order, a hidden one's among them: it is
/// no pane, and its share waits for it. The cells are those of the panes, the children in
/// sight.
///
/// The layout writes it as it measures and places the panes, and the dividers read it as
/// they take input and draw. A graph's passes run one at a time, so no write runs beside a
/// read.
package final class SplitNotes: Equatable, @unchecked Sendable {
  /// The pane of another split a split stands in.
  struct Place: Equatable {
    let split: SplitNotes
    /// Whether the pane is the last in sight.
    let isLast: Bool
  }

  /// The parts of a share a program is told: four decimals.
  private static let parts = 10_000

  /// The cells of each pane along the split.
  private(set) var cells: [Int] = []
  /// How many cells of each pane are out of sight behind the split's edge.
  private(set) var cuts: [Int] = []
  /// Whether the panes stand side by side.
  private(set) var isUpright = true
  /// The pane this split draws its lines into, in place of a ring of its own.
  var place: Place?

  /// The part of the whole each child has. The panes share the cells in the proportion of
  /// theirs.
  private var shares: [Double] = []
  /// Which of the children are the panes.
  private var shown: [Int] = []
  /// The parts a reset shares the cells of two panes by.
  private var defaults: [Double] = []
  /// The sizes the shares were last read from.
  private var seen: [Double] = []
  /// The sizes the person's last move wrote, which are no news from the program; empty
  /// before a move.
  private var written: [Double] = []
  /// How many times a divider has moved the panes, which a view compares to know that the
  /// last layout no longer holds.
  private(set) var moves = 0

  /// The shares as the program is told them.
  var change: [Double] {
    Self.told(shares, shown: shown)
  }

  /// The panes as their dividers see them, each named by its place among the children and
  /// asking for the cells it has.
  var panes: [SplitViewPane] {
    zip(shown, cells).map { index, cells in
      SplitViewPane(
        id: index,
        sizing: SplitViewPaneSizing(
          ideal: cells,
          defaultIdeal: Int((defaults[index] * Double(Self.parts)).rounded())))
    }
  }

  /// `shares`, one for each child, as the program is told them: four decimals each, that add
  /// up to one, where those of the children in `shown` are rounded last.
  static func told(_ shares: [Double], shown: [Int]) -> [Double] {
    var change = shares
    var sum = 0.0
    var told = 0
    // The hidden children go first, so that what the panes' shares are rounded by leaves
    // theirs alone.
    for index in shares.indices.filter({ !shown.contains($0) }) + shown {
      sum += shares[index]
      let end = Int((sum * Double(Self.parts)).rounded())
      change[index] = Double(end - told) / Double(Self.parts)
      told = end
    }
    return change
  }

  package static func == (lhs: SplitNotes, rhs: SplitNotes) -> Bool {
    lhs === rhs
  }

  /// The part of the whole each of `count` panes has when the program gives `sizes`: they
  /// are scaled to add up to one, and the panes with none share what the others leave, or
  /// where those leave nothing, have as much as those on average.
  static func shares(of sizes: [Double], count: Int) -> [Double] {
    let given = (0..<count).map { index -> Double? in
      guard index < sizes.count, sizes[index].isFinite, sizes[index] > 0 else {
        return nil
      }
      return sizes[index]
    }
    let sum = given.reduce(0) { $0 + ($1 ?? 0) }
    let missing = given.count { $0 == nil }
    let rest =
      sum < 1
      ? (1 - sum) / Double(max(missing, 1)) : sum / Double(max(count - missing, 1))
    let whole = sum + rest * Double(missing)
    return given.map { ($0 ?? rest) / whole }
  }

  /// Whether a pane, the last in sight or not, ends at the ring around the outermost split,
  /// so its right edge is that ring.
  func meetsRing(isLast: Bool) -> Bool {
    guard !isUpright || isLast else {
      return false
    }
    return place.map { $0.split.meetsRing(isLast: $0.isLast) } ?? true
  }

  /// Whether the shares follow `sizes` already.
  func follows(_ sizes: [Double]) -> Bool {
    seen == sizes
  }

  /// Reads the shares of the children from `sizes`, unless that is what they were last read
  /// from, when they keep the shares the person gave them. A split with no pane in sight
  /// keeps what it has.
  func adopt(_ sizes: [Double], places: [SplitPanePlace]) {
    guard let count = places.first?.count else {
      return
    }
    shown = places.map(\.index)
    let isSameCount = count == shares.count
    guard !isSameCount || sizes != seen else {
      return
    }
    seen = sizes
    shares = Self.shares(of: sizes, count: count)
    if !isSameCount || written.isEmpty || sizes != written {
      defaults = shares
      written = []
    }
  }

  /// Keeps where the last layout put the panes: the `cells` of each, and how many of them
  /// are out of sight.
  func place(cells: [Int], cuts: [Int], isUpright: Bool) {
    self.cells = cells
    self.cuts = cuts
    self.isUpright = isUpright
  }

  /// Gives the panes `cells`. With `writes`, the program holds the shares and is told them;
  /// without, they are kept here.
  func move(to cells: [Int], writes: (([Double]) -> Void)?) {
    let total = cells.reduce(0, +)
    guard cells.count == shown.count, total > 0 else {
      return
    }
    self.cells = cells
    moves += 1
    let held = shares
    let whole = shown.reduce(0) { $0 + shares[$1] }
    for (index, cells) in zip(shown, cells) {
      shares[index] = Double(cells) / Double(total) * whole
    }
    if let writes {
      let change = change
      // The shares are the program's until it hands them back.
      shares = held
      written = change
      writes(change)
    }
  }

  /// The cells of each pane in `room`: its share, rounded, and at least its floor.
  /// The panes at their floors leave the others less, which share it in the same
  /// proportion; the last of those takes what rounding leaves.
  func cells(of room: Int, floors: [Int]) -> [Int] {
    cells(of: room, floors: floors, shares: shares)
  }

  /// The cells each pane in `room` has by the shares a reset goes by.
  func defaultCells(of room: Int, floors: [Int]) -> [Int] {
    cells(of: room, floors: floors, shares: defaults)
  }

  private func cells(of room: Int, floors: [Int], shares: [Double]) -> [Int] {
    let shares = shown.map { shares[$0] }
    var cells = floors
    var open = Array(shares.indices)
    var free = room
    var whole = 1.0
    var isSettled = false
    while !isSettled {
      free = open.reduce(room - floors.reduce(0, +)) { $0 + floors[$1] }
      whole = open.reduce(0) { $0 + shares[$1] }
      let roomy = open.filter { shares[$0] / whole * Double(free) >= Double(floors[$0]) }
      isSettled = roomy.count == open.count
      open = roomy
    }
    var left = free
    var kept = open.reduce(0) { $0 + floors[$1] }
    for index in open {
      kept -= floors[index]
      let share = Int((shares[index] / whole * Double(free)).rounded())
      cells[index] =
        index == open.last ? left : min(max(share, floors[index]), left - kept)
      left -= cells[index]
    }
    return cells
  }
}
