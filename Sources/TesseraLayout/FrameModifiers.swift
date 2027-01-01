import TesseraCore
import TesseraTerminalCore

/// The greatest width or height of a view's `frame`: a count of cells, or
/// ``infinity`` for all the space the frame is offered.
///
/// Write a count as a number, as in `.frame(maxWidth: .infinity, maxHeight: 3)`.
public struct FrameLimit: ExpressibleByIntegerLiteral, Hashable, Sendable {
  /// All the space the frame is offered, and the view's own size where it is offered none,
  /// as a height in a scroll view is.
  public static let infinity = Self(limit: nil)

  /// The count of cells, `nil` for ``infinity``.
  fileprivate let cells: Int?

  /// At most `cells` columns or rows.
  public init(_ cells: Int) {
    self.init(limit: cells)
  }

  public init(integerLiteral cells: Int) {
    self.init(limit: cells)
  }

  private init(limit: Int?) {
    cells = limit
  }
}

/// The `minWidth` in cells of a frame, for the strip that cuts what it holds down to it.
package enum _FrameLeastWidthKey: LayoutValueKey {
  package static let defaultValue: Int? = nil
}

/// A layout with a least width in cells, which its container tells the layout around it.
package protocol _LeastWidthLayout: Layout {
  var minWidth: Int? { get }
}

extension _LayoutContainer: _LayoutValueProvider where Algorithm: _LeastWidthLayout {
  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(_FrameLeastWidthKey.self) ? layout.minWidth : nil
  }

  package func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.layout.minWidth == layout.minWidth
  }
}

private struct _FrameLayout: Equatable, _SubviewModifierLayout, _FillingLayout,
  _LeastWidthLayout
{
  let width: Int?
  let height: Int?
  let minWidth: Int?
  let maxWidth: Int?
  let minHeight: Int?
  let maxHeight: Int?
  /// Whether the frame is as wide as it is offered.
  var fillsWidth = false
  /// Whether the frame is as tall as it is offered.
  var fillsHeight = false
  let alignment: Alignment

  var _inOneLine: Self {
    Self(
      width: width, height: nil, minWidth: minWidth, maxWidth: maxWidth, minHeight: nil,
      maxHeight: nil, fillsWidth: fillsWidth, alignment: alignment)
  }

  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    var axes = content
    if fillsWidth {
      axes.insert(.width)
    } else if width != nil {
      axes.remove(.width)
    }
    if fillsHeight {
      axes.insert(.height)
    } else if height != nil {
      axes.remove(.height)
    }
    return axes
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let child = subviews.first else {
      return filled(
        TerminalSize(columns: width ?? minWidth ?? 0, rows: height ?? minHeight ?? 0),
        proposal)
    }
    let childProposal = ProposedSize(
      width: proposedAxis(parent: proposal.width, fixed: width, maximum: maxWidth),
      height: proposedAxis(parent: proposal.height, fixed: height, maximum: maxHeight),
      givenHeight: givenHeight(within: proposal, offered: proposal.height),
      base: base(within: proposal)
    )
    let childSize = child.sizeThatFits(childProposal)
    return filled(
      TerminalSize(
        columns: resolvedAxis(
          child: childSize.columns, fixed: width, minimum: minWidth, maximum: maxWidth),
        rows: resolvedAxis(
          child: childSize.rows, fixed: height, minimum: minHeight, maximum: maxHeight)
      ), proposal)
  }

  /// `size` with each axis the frame fills as long as `proposal` offers.
  ///
  /// A frame is never narrower than its view, but takes a height as it is offered, so a
  /// column short of rows makes the frame shorter. It keeps its least height, and one row of a
  /// view that cannot go without.
  private func filled(_ size: TerminalSize, _ proposal: ProposedSize) -> TerminalSize {
    var columns = size.columns
    var rows = size.rows
    if fillsWidth, let offered = proposal.width {
      columns = max(columns, offered)
    }
    if fillsHeight, let offered = proposal.height {
      rows = max(offered, minHeight ?? 0, min(rows, 1))
    }
    return TerminalSize(columns: columns, rows: rows)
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
      givenHeight: givenHeight(within: proposal, offered: bounds.size.rows),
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

  /// The rows the frame gives the view to fill: its height, the one it is
  /// `offered` where it fills that, or else the greater of its least height and what it is
  /// given itself, at most its greatest height.
  private func givenHeight(within proposal: ProposedSize, offered: Int?) -> GivenHeight? {
    if let height {
      return GivenHeight(rows: height, by: .frame)
    }
    if fillsHeight, let offered {
      return GivenHeight(rows: max(offered, minHeight ?? 0), by: .frame)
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

  var _inOneLine: Self {
    Self(
      insets: EdgeInsets(
        top: 0, leading: insets.leading, bottom: 0, trailing: insets.trailing))
  }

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

  /// Places this view in a frame that takes all the space it is offered along each axis whose
  /// maximum is ``FrameLimit/infinity``, with the view at `alignment` inside.
  ///
  /// Offered no height, as in a scroll view, the frame is as tall as the view, or as the
  /// tallest view of the row it is in. Views that fill a row this way share it equally, and so
  /// do those that fill a column, except that one that needs more rows than its share takes
  /// them while there are any. A view with a size of its own keeps it. In a column short of
  /// rows, the frame gets shorter than the view, down to one row.
  ///
  /// Write `border()` after the frame to draw it around all the space:
  /// `.frame(maxWidth: .infinity, maxHeight: .infinity).border()`.
  ///
  /// A maximum in cells only limits the view. Beside one that is infinite, a count held in a
  /// variable is written `FrameLimit(count)`.
  @_disfavoredOverload
  public func frame(
    minWidth: Int? = nil,
    maxWidth: FrameLimit? = nil,
    minHeight: Int? = nil,
    maxHeight: FrameLimit? = nil,
    alignment: Alignment = .topLeading
  ) -> some View {
    _validateBounds(minimum: minWidth, maximum: maxWidth?.cells, axis: "width")
    _validateBounds(minimum: minHeight, maximum: maxHeight?.cells, axis: "height")
    return _FrameLayout(
      width: nil,
      height: nil,
      minWidth: minWidth,
      maxWidth: maxWidth?.cells,
      minHeight: minHeight,
      maxHeight: maxHeight?.cells,
      fillsWidth: maxWidth == .infinity,
      fillsHeight: maxHeight == .infinity,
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
