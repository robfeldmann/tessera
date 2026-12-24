import TesseraCore
import TesseraLayout

/// What a ``Split`` keeps for its node: the shares the person gave the panes, and the cells
/// the last layout gave them.
///
/// The layout writes it as it measures and places the panes, and the dividers read it as
/// they take input and draw. A graph's passes run one at a time, so no write runs beside a
/// read.
package final class SplitNotes: Equatable, @unchecked Sendable {
  /// The pane of another split a split stands in.
  struct Place: Equatable {
    let split: SplitNotes
    let index: Int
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

  /// The part of the panes' cells each pane has.
  private var shares: [Double] = []
  /// The parts a reset shares the cells of two panes by.
  private var defaults: [Double] = []
  /// The sizes the shares were last read from.
  private var seen: [Double] = []
  /// The sizes the person's last move wrote, which are no news from the program; empty
  /// before a move.
  private var written: [Double] = []

  /// The shares as the program is told them: four decimals each, that add up to one.
  var change: [Double] {
    var sum = 0.0
    var told = 0
    return shares.map { share in
      sum += share
      let end = Int((sum * Double(Self.parts)).rounded())
      defer { told = end }
      return Double(end - told) / Double(Self.parts)
    }
  }

  /// The panes as their dividers see them, each asking for the cells it has.
  var panes: [SplitViewPane] {
    cells.indices.map { index in
      SplitViewPane(
        id: index,
        sizing: SplitViewPaneSizing(
          ideal: cells[index],
          defaultIdeal: Int((defaults[index] * Double(Self.parts)).rounded())))
    }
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

  /// Whether the pane at `index` ends at the ring around the outermost split, so its right
  /// edge is that ring.
  func meetsRing(at index: Int) -> Bool {
    guard !isUpright || index == cells.count - 1 else {
      return false
    }
    return place.map { $0.split.meetsRing(at: $0.index) } ?? true
  }

  /// Whether the shares follow `sizes` already.
  func follows(_ sizes: [Double]) -> Bool {
    seen == sizes
  }

  /// Reads the shares of `count` panes from `sizes`, unless that is what they were last read
  /// from, when the panes keep the shares the person gave them.
  func adopt(_ sizes: [Double], count: Int) {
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
    guard cells.count == shares.count, total > 0 else {
      return
    }
    self.cells = cells
    let held = shares
    shares = cells.map { Double($0) / Double(total) }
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
