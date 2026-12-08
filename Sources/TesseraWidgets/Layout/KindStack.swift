import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The layout `Row` and `Col` share: `content` along `axis`, laid out through
/// `HStack`/`VStack`, or `Flex` when it wraps.
///
/// - The gap between children is `spacing`'s cells along the axis, none when `nil`. A
///   wrapped line's gap is `spacing`'s cells across it.
/// - `alignment` places a child across the axis. A row's `nil` is the center, a column's
///   the leading edge. A terminal has no baseline below the first line of text and the
///   stacks cannot stretch a child, so `baseline` and `stretch` take the start.
/// - `justification` `.end` packs the children against the end of the axis, and
///   `.between` puts the free space between them, the first at the start and the last at
///   the end. `nil` packs them at the start.
/// - `wraps` flows a row's children onto more lines, each as long as the space allows. A
///   wrapping row packs each line at its start whatever its justification, as `Flex` has
///   no free space to share out. A column ignores `wraps`: the reference styles it on
///   rows only.
///
/// A kind's `Slot` goes in `content`, so the children the node tree describes are the
/// kind's own, whichever of these lays them out.
package struct KindStack<Content: View>: View {
  private let axis: Axis
  private let alignment: Alignment?
  private let justification: Justification?
  private let spacing: Spacing?
  private let wraps: Bool
  private let content: Content

  package var body: some View {
    if wraps && axis == .horizontal {
      _Contained {
        Flex(
          axis,
          spacing: gap(along: axis),
          alignment: crossAlignment,
          wrap: .wrap(lineSpacing: gap(along: crossAxis))
        ) {
          content
        }
      }
    } else if let distribution {
      _SpreadLayout(
        axis: axis,
        gap: gap(along: axis),
        alignment: crossAlignment,
        distribution: distribution
      ) {
        content
      }
    } else {
      stack(spacing: gap(along: axis)) {
        content
      }
    }
  }

  /// How a justified stack shares out free space, `nil` when it packs at the start.
  private var distribution: _SpreadLayout.Distribution? {
    switch justification {
    case .between: .between
    case .end: .end
    case nil: nil
    }
  }

  private var crossAxis: Axis {
    axis == .horizontal ? .vertical : .horizontal
  }

  /// Where a child sits across the axis.
  private var crossAlignment: FlexAlignment {
    switch alignment {
    case .center: .center
    case .end: .end
    case .baseline, .start, .stretch: .start
    case nil: axis == .horizontal ? .center : .start
    }
  }

  private var verticalAlignment: VerticalAlignment {
    switch crossAlignment {
    case .center: .center
    case .end: .bottom
    case .start: .top
    }
  }

  private var horizontalAlignment: HorizontalAlignment {
    switch crossAlignment {
    case .center: .center
    case .end: .trailing
    case .start: .leading
    }
  }

  /// A stack along `axis` of `content`, `alignment` across it.
  package init(
    _ axis: Axis,
    spacing: Spacing?,
    alignment: Alignment?,
    justification: Justification?,
    wraps: Bool,
    content: Content
  ) {
    self.axis = axis
    self.spacing = spacing
    self.alignment = alignment
    self.justification = justification
    self.wraps = wraps
    self.content = content
  }

  private func gap(along axis: Axis) -> Int {
    (spacing ?? Spacing.none).cells(along: axis)
  }

  @ViewBuilder
  private func stack<Children: View>(
    spacing: Int,
    @ViewBuilder content: () -> Children
  ) -> some View {
    switch axis {
    case .horizontal:
      HStack(alignment: verticalAlignment, spacing: spacing, content: content)
    case .vertical:
      VStack(alignment: horizontalAlignment, spacing: spacing, content: content)
    }
  }
}

/// Lays children out along an axis with the free space shared out between them, the
/// first at the start and the last at the end, or all of it before the first child. A
/// stack's flexible space cannot sit between children the node tree must keep as the
/// kind's own.
///
/// It fills the length it is proposed, so there is free space to share, and never
/// reports more than it is offered; a column that is justified therefore takes all the
/// height it is offered, as a stack that contains a `Spacer` does. Children that do not
/// fit compress as a `Flex` line does, and none grows past its ideal size. With
/// `between`, a single child is at the start.
private struct _SpreadLayout: Equatable, Layout {
  /// Where the free space goes.
  enum Distribution: Equatable {
    /// Between the children.
    case between
    /// Before the first child.
    case end
  }

