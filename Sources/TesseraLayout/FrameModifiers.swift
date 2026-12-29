import TesseraCore
import TesseraTerminalCore

private struct _FrameLayout: Equatable, _SubviewModifierLayout {
  let width: Int?
  let height: Int?
  let minWidth: Int?
  let maxWidth: Int?
  let minHeight: Int?
  let maxHeight: Int?
  let alignment: Alignment

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let child = subviews.first else {
      return TerminalSize(columns: width ?? minWidth ?? 0, rows: height ?? minHeight ?? 0)
    }
    let childProposal = ProposedSize(
      width: proposedAxis(parent: proposal.width, fixed: width, maximum: maxWidth),
      height: proposedAxis(parent: proposal.height, fixed: height, maximum: maxHeight),
      givenHeight: givenHeight(within: proposal),
      base: base(within: proposal)
    )
    let childSize = child.sizeThatFits(childProposal)
    return TerminalSize(
      columns: resolvedAxis(
        child: childSize.columns, fixed: width, minimum: minWidth, maximum: maxWidth),
      rows: resolvedAxis(
        child: childSize.rows, fixed: height, minimum: minHeight, maximum: maxHeight)
    )
  }

  func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) {
    guard let child = subviews.first else {
      return
    }
    let childProposal = ProposedSize(
      width: proposedAxis(parent: bounds.size.columns, fixed: width, maximum: maxWidth),
      height: proposedAxis(parent: bounds.size.rows, fixed: height, maximum: maxHeight),
      givenHeight: givenHeight(within: proposal),
      base: base(within: proposal)
    )
    let childSize = child.sizeThatFits(childProposal)
    let horizontal = _alignmentOffset(
      slack: max(bounds.size.columns - childSize.columns, 0),
      alignment: alignment.horizontal
    )
    let vertical = _alignmentOffset(
      slack: max(bounds.size.rows - childSize.rows, 0),
      alignment: alignment.vertical
    )
    child.place(
      at: TerminalPosition(
        column: bounds.origin.column + horizontal,
        row: bounds.origin.row + vertical
      ),
      proposal: childProposal
    )
  }

  /// What a fraction in the frame is of: the frame's length, or the one around it held to
  /// the greatest.
  private func base(within proposal: ProposedSize) -> FractionBase {
    let base = proposal.fractionBase
    return FractionBase(
      width: proposedAxis(parent: base.width, fixed: width, maximum: maxWidth),
      height: proposedAxis(parent: base.height, fixed: height, maximum: maxHeight))
  }

  /// The rows the frame gives the view to fill: its height, or else the greater of its least
  /// height and what it is given itself, at most its greatest height.
  private func givenHeight(within proposal: ProposedSize) -> GivenHeight? {
    if let height {
      return GivenHeight(rows: height, by: .frame)
    }
    return GivenHeight.least(minHeight, within: proposal.givenHeight)?
      .capped(to: maxHeight)
  }

  private func proposedAxis(parent: Int?, fixed: Int?, maximum: Int?) -> Int? {
    if let fixed {
      return fixed
    }
    // The greatest length there is limits nothing, so a view offered no length still is.
    guard let maximum, maximum < .max else {
      return parent
    }
    return min(parent ?? maximum, maximum)
  }

  private func resolvedAxis(
    child: Int,
    fixed: Int?,
    minimum: Int?,
    maximum: Int?
  ) -> Int {
    if let fixed {
      return fixed
    }
    return min(max(child, minimum ?? child), maximum ?? Int.max)
  }
}

private struct _PaddingLayout: Equatable, _SubviewModifierLayout {
  let insets: EdgeInsets

  private var insetSize: TerminalSize {
    TerminalSize(
      columns: insets.leading + insets.trailing,
      rows: insets.top + insets.bottom
    )
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let child = subviews.first else {
      return insetSize
    }
    let size = child.sizeThatFits(
      proposal.inset(columns: insetSize.columns, rows: insetSize.rows))
    return TerminalSize(
      columns: size.columns + insetSize.columns,
      rows: size.rows + insetSize.rows
    )
  }

