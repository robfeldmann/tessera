/// One column of a table: what the column solver reads of it.
package struct ColumnFitColumn: Equatable, Sendable {
  /// The column's natural width in cells: the widest of its header and its cells.
  package let width: Int
  /// The hide order: a lower priority hides first.
  package let priority: Int
  /// The column's share of the spare width, or zero for a column that does not grow. A
  /// negative or non-finite `grow` counts as zero.
  package let grow: Double

  package init(width: Int, priority: Int = 0, grow: Double = 0) {
    precondition(width >= 0, "A column width must be nonnegative.")
    self.width = width
    self.priority = priority
    self.grow = grow.isFinite && grow > 0 ? grow : 0
  }
}

/// The rule that sizes a table's columns, solved once over the column maxima so that every
/// row gets the same widths.
///
/// While the columns and the gaps between them do not fit the available width, the column
/// with the lowest priority hides whole, and on a tie the rightmost goes first. Hiding stops
/// when the rest fit or one column is left. The fit test counts a column that grows as at
/// most ``growLeast`` cells wide, so a long growing column is cut rather than pushing
/// others out. The spare width goes to the growing columns in proportion to their `grow`,
/// each share rounded down, and the last of them takes what rounding leaves. When the kept
/// columns still overflow, the growing columns give up width first, each down to
/// ``growLeast`` at most, in proportion to its width above that; the cells that do not
/// divide evenly come off one each, from the last growing column backwards. Because the
/// fit test already counted them at that width, this always makes several kept columns
/// fit; only the last column standing can still overflow, and it narrows to the available
/// width.
///
/// Edge cases:
/// - No columns resolve to no widths and a total of 0.
/// - A nil available width hides, shrinks and grows nothing: every column keeps its natural
///   width.
/// - An available width of 0 leaves the one column that hides last, at width 0.
/// - A single column wider than the available width keeps its place at the available width,
///   whether or not it grows.
/// - When every column grows, the spare width is shared by their `grow` alone.
/// - With no growing column the spare width stays unused: the total is the kept widths plus
///   the gaps, below the available width.
package enum ColumnFit {
  /// The width a growing column counts as in the fit test, and gives up down to.
  package static let growLeast = 24

  /// The shares of the largest `grow` among the kept columns, so that proportions hold at
  /// any magnitude of weight.
  private static let growScale = 1_000_000.0

  /// The widths of `columns` in input order, nil for a hidden column, and the total width
  /// of the kept columns and the gaps between them.
  package static func resolve(
    _ columns: [ColumnFitColumn],
    gap: Int,
    available: Int?
  ) -> PriorityFitResolution {
    func item(_ index: Int, growth: Int) -> PriorityFitItem {
      let column = columns[index]
      return PriorityFitItem(
        width: column.width,
        least: column.grow > 0 ? growLeast : nil,
        priority: column.priority,
        rank: index,
        growth: growth
      )
    }
    // The first pass decides which columns show.
    let hiding = PriorityFit.resolve(
      columns.indices.map { item($0, growth: 0) }, spacing: gap, available: available)
    let kept = columns.indices.filter { hiding.widths[$0] != nil }
    let largest = kept.map { columns[$0].grow }.max() ?? 0
    let resolution = PriorityFit.resolve(
      kept.map { item($0, growth: shares(columns[$0].grow, largest: largest)) },
      spacing: gap, available: available)
    var widths: [Int?] = Array(repeating: nil, count: columns.count)
    for (place, index) in kept.enumerated() {
      widths[index] = resolution.widths[place]
    }
    if let available {
      let natural = kept.reduce(max(kept.count - 1, 0) * gap) { $0 + columns[$1].width }
      if natural > available, kept.count > 1 {
        giveUp(columns, kept: kept, overflow: natural - available, widths: &widths)
        return PriorityFitResolution(widths: widths, total: available)
      }
      let growing = kept.filter { columns[$0].grow > 0 }
      if natural < available, !growing.isEmpty {
        grow(
          columns, growing: growing, spare: available - natural, largest: largest,
          widths: &widths)
        return PriorityFitResolution(widths: widths, total: available)
      }
    }
    return PriorityFitResolution(widths: widths, total: resolution.total)
  }

  /// Gives `spare` cells to the `growing` kept columns in proportion to their `grow`, each
  /// share rounded down, and what rounding leaves to the last of them.
  private static func grow(
    _ columns: [ColumnFitColumn],
    growing: [Int],
    spare: Int,
    largest: Double,
    widths: inout [Int?]
  ) {
    let weights = growing.map { shares(columns[$0].grow, largest: largest) }
    let weight = weights.reduce(0, +)
    var remainder = spare
    for (place, index) in growing.enumerated() {
      let share =
        place == growing.count - 1
        ? remainder
        : min(_saturatingMultiplyDivide(spare, weights[place], weight), remainder)
      widths[index] = columns[index].width + share
      remainder -= share
    }
  }

  /// Takes `overflow` cells off the growing kept columns in proportion to their width
  /// above ``growLeast``.
  private static func giveUp(
    _ columns: [ColumnFitColumn],
    kept: [Int],
    overflow: Int,
    widths: inout [Int?]
  ) {
    let rooms = kept.map {
      columns[$0].grow > 0 ? max(columns[$0].width - growLeast, 0) : 0
    }
    let reducible = rooms.reduce(0, +)
    var taken = rooms.map { _saturatingMultiplyDivide(overflow, $0, reducible) }
    var remainder = overflow - taken.reduce(0, +)
    for place in rooms.indices.reversed()
    where remainder > 0 && taken[place] < rooms[place] {
      taken[place] += 1
      remainder -= 1
    }
    for (place, index) in kept.enumerated() {
      widths[index] = columns[index].width - taken[place]
    }
  }

  /// The integer shares of a `grow` against the largest: zero stays zero, and any other
  /// weight takes at least one share.
  private static func shares(_ grow: Double, largest: Double) -> Int {
    guard grow > 0 else {
      return 0
    }
    return max(Int((grow / largest * growScale).rounded()), 1)
  }
}
