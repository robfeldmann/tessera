/// Where a stack places a child smaller than its line across the axis.
package enum CrossAlignment: Equatable, Sendable {
  /// Half the slack before the child, rounded down.
  case center
  /// The trailing or bottom edge.
  case end
  /// The leading or top edge.
  case start
}

/// What one view asks of the length it shares with others, in cells.
package struct SpaceItem {
  /// The cells it has when there are neither too many nor too few.
  package let ideal: Int
  /// The fewest cells it shrinks to.
  package let floor: Int
  /// The most cells it grows to, `nil` for no limit.
  package let growthCap: Int?
  /// The higher grows first and shrinks last.
  package let priority: Int

  /// An item of exactly `extent` cells.
  package static func fixed(_ extent: Int) -> Self {
    let extent = max(extent, 0)
    return Self(ideal: extent, floor: extent, growthCap: extent, priority: 0)
  }

  /// An item of `ideal` cells that shrinks to `minimum` and grows to `maximum`.
  package static func range(
    minimum: Int,
    ideal: Int,
    maximum: Int?,
    priority: Int
  ) -> Self {
    precondition(minimum >= 0, "A minimum must be nonnegative.")
    precondition(ideal >= minimum, "An ideal must not be below its minimum.")
    if let maximum {
      precondition(maximum >= ideal, "A maximum must not be below its ideal.")
    }
    return Self(ideal: ideal, floor: minimum, growthCap: maximum, priority: priority)
  }
}

/// Shares a length out among items that each have an ideal and limits.
///
/// Every item starts from its ideal. Cells left over go to the items of the highest priority
/// in equal parts, each up to its cap, then to those of the next. Cells short are taken from
/// the items of the lowest priority first, in equal parts, each down to its floor. Of cells
/// that do not divide evenly, earlier items get one more, and later items give one more.
package enum SpaceResolver {
  /// The cells of each of `items` in a length of `available`, or their ideals when it is
  /// `nil`. They come to less than `available` when all are at their caps, and to more when
  /// all are at their floors.
  package static func resolve(available: Int?, items: [SpaceItem]) -> [Int] {
    var allocations = items.map(\.ideal)
    guard let available = available.map({ max($0, 0) }) else {
      return allocations
    }
    let total = _saturatingSum(allocations)
    let priorities = Set(items.map(\.priority))
    if total < available {
      var remainder = available - total
      for priority in priorities.sorted(by: >) where remainder > 0 {
        let tier = items.indices.filter { items[$0].priority == priority }
        grow(tier, of: items, allocations: &allocations, remainder: &remainder)
      }
    } else if total > available {
      var deficit = total - available
      for priority in priorities.sorted() where deficit > 0 {
        let tier = items.indices.filter { items[$0].priority == priority }
        shrink(tier, of: items, allocations: &allocations, deficit: &deficit)
      }
    }
    return allocations
  }

  private static func grow(
    _ tier: [Int],
    of items: [SpaceItem],
    allocations: inout [Int],
    remainder: inout Int
  ) {
    while remainder > 0 {
      let eligible = tier.filter { index in
        items[index].growthCap.map { allocations[index] < $0 } ?? true
      }
      guard !eligible.isEmpty else {
        return
      }
      // At least one cell each, until none is left, when there are fewer cells than items.
      let share = max(remainder / eligible.count, 1)
      for index in eligible where remainder > 0 {
        let room = items[index].growthCap.map { $0 - allocations[index] } ?? Int.max
        let increase = min(share, room, remainder)
        allocations[index] = _saturatingAdd(allocations[index], increase)
        remainder -= increase
      }
    }
  }

  private static func shrink(
    _ tier: [Int],
    of items: [SpaceItem],
    allocations: inout [Int],
    deficit: inout Int
  ) {
    while deficit > 0 {
      let eligible = tier.filter { allocations[$0] > items[$0].floor }
      guard !eligible.isEmpty else {
        return
      }
      let share = max(deficit / eligible.count, 1)
      for index in eligible.reversed() where deficit > 0 {
        let decrease = min(share, allocations[index] - items[index].floor, deficit)
        allocations[index] -= decrease
        deficit -= decrease
      }
    }
  }
}
