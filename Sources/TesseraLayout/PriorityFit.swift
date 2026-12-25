import TesseraCore
import TesseraTerminalCore

/// One entry of a priority fit: a child of a row, or a column of a table.
package struct PriorityFitItem: Equatable, Sendable {
  /// How an item takes part in the fit.
  package enum Role: Equatable, Sendable {
    /// An item that can be dropped and is separated from its kept neighbours by the
    /// spacing.
    case content
    /// An item that is never dropped, takes no spacing, and still takes its width.
    case spacer
  }

  /// The item's natural width, which it keeps when the kept items fit.
  package let width: Int
  /// The least the item truncates down to when it is kept but the kept items' natural
  /// widths do not fit, or nil for an item that does not truncate. The drop test counts the
  /// smaller of this and ``width``.
  package let least: Int?
  /// The drop order: a lower priority drops first.
  package let priority: Int
  /// The tie-break between equal priorities: the larger rank drops first.
  package let rank: Int
  /// The item's share of the width left over; zero for an item that does not grow.
  package let growth: Int
  /// Whether the item holds its least width, which is its width when it has no least. Once
  /// an item has dropped, a holding item is cut back to its least width, so the room the
  /// drop frees does not return to it as width it had before; it takes a share of that room
  /// only by its growth. As the last item standing it drops whole when less than its least
  /// width is left, rather than giving up the overflow.
  package let holds: Bool
  package let role: Role

  package init(
    width: Int,
    least: Int? = nil,
    priority: Int = 0,
    rank: Int,
    growth: Int = 0,
    holds: Bool = false,
    role: Role = .content
  ) {
    precondition(width >= 0, "A priority fit width must be nonnegative.")
    precondition((least ?? 0) >= 0, "A priority fit least width must be nonnegative.")
    precondition(growth >= 0, "A priority fit growth must be nonnegative.")
    self.width = width
    self.least = least
    self.priority = priority
    self.rank = rank
    self.growth = growth
    self.holds = holds
    self.role = role
  }
}

/// The widths a priority fit gives its items.
package struct PriorityFitResolution: Equatable, Sendable {
  /// Each item's width in input order, or nil for an item that was dropped.
  package let widths: [Int?]
  /// The kept widths plus the spacing between kept content items.
  package let total: Int
}

/// The rule that fits items into a width by priority.
///
/// The fit test counts each item at the smaller of its width and its ``PriorityFitItem/least``.
/// While the kept items and the spacing between them exceed the available width, the
/// content item with the lowest priority is dropped whole; on a tie the one with the
/// larger rank goes first. This repeats until what remains fits, or only a single content
/// item is still there.
/// Once an item has dropped, the kept items that hold their least width are cut back to it.
/// If the kept items' natural widths still exceed the available width, the kept items with
/// a least width give up the overflow, one after the other in the order they would drop,
/// each down to its least width at most. The last content item standing keeps its place and
/// gives up what overflows, down to zero, or drops whole if it holds its least width and
/// less than that is left. The width left over is shared among the kept
/// items that grow, by their growth, and a cell that does not divide evenly goes to the
/// earliest of them. With no available width nothing is dropped, nothing truncates, and
/// nothing grows.
package enum PriorityFit {
  package static func resolve(
    _ items: [PriorityFitItem],
    spacing: Int,
    available: Int?
  ) -> PriorityFitResolution {
    precondition(spacing >= 0, "A priority fit spacing must be nonnegative.")
    var kept = Array(repeating: true, count: items.count)
    var contentCount = items.count { $0.role == .content }
    var widths: [Int?] = items.map(\.width)
    var total = keptTotal(widths, spacing: spacing, contentCount: contentCount)

    guard let available else {
      return PriorityFitResolution(widths: widths, total: total)
    }

    var counted = items.map { min($0.width, $0.least ?? $0.width) }
    var countedTotal = keptTotal(
      counted.map { Optional($0) }, spacing: spacing, contentCount: contentCount)
    while countedTotal > available, contentCount > 1,
      let drop = items.indices
        .filter({ kept[$0] && items[$0].role == .content })
        .min(by: { lhs, rhs in
          (items[lhs].priority, -items[lhs].rank, -lhs)
            < (items[rhs].priority, -items[rhs].rank, -rhs)
        })
    {
      kept[drop] = false
      widths[drop] = nil
      counted[drop] = 0
      contentCount -= 1
      countedTotal = keptTotal(
        items.indices.map { kept[$0] ? counted[$0] : nil }, spacing: spacing,
        contentCount: contentCount)
    }
    if contentCount < items.count(where: { $0.role == .content }) {
      for index in items.indices where kept[index] && items[index].holds {
        widths[index] = counted[index]
      }
    }
    total = keptTotal(widths, spacing: spacing, contentCount: contentCount)

    if total > available, contentCount > 1 {
      let giving = items.indices
        .filter { kept[$0] && items[$0].least != nil }
        .sorted { lhs, rhs in
          (items[lhs].priority, -items[lhs].rank, -lhs)
            < (items[rhs].priority, -items[rhs].rank, -rhs)
        }
      for index in giving where total > available {
        let cut = min((widths[index] ?? 0) - counted[index], total - available)
        widths[index] = (widths[index] ?? 0) - cut
        total -= cut
      }
    }

    if total > available {
      if let last = items.indices.first(where: { kept[$0] && items[$0].role == .content })
      {
        let width = max((widths[last] ?? 0) - (total - available), 0)
        if items[last].holds, width < counted[last] {
          total -= widths[last] ?? 0
          widths[last] = nil
        } else {
          total -= (widths[last] ?? 0) - width
          widths[last] = width
        }
      }
      return PriorityFitResolution(widths: widths, total: total)
    }

    let growing = items.indices.filter { kept[$0] && items[$0].growth > 0 }
    guard !growing.isEmpty else {
      return PriorityFitResolution(widths: widths, total: total)
    }
    let spare = available - total
    let weight = _saturatingSum(growing.map { items[$0].growth })
    var remainder = spare
    for index in growing {
      let share = min(
        _saturatingMultiplyDivide(spare, items[index].growth, weight), remainder)
      widths[index] = (widths[index] ?? 0) + share
      remainder -= share
    }
    for index in growing.prefix(remainder) {
      widths[index] = widths[index].map { $0 + 1 }
    }
    return PriorityFitResolution(widths: widths, total: available)
  }

  /// The kept widths, those of `widths` that are not nil, plus the spacing between the
  /// content items.
  private static func keptTotal(
    _ widths: [Int?],
    spacing: Int,
    contentCount: Int
  ) -> Int {
    _saturatingAdd(
      _saturatingSum(widths.compactMap(\.self)),
      _saturatingMultiply(spacing, max(contentCount - 1, 0))
    )
  }
}