  let axis: Axis
  let gap: Int
  let alignment: FlexAlignment
  let distribution: Distribution

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let result = resolve(proposal, subviews: subviews)
    var cross = 0
    for (index, subview) in subviews.enumerated() {
      let size = subview.sizeThatFits(
        proposed(main: result.allocations[index], cross: crossLength(of: proposal)))
      cross = max(cross, crossLength(of: size))
    }
    let main = proposal.mainLength(axis) ?? result.total
    return size(
      main: subviews.isEmpty ? 0 : main,
      cross: crossLength(of: proposal).map { min(cross, $0) } ?? cross
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.isEmpty == false else {
      return
    }
    let result = resolve(proposal, subviews: subviews)
    let crossBounds = crossLength(of: bounds.size)
    let freeSpace =
      max(mainLength(of: bounds.size) - result.total, 0)
    let betweenCount = subviews.count - 1
    var consumed = 0
    for (index, subview) in subviews.enumerated() {
      let allocation = result.allocations[index]
      let crossProposal = crossLength(of: proposal)
      let measured = crossLength(
        of: subview.sizeThatFits(proposed(main: allocation, cross: crossProposal)))
      let extra =
        switch distribution {
        case .between: betweenCount > 0 ? freeSpace * index / betweenCount : 0
        case .end: freeSpace
        }
      let main = mainOffset(of: bounds.origin) + consumed + gap * index + extra
      let slack = max(crossBounds - measured, 0)
      let cross = crossOffset(of: bounds.origin) + offset(slack: slack)
      subview.place(
        at: position(main: main, cross: cross),
        proposal: proposed(main: allocation, cross: crossProposal),
        clip: Rect(
          origin: position(
            main: main, cross: crossOffset(of: bounds.origin)),
          size: size(main: allocation, cross: crossBounds)
        )
      )
      consumed += allocation
    }
  }

  /// The cells each child takes, and the length they and their gaps take together.
  private func resolve(
    _ proposal: ProposedSize,
    subviews: Subviews
  ) -> (allocations: [Int], total: Int) {
    let crossProposal = crossLength(of: proposal)
    let items = subviews.map { subview in
      let ideal = mainLength(
        of: subview.sizeThatFits(proposed(main: nil, cross: crossProposal)))
      let minimum = mainLength(
        of: subview.sizeThatFits(proposed(main: 0, cross: crossProposal)))
      return _FlexResolverItem.range(
        minimum: min(minimum, ideal),
        ideal: ideal,
        maximum: ideal,
        priority: subview.priority
      )
    }
    let gaps = gap * max(subviews.count - 1, 0)
    let resolution = _FlexResolver.resolve(
      available: proposal.mainLength(axis).map { max($0 - gaps, 0) },
      spacing: gap,
      items: items
    )
    return (resolution.allocations, resolution.total)
  }

  private func offset(slack: Int) -> Int {
    switch alignment {
    case .center: slack / 2
    case .end: slack
    case .start: 0
    }
  }

  private func mainLength(of size: TerminalSize) -> Int {
    axis == .horizontal ? size.columns : size.rows
  }

  private func crossLength(of size: TerminalSize) -> Int {
    axis == .horizontal ? size.rows : size.columns
  }

  private func crossLength(of proposal: ProposedSize) -> Int? {
    axis == .horizontal ? proposal.height : proposal.width
  }

  private func mainOffset(of origin: TerminalPosition) -> Int {
    axis == .horizontal ? origin.column : origin.row
  }

  private func crossOffset(of origin: TerminalPosition) -> Int {
    axis == .horizontal ? origin.row : origin.column
  }

  private func proposed(main: Int?, cross: Int?) -> ProposedSize {
    axis == .horizontal
      ? ProposedSize(width: main, height: cross)
      : ProposedSize(width: cross, height: main)
  }

  private func position(main: Int, cross: Int) -> TerminalPosition {
    axis == .horizontal
      ? TerminalPosition(column: main, row: cross)
      : TerminalPosition(column: cross, row: main)
  }

  private func size(main: Int, cross: Int) -> TerminalSize {
    axis == .horizontal
      ? TerminalSize(columns: main, rows: cross)
      : TerminalSize(columns: cross, rows: main)
  }
}

extension ProposedSize {
  fileprivate func mainLength(_ axis: Axis) -> Int? {
    axis == .horizontal ? width : height
  }
}

/// Reports at most the size it is offered and clips its one child to it. A wrapping `Flex`
/// measures all its lines whatever height it is offered, so the child is placed at its
/// own height and the lines that do not fit are cut at the edge.
private struct _Contained: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let subview = subviews.first else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let size = subview.sizeThatFits(proposal)
    return TerminalSize(
      columns: proposal.width.map { min(size.columns, $0) } ?? size.columns,
      rows: proposal.height.map { min(size.rows, $0) } ?? size.rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: nil),
      clip: bounds
    )
  }
}
