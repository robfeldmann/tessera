import TesseraCore
import TesseraTerminalCore

extension View {
  /// Shows `content` on the last rows of this view, or on its first, and leaves this view the
  /// rows between.
  ///
  /// The inset is as tall as it needs and as wide as the whole view. This view gets the rows
  /// that are left and ends where the inset begins: nothing scrolls under it. An inset with
  /// more rows than the view has takes them all.
  ///
  /// Toasts, and windows that open at the top or the bottom edge, stay off an inset that
  /// reaches that edge of the terminal window, wherever they are attached:
  ///
  /// ```swift
  /// BookList()
  ///   .safeAreaInset(edge: .bottom) { MessageField() }
  ///   .toasts(toasts)
  /// ```
  ///
  /// Insets stack: one applied later stands outside those before it. An inset in the middle
  /// of a page, or in a scroll view's moving content, leaves toasts and windows where they
  /// are.
  ///
  /// The whole view is no taller than this view and the inset need. For an inset on the
  /// window's last row, apply it to a view that fills the window's height, as a list or a
  /// scroll view does, or as any view does with `frame(maxHeight: .infinity)`.
  ///
  /// Tab goes through the views in reading order: a top inset, this view, a bottom inset.
  ///
  /// - Parameters:
  ///   - edge: The edge the inset stands on.
  ///   - alignment: Where an inset narrower than the view sits in its width.
  ///   - spacing: The blank rows between this view and the inset, which toasts and windows
  ///     leave blank too. With `nil`, the default, there are none.
  ///   - content: The inset. Several views stand one under another.
  /// - Returns: This view with the inset on `edge`.
  public func safeAreaInset<Inset: View>(
    edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: Spacing? = nil,
    @ViewBuilder content: () -> Inset
  ) -> some View {
    SafeAreaInsetView(
      layout: SafeAreaInsetLayout(edge: edge), alignment: alignment,
      gap: spacing?.cells(along: .vertical) ?? 0, content: self, inset: content())
  }
}

/// A view and its inset. It takes the rows it is offered, so that where it stands in a pane
/// or a window that would scroll content too tall for it, the inset stays at the edge.
///
/// A layout around it reads the values of the view, as if it had no inset.
private struct SafeAreaInsetView<Content: View, Inset: View>: DescribedView,
  _ArrangingView,
  _RowTakingView, _LayoutValueRelay
{
  let layout: SafeAreaInsetLayout
  let alignment: HorizontalAlignment
  let gap: Int
  let content: Content
  let inset: Inset

  /// A `col` of the two, in the order they are read.
  var viewDescription: ViewDescription {
    ViewDescription(role: "col", props: gap == 0 ? [:] : ["spacing": .cells(gap)])
  }

  var body: some View {
    layout {
      SafeAreaInsetParts(
        edge: layout.edge,
        content: SafeAreaInsetContent(content: content),
        inset: SafeAreaInsetRows(
          edge: layout.edge, alignment: alignment, gap: gap, content: inset))
    }
  }

  func _relaysLayoutValue(for key: ObjectIdentifier) -> Bool {
    key != ObjectIdentifier(_FrameFractionsKey.self)
  }
}

/// The view and the inset in reading order, each of which stays the same view when the inset
/// goes to the other edge.
private struct SafeAreaInsetParts<Content: View, Inset: View>: _ViewList {
  typealias Body = Never

  let edge: VerticalEdge
  let content: Content
  let inset: Inset

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    let content = _ViewChild(
      slot: .index(0), view: content, environment: environment,
      environmentOverrides: environmentOverrides)
    var inside = environment
    inside._stackAxis = .vertical
    let inset = _ViewChild(
      slot: .index(1), view: inset, environment: inside,
      environmentOverrides: environmentOverrides + [.named("stackAxis")])
    switch edge {
    case .bottom:
      visit(content)
      visit(inset)
    case .top:
      visit(inset)
      visit(content)
    }
  }
}

/// Gives the inset its rows at the edge, and the view those that are left.
private struct SafeAreaInsetLayout: Equatable, _FillingLayout, _DescriptionWalkLayout {
  let edge: VerticalEdge

  var walkTreatment: _DescriptionWalkTreatment { .passThrough }

  /// The place of the view among the two.
  var _fillingIndex: Int? { edge == .top ? 1 : 0 }

  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes { content }