/// The least width and the hold a child gives its enclosing ``PriorityRow``.
package struct _PriorityFitBound: Equatable {
  package var least: Int?
  package var holds: Bool
}

package enum _PriorityFitBoundKey: LayoutValueKey {
  package static let defaultValue = _PriorityFitBound(least: nil, holds: false)
}

extension View {
  /// Gives an enclosing ``PriorityRow`` this child's ``PriorityFitItem/least`` and
  /// ``PriorityFitItem/holds``.
  package func priorityFitBound(least: Int? = nil, holds: Bool = false) -> some View {
    layoutValue(
      key: _PriorityFitBoundKey.self, value: _PriorityFitBound(least: least, holds: holds)
    )
  }
}

/// A row that keeps its children one line wide by dropping the least important.
///
/// Each child reads its priority from ``View/layoutPriority(_:)``. While the children's
/// ideal widths and the spacing between them exceed the proposed width, the child with
/// the lowest priority is dropped whole and given a zero frame; the last child standing
/// stays and is proposed what is left, and a child that cannot narrow is clipped. On a
/// tie the child nearest the middle drops first: children before the first ``Spacer``
/// belong to the leading edge and the rest to the trailing edge, each edge drops its
/// child farthest from that edge, and the two edges take turns from the middle out, the
/// trailing one first on an exact tie. Children sit on the row's top edge. The width left
/// over goes to the children that grow: a ``Spacer``, which takes no spacing and never
/// drops, and a child marked ``View/flex(_:)`` with ``FlexConstraint/fill(_:)``, by its
/// weight. A child may bound how far it gives way with ``View/priorityFitBound(least:holds:)``.
/// The row reads no other ``FlexConstraint``.
package struct PriorityRow<Content: View>: View, _LayoutView {
  package typealias Body = Never

  private let content: Content
  private let layout: _PriorityRowLayout

  package init(spacing: Int = 0, @ViewBuilder content: () -> Content) {
    precondition(spacing >= 0, "PriorityRow spacing must be nonnegative.")
    self.content = content()
    layout = _PriorityRowLayout(spacing: spacing)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment._stackAxis = .horizontal
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides + [.named("stackAxis")],
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    layout.sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    layout.placeSubviews(in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout
  }
}

private struct _PriorityRowLayout: Equatable, Layout {
  let spacing: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let resolution = resolve(proposal, subviews: subviews)
    var rows = 0
    for (index, width) in resolution.widths.enumerated() {
      guard let width else {
        continue
      }
      let size = subviews[index].sizeThatFits(
        ProposedSize(width: width, height: proposal.height)
      )
      rows = max(rows, size.rows)
    }
    return TerminalSize(columns: resolution.total, rows: rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let resolution = resolve(proposal, subviews: subviews)
    var column = bounds.origin.column
    var placedContent = false
    for (index, width) in resolution.widths.enumerated() {
      guard let width else {
        continue
      }
      let subview = subviews[index]
      if !subview._isSpacer {
        if placedContent {
          column = _saturatingOffset(column, spacing)
        }
        placedContent = true
      }
      subview.place(
        at: TerminalPosition(column: column, row: bounds.origin.row),
        proposal: ProposedSize(width: width, height: proposal.height)
      )
      column = _saturatingOffset(column, width)
    }
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews)
    -> PriorityFitResolution
  {
    let ideal = ProposedSize(width: nil, height: proposal.height)
    let trailingStart = subviews.firstIndex { $0._isSpacer } ?? subviews.endIndex
    var items: [PriorityFitItem] = []
    items.reserveCapacity(subviews.count)
    var leadingDistance = 0
    var trailingDistance = subviews[trailingStart...].count { !$0._isSpacer }
    for index in subviews.indices {
      let subview = subviews[index]
      let width = subview.sizeThatFits(ideal).columns
      if subview._isSpacer {
        items.append(PriorityFitItem(width: width, rank: 0, growth: 1, role: .spacer))
        continue
      }
      let rank: Int
      if index < trailingStart {
        rank = 2 * leadingDistance
        leadingDistance += 1
      } else {
        trailingDistance -= 1
        rank = 2 * trailingDistance + 1
      }
      var growth = 0
      if case .fill(let weight) = subview[FlexConstraint.self] {
        growth = weight
      }
      let bound = subview[_PriorityFitBoundKey.self]
      items.append(
        PriorityFitItem(
          width: width, least: bound.least, priority: subview.priority, rank: rank,
          growth: growth, holds: bound.holds)
      )
    }
    return PriorityFit.resolve(items, spacing: spacing, available: proposal.width)
  }
}
