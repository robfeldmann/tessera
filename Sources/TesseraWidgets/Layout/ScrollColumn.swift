import Synchronization
import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The children of a ``ScrollView`` from the top down, `gap` rows apart, each offered the width
/// and, in a view that scrolls rows, as tall as it wants to be; a view that scrolls
/// sideways only offers each its own height. A child of no rows takes no gap.
///
/// It notes which child covers which rows, by the child's id, so the scroll view over it
/// keeps its place as children come and go.
struct ScrollColumn<Content: View>: View, _ScrollAnchoring {
  typealias Body = Never

  let content: Content
  let gap: Int
  let scrollPin: ScrollPin?
  let notes: ScrollColumnNotes

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment.kindStackContext = .column
    var overrides = environmentOverrides
    // The layout flattens the slot, which would end the props of the scroll.
    if environment.nodeProps != nil {
      environment.nodeProps = nil
      overrides.removeAll { $0 == EnvironmentValues.nodePropsOverride }
    }
    // A `Divider` or a `Spacer` among them follows the column, not a stack around the
    // scroll.
    environment._stackAxis = .vertical
    overrides.append(.named("stackAxis"))
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: overrides, visit)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    var columns = 0
    var bottom = 0
    var children: [ScrollChild] = []
    children.reserveCapacity(subviews.count)
    for subview in subviews {
      let size = subview.measure(proposal)
      columns = max(columns, size.columns)
      guard size.rows > 0 else {
        continue
      }
      let top = children.isEmpty ? 0 : bottom + gap
      bottom = top + size.rows
      children.append(ScrollChild(id: subview.id, rows: top..<bottom))
    }
    notes.note(children, at: proposal)
    return TerminalSize(columns: columns, rows: bottom)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    let offer = proposal
    let children = notes.children(at: proposal)
    var next = 0
    for subview in subviews {
      // A child of no rows is noted nowhere, and stands where the next one does.
      let row =
        next < children.count
        ? children[next].rows.lowerBound : children.last?.rows.upperBound ?? 0
      subview.place(
        TerminalPosition(column: bounds.origin.column, row: bounds.origin.row + row),
        offer)
      if next < children.count, children[next].id == subview.id {
        next += 1
      }
    }
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return gap == other.gap && scrollPin == other.scrollPin && notes === other.notes
  }

  func _scrollChildren(at proposal: ProposedSize) -> [ScrollChild] {
    notes.children(at: proposal)
  }
}

/// The children a ``ScrollColumn`` noted at each proposal it was measured at, which outlive
/// the value that measured them as the graph's own measurements do.
package final class ScrollColumnNotes: Equatable, Sendable {
  private typealias Entry = (proposal: ProposedSize, children: [ScrollChild])

  /// More proposals than a node keeps measurements of, so a kept measurement has its note.
  private static let capacity = 128

  /// The entries, the one used last at the end.
  private let entries = Mutex<[Entry]>([])

  package static func == (lhs: ScrollColumnNotes, rhs: ScrollColumnNotes) -> Bool {
    lhs === rhs
  }

  /// Keeps `children` as those measured at `proposal`, sharing the storage of the entry
  /// used last when it holds the same.
  func note(_ children: [ScrollChild], at proposal: ProposedSize) {
    entries.withLock { entries in
      let last = entries.last?.children
      let kept = last == children ? last ?? children : children
      if let index = entries.lastIndex(where: { $0.proposal == proposal }) {
        entries.remove(at: index)
      } else if entries.count == Self.capacity {
        entries.removeFirst()
      }
      entries.append((proposal, kept))
    }
  }

  func children(at proposal: ProposedSize) -> [ScrollChild] {
    entries.withLock { entries in
      guard let index = entries.lastIndex(where: { $0.proposal == proposal }) else {
        return []
      }
      if index != entries.count - 1 {
        entries.append(entries.remove(at: index))
      }
      return entries[entries.count - 1].children
    }
  }
}
