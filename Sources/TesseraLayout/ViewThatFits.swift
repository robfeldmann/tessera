import TesseraCore
import TesseraTerminalCore

/// Shows the first of its children whose ideal size fits the proposal on the tested
/// axes, or the last when none fits.
///
/// The children are candidate arrangements of the same content, in order of preference.
/// Each candidate is asked for its ideal size on the tested axes, with the proposal
/// passed through on the others; it fits when, on every tested axis, the proposal is nil
/// or at least that ideal extent. The chosen candidate reports its size at the proposal
/// and is placed at the top-leading corner of the bounds; the others get a zero frame and
/// draw nothing. The choice is made again on every layout pass and stored nowhere.
///
/// Candidates are ranked by their order alone: `layoutPriority(_:)` on a candidate
/// is ignored, while on the `ViewThatFits` itself it is read by the enclosing stack as on
/// any child.
public struct ViewThatFits<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let content: Content
  private let layout: _ViewThatFitsLayout

  /// Creates a view that chooses among `content`'s children, testing `axes`.
  public init(in axes: Axis.Set = .all, @ViewBuilder content: () -> Content) {
    self.content = content()
    layout = _ViewThatFitsLayout(axes: axes)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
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

/// The axes a candidate fills count even when it is not chosen, as only measuring tells which is.
private struct _ViewThatFitsLayout: Equatable, Layout {
  let axes: Axis.Set

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let chosen = choice(proposal, subviews: subviews) else {
      return TerminalSize(columns: 0, rows: 0)
    }
    return subviews[chosen].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let chosen = choice(proposal, subviews: subviews) else {
      return
    }
    subviews[chosen].place(at: bounds.origin, proposal: proposal)
  }

  /// The index of the first candidate whose ideal size fits `proposal`, or of the last.
  private func choice(_ proposal: ProposedSize, subviews: Subviews) -> Int? {
    guard let last = subviews.indices.last else {
      return nil
    }
    let tests = ProposedSize(
      width: axes.contains(.horizontal) ? nil : proposal.width,
      height: axes.contains(.vertical) ? nil : proposal.height,
      base: FractionBase(
        width: axes.contains(.horizontal) ? nil : proposal.fractionBase.width,
        height: axes.contains(.vertical) ? nil : proposal.fractionBase.height)
    )
    for index in subviews.indices.dropLast() {
      let ideal = subviews[index].sizeThatFits(tests)
      if fits(ideal.columns, in: proposal.width, tested: axes.contains(.horizontal)),
        fits(ideal.rows, in: proposal.height, tested: axes.contains(.vertical))
      {
        return index
      }
    }
    return last
  }

  private func fits(_ extent: Int, in proposed: Int?, tested: Bool) -> Bool {
    guard tested, let proposed else {
      return true
    }
    return extent <= proposed
  }
}