  /// The size the inset takes of `proposal`: all the rows it is offered at most, and as a
  /// view offered none answers with its least size, those it needs then.
  private func insetSize(_ inset: Subviews.Subview, in proposal: ProposedSize)
    -> TerminalSize
  {
    let size = inset.sizeThatFits(proposal.withoutHeight)
    guard let rows = proposal.height, rows > 0, size.rows > rows else {
      return size
    }
    return TerminalSize(columns: size.columns, rows: rows)
  }

  private func parts(_ subviews: Subviews) -> (
    content: Subviews.Subview, inset: Subviews.Subview
  )? {
    guard subviews.count == 2 else {
      return nil
    }
    return edge == .top ? (subviews[1], subviews[0]) : (subviews[0], subviews[1])
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let (content, inset) = parts(subviews) else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let insetSize = insetSize(inset, in: proposal)
    let size = content.sizeThatFits(proposal.inset(columns: 0, rows: insetSize.rows))
    var rows = size.rows
    if let offered = proposal.height {
      rows = min(rows, max(offered - insetSize.rows, 0))
    }
    return TerminalSize(
      columns: max(size.columns, insetSize.columns), rows: rows + insetSize.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let (content, inset) = parts(subviews) else {
      return
    }
    let proposal = proposal.placed(in: bounds.size)
    let insetRows = min(insetSize(inset, in: proposal).rows, bounds.size.rows)
    let left = bounds.size.rows - insetRows
    let contentBounds = Rect(
      column: bounds.origin.column,
      row: bounds.origin.row + (edge == .top ? insetRows : 0),
      columns: bounds.size.columns, rows: left)
    let insetBounds = Rect(
      column: bounds.origin.column,
      row: bounds.origin.row + (edge == .top ? 0 : left),
      columns: bounds.size.columns, rows: insetRows)
    content.place(
      at: contentBounds.origin, proposal: proposal.inset(columns: 0, rows: insetRows),
      clip: contentBounds)
    inset.place(
      at: insetBounds.origin, proposal: proposal.with(height: insetRows),
      clip: insetBounds)
  }
}

/// The view an inset is on, which the layout around the two reads layout values from.
private struct SafeAreaInsetContent<Content: View>: _LayoutView, _LayoutValueSource,
  _DescriptionWalkable
{
  typealias Body = Never

  let content: Content

  var _descriptionWalkTreatment: _DescriptionWalkTreatment { .passThrough }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  func _sizeThatFits(_ proposal: ProposedSize, subviews: _LayoutSubviewsProxy)
    -> TerminalSize
  {
    _StackedLayout().sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    _StackedLayout().placeSubviews(
      in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }
}

/// The rows an inset takes, its blank ones included, which open layers stay off.
private struct SafeAreaInsetRows<Content: View>: _SafeAreaInsetView, _LayoutView,
  _DescriptionWalkable
{
  typealias Body = Never

  let edge: VerticalEdge
  let alignment: HorizontalAlignment
  let gap: Int
  let content: Content

  var _descriptionWalkTreatment: _DescriptionWalkTreatment { .passThrough }

  func _isInset(on edge: VerticalEdge) -> Bool {
    edge == self.edge
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  /// The size of the inset itself: as tall as it asks for, unless that is more than it is
  /// offered.
  private func contentSize(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = _StackedLayout().sizeThatFits(proposal.withoutHeight, subviews: subviews)
    guard let rows = proposal.height, size.rows > rows else {
      return size
    }
    return _StackedLayout().sizeThatFits(proposal, subviews: subviews)
  }

  /// Offered no height it is measured, and answers with what it needs. Offered one it is
  /// being placed, and takes the whole width.
  func _sizeThatFits(_ proposal: ProposedSize, subviews: _LayoutSubviewsProxy)
    -> TerminalSize
  {
    if let columns = proposal.width, let rows = proposal.height {
      return TerminalSize(columns: columns, rows: rows)
    }
    let size = contentSize(proposal, subviews: Subviews(subviews))
    return TerminalSize(
      columns: size.columns, rows: size.rows == 0 ? 0 : size.rows + gap)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    let subviews = Subviews(subviews)
    let size = contentSize(proposal, subviews: subviews)
    let rows = min(size.rows, bounds.size.rows)
    let slack = max(bounds.size.columns - size.columns, 0)
    let content = Rect(
      column: bounds.origin.column + _alignmentOffset(slack: slack, alignment: alignment),
      row: edge == .top ? bounds.origin.row : bounds.maxRow - rows,
      columns: min(size.columns, bounds.size.columns), rows: rows)
    _StackedLayout().placeSubviews(
      in: content, proposal: proposal.with(height: rows), subviews: subviews)
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return edge == other.edge && alignment == other.alignment && gap == other.gap
  }
}