  func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) {
    guard let child = subviews.first else {
      return
    }
    child.place(
      at: TerminalPosition(
        column: bounds.origin.column + insets.leading,
        row: bounds.origin.row + insets.top
      ),
      proposal: proposal.placed(in: bounds.size)
        .inset(columns: insetSize.columns, rows: insetSize.rows)
    )
  }
}

extension View {
  /// Places this view in a frame with optional fixed axes.
  public func frame(
    width: Int? = nil,
    height: Int? = nil,
    alignment: Alignment = .topLeading
  ) -> some View {
    _validateExtent(width, name: "width")
    _validateExtent(height, name: "height")
    return _FrameLayout(
      width: width,
      height: height,
      minWidth: nil,
      maxWidth: nil,
      minHeight: nil,
      maxHeight: nil,
      alignment: alignment
    ) {
      self
    }
  }

  /// Places this view in a frame that clamps its measured axes to supplied bounds.
  public func frame(
    minWidth: Int? = nil,
    maxWidth: Int? = nil,
    minHeight: Int? = nil,
    maxHeight: Int? = nil,
    alignment: Alignment = .topLeading
  ) -> some View {
    _validateBounds(minimum: minWidth, maximum: maxWidth, axis: "width")
    _validateBounds(minimum: minHeight, maximum: maxHeight, axis: "height")
    return _FrameLayout(
      width: nil,
      height: nil,
      minWidth: minWidth,
      maxWidth: maxWidth,
      minHeight: minHeight,
      maxHeight: maxHeight,
      alignment: alignment
    ) {
      self
    }
  }

  /// Reserves explicit nonnegative cells around this view.
  public func padding(_ insets: EdgeInsets) -> some View {
    _PaddingLayout(insets: insets) {
      self
    }
  }

  /// Reserves the same nonnegative cell count on every edge.
  public func padding(_ all: Int = 1) -> some View {
    padding(EdgeInsets(all))
  }
}

private func _validateExtent(_ extent: Int?, name: String) {
  if let extent {
    precondition(extent >= 0, "Frame \(name) must be nonnegative.")
  }
}

private func _validateBounds(minimum: Int?, maximum: Int?, axis: String) {
  _validateExtent(minimum, name: "minimum \(axis)")
  _validateExtent(maximum, name: "maximum \(axis)")
  if let minimum, let maximum {
    precondition(minimum <= maximum, "Frame minimum \(axis) must not exceed its maximum.")
  }
}

/// A layout the description walk treats as something other than a cells node.
package protocol _DescriptionWalkLayout {
  var walkTreatment: _DescriptionWalkTreatment { get }

  func describeLayout(into layout: inout DescribedLayout)
}

extension _DescriptionWalkLayout {
  package func describeLayout(into layout: inout DescribedLayout) {}
}

extension _FrameLayout: _DescriptionWalkLayout {
  /// A frame that fixes an axis keeps a cells node it holds at that size; any other frame is
  /// dropped, since the described surface owns size.
  var walkTreatment: _DescriptionWalkTreatment {
    width == nil && height == nil ? .passThrough : .passThroughKeepingCells
  }

  /// A fixed width or height is the size the frame gives what it holds.
  func describeLayout(into layout: inout DescribedLayout) {
    layout.width = layout.width ?? width
    layout.height = layout.height ?? height
  }
}

extension _PaddingLayout: _DescriptionWalkLayout {
  /// Padding is dropped: the described surface owns spacing.
  var walkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }
}

extension _LayoutContainer: _DescriptionWalkable {
  /// `frame` and `padding` are passed through; any other layout, an app's own included, is
  /// drawn as cells.
  package var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    (layout as? any _DescriptionWalkLayout)?.walkTreatment ?? .cells
  }

  package func _describeLayout(into layout: inout DescribedLayout) {
    (self.layout as? any _DescriptionWalkLayout)?.describeLayout(into: &layout)
  }
}
