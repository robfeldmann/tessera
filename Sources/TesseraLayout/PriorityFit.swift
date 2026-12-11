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

  /// The width the fit test counts for the item and the width it keeps.
  package let width: Int
  /// The drop order: a lower priority drops first.
  package let priority: Int
  /// The tie-break between equal priorities: the larger rank drops first.
  package let rank: Int
  /// The item's share of the width left over; zero for an item that does not grow.
  package let growth: Int
  package let role: Role

  package init(
    width: Int,
    priority: Int = 0,
    rank: Int,
    growth: Int = 0,
    role: Role = .content
  ) {
    precondition(width >= 0, "A priority fit width must be nonnegative.")
    precondition(growth >= 0, "A priority fit growth must be nonnegative.")
    self.width = width
    self.priority = priority
    self.rank = rank
    self.growth = growth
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
/// While the kept items and the spacing between them exceed the available width, the
/// content item with the lowest priority is dropped whole; on a tie the one with the
/// larger rank goes first. Dropping stops when the rest fit or one content item is left.
/// That last item keeps its place and gives up the overflow, down to zero. The width
/// left over is shared among the kept items that grow, by their growth, and a cell that
/// does not divide evenly goes to the earliest of them. With no available width nothing
/// is dropped and nothing grows.
package enum PriorityFit {
  package static func resolve(
    _ items: [PriorityFitItem],
    spacing: Int,
    available: Int?
  ) -> PriorityFitResolution {
    precondition(spacing >= 0, "A priority fit spacing must be nonnegative.")
    var kept = Array(repeating: true, count: items.count)
    var contentCount = items.count { $0.role == .content }
    var total = keptTotal(items, kept: kept, spacing: spacing, contentCount: contentCount)
    var widths: [Int?] = items.map(\.width)

    guard let available else {
      return PriorityFitResolution(widths: widths, total: total)
    }

    while total > available, contentCount > 1,
      let drop = items.indices
        .filter({ kept[$0] && items[$0].role == .content })
        .min(by: { lhs, rhs in
          (items[lhs].priority, -items[lhs].rank, -lhs)
            < (items[rhs].priority, -items[rhs].rank, -rhs)
        })
    {
      kept[drop] = false
      widths[drop] = nil
      contentCount -= 1
      total = keptTotal(items, kept: kept, spacing: spacing, contentCount: contentCount)
    }

    if total > available {
      if let last = items.indices.first(where: { kept[$0] && items[$0].role == .content })
      {
        let width = max(items[last].width - (total - available), 0)
        total -= items[last].width - width
        widths[last] = width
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
      widths[index] = items[index].width + share
      remainder -= share
    }
    for index in growing.prefix(remainder) {
      widths[index] = widths[index].map { $0 + 1 }
    }
    return PriorityFitResolution(widths: widths, total: available)
  }

  private static func keptTotal(
    _ items: [PriorityFitItem],
    kept: [Bool],
    spacing: Int,
    contentCount: Int
  ) -> Int {
    let widths = items.indices.lazy.filter { kept[$0] }.map { items[$0].width }
    return _saturatingAdd(
      _saturatingSum(widths),
      _saturatingMultiply(spacing, max(contentCount - 1, 0))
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
/// weight. The row reads no other ``FlexConstraint``.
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
    environmentOverrides: [String],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment._stackAxis = .horizontal
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides + ["stackAxis"],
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
          column = _saturatingAdd(column, spacing)
        }
        placedContent = true
      }
      subview.place(
        at: TerminalPosition(column: column, row: bounds.origin.row),
        proposal: ProposedSize(width: width, height: proposal.height)
      )
      column = _saturatingAdd(column, width)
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
      items.append(
        PriorityFitItem(
          width: width, priority: subview.priority, rank: rank, growth: growth)
      )
    }
    return PriorityFit.resolve(items, spacing: spacing, available: proposal.width)
  }
}
