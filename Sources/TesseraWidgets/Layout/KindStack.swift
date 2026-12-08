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
/// - `justification` `.end` packs a row's children against its end, and `.between` puts
///   the free space between them, the first at the start and the last at the end. `nil`
///   packs them at the start. A justified row fills the width it is offered, so there is
///   free space to share. A column's justification takes effect only once something gives
///   it a height, as in the reference, and no prop does yet, so a justified column takes
///   its content's height and draws as a plain one.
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

  /// How a justified row shares out free space, `nil` when it packs at the start and for a
  /// column, which takes only its content's height.
  private var distribution: _SpreadLayout.Distribution? {
    guard axis == .horizontal else {
      return nil
    }
    return switch justification {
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

/// Lays children out in a row with the free space shared out between them, the first at
/// the start and the last at the end, or all of it before the first child. A stack's
/// flexible space cannot sit between children the node tree must keep as the kind's own.
///
/// It fills the width it is proposed, so there is free space to share, and reports at
/// least its children's compressed width, as `HStack` does. Children that do not fit
/// compress as a `Flex` line does, and none grows past its ideal size. With `between`, a
/// single child is at the start.
private struct _SpreadLayout: Equatable, Layout {
  /// Where the free space goes.
  enum Distribution: Equatable {
    /// Between the children.
    case between
    /// Before the first child.
    case end
  }

  let gap: Int
  let alignment: FlexAlignment
  let distribution: Distribution

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard subviews.isEmpty == false else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let result = resolve(proposal, subviews: subviews)
    var rows = 0
    for (index, subview) in subviews.enumerated() {
      let size = subview.sizeThatFits(
        ProposedSize(width: result.allocations[index], height: proposal.height))
      rows = max(rows, size.rows)
    }
    return TerminalSize(
      columns: proposal.width.map { max($0, result.total) } ?? result.total,
      rows: rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard subviews.isEmpty == false else {
      return
    }
    let result = resolve(proposal, subviews: subviews)
    let freeSpace = max(bounds.size.columns - result.total, 0)
    let betweenCount = subviews.count - 1
    var consumed = 0
    for (index, subview) in subviews.enumerated() {
      let allocation = result.allocations[index]
      let childProposal = ProposedSize(width: allocation, height: proposal.height)
      let measured = subview.sizeThatFits(childProposal).rows
      let extra =
        switch distribution {
        case .between: betweenCount > 0 ? freeSpace * index / betweenCount : 0
        case .end: freeSpace
        }
      let column = bounds.origin.column + consumed + gap * index + extra
      let row = bounds.origin.row + offset(slack: max(bounds.size.rows - measured, 0))
      subview.place(
        at: TerminalPosition(column: column, row: row),
        proposal: childProposal,
        clip: Rect(
          origin: TerminalPosition(column: column, row: bounds.origin.row),
          size: TerminalSize(columns: allocation, rows: bounds.size.rows)
        )
      )
      consumed += allocation
    }
  }

  /// The columns each child takes, and the width they and their gaps take together.
  private func resolve(
    _ proposal: ProposedSize,
    subviews: Subviews
  ) -> (allocations: [Int], total: Int) {
    let items = subviews.map { subview in
      let ideal = subview.sizeThatFits(ProposedSize(width: nil, height: proposal.height))
        .columns
      let minimum = subview.sizeThatFits(ProposedSize(width: 0, height: proposal.height))
        .columns
      return _FlexResolverItem.range(
        minimum: min(minimum, ideal),
        ideal: ideal,
        maximum: ideal,
        priority: subview.priority
      )
    }
    let gaps = gap * max(subviews.count - 1, 0)
    let resolution = _FlexResolver.resolve(
      available: proposal.width.map { max($0 - gaps, 0) },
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
}

/// Lays out a wrapping `Flex` at the width it is offered and the height of all its lines,
/// and reports at most the height it is offered, so the lines that do not fit are cut at
/// its edge. It stands in for a defect in `Flex`'s wrap measurement: a wrapping `Flex`
/// reports every line whatever height it is offered, more than it was offered, where a
/// stack compresses its children to the height. Its least height is its lines' when
/// offered zero rows, each line as short as its children can be, so a column short of
/// space squeezes it no sooner than it would a stack of those lines.
private struct _Contained: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let subview = subviews.first else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let width = proposal.width
    let size = subview.sizeThatFits(ProposedSize(width: width, height: nil))
    guard let height = proposal.height, size.rows > height else {
      return size
    }
    let least = subview.sizeThatFits(ProposedSize(width: width, height: 0)).rows
    return TerminalSize(columns: size.columns, rows: max(height, least))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: proposal.width, height: nil)
    )
  }
}
