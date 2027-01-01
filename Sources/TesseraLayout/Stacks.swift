import TesseraCore
import TesseraTerminalCore

extension CrossAlignment {
  fileprivate init(_ alignment: HorizontalAlignment) {
    switch alignment {
    case .leading: self = .start
    case .center: self = .center
    case .trailing: self = .end
    }
  }

  fileprivate init(_ alignment: VerticalAlignment) {
    switch alignment {
    case .top: self = .start
    case .center: self = .center
    case .bottom: self = .end
    }
  }
}

/// What is `nil` is not described, so a host draws it its own way.
extension StackOptions {
  package init(_ alignment: VerticalAlignment?, spacing: Int?) {
    self.init(
      alignment: alignment.map { CrossAlignment($0) } ?? .center,
      name: alignment.map { String(describing: $0) }, spacing: spacing)
  }

  package init(_ alignment: HorizontalAlignment?, spacing: Int?) {
    self.init(
      alignment: alignment.map { CrossAlignment($0) } ?? .start,
      name: alignment.map { String(describing: $0) }, spacing: spacing)
  }

  private init(alignment: CrossAlignment, name: String?, spacing: Int?) {
    var props: [String: DescriptionValue] = [:]
    props["alignment"] = name.map { .name($0) }
    props["spacing"] = spacing.map { .cells($0) }
    self.init(alignment: alignment, gap: spacing ?? 0, props: props)
  }
}

/// Arranges children from leading to trailing in source order.
public struct HStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  /// How a row that has to stack its children places them: against its trailing edge.
  private static var stacked: StackLayout {
    StackLayout(axis: .vertical, gap: 0, alignment: .end)
  }

  package let content: Content
  /// How the stack lays its children out, and what it is described with.
  package var options: StackOptions

  private var layout: StackLayout {
    options.layout(along: .horizontal)
  }

  /// Creates a row of views with no columns between them.
  ///
  /// - Parameters:
  ///   - alignment: Where a child shorter than the row sits in it. With `nil`, the default,
  ///     it is centered.
  ///   - content: The children, from leading to trailing.
  public init(
    alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(options: StackOptions(alignment, spacing: nil), content: content())
  }

  /// Creates a row of views `spacing` columns apart.
  ///
  /// - Parameters:
  ///   - alignment: Where a child shorter than the row sits in it. With `nil`, the default,
  ///     it is centered.
  ///   - spacing: The columns between neighboring children, which must not be negative.
  ///   - content: The children, from leading to trailing.
  public init(
    alignment: VerticalAlignment? = nil, spacing: Int, @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "HStack spacing must be nonnegative.")
    self.init(options: StackOptions(alignment, spacing: spacing), content: content())
  }

  package init(options: StackOptions, content: Content) {
    self.options = options
    self.content = content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    if environment.stacksRows {
      environment._stackAxis = .vertical
    } else {
      environment._stackAxis = .horizontal
      environment._stackGivesHeight = options.stretches
    }
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides + [.named("stackAxis")],
      keepingSlot: true,
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    layout(in: subviews.environment)
      .sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    layout(in: subviews.environment)
      .placeSubviews(in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout
  }

  private func layout(in environment: EnvironmentValues) -> StackLayout {
    environment.stacksRows ? Self.stacked : layout
  }
}

/// Arranges children from top to bottom in source order.
///
/// A stack is as wide as its widest child, and `alignment` lines the others up with it. To
/// center the whole stack in a wider parent, stand it between two spacers:
///
/// ```swift
/// HStack {
///   Spacer()
///   VStack(alignment: .center) {
///     Text("Nothing here yet")
///     Text("Press n to begin")
///   }
///   Spacer()
/// }
/// ```
public struct VStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  package let content: Content
  /// How the stack lays its children out, and what it is described with.
  package var options: StackOptions

  private var layout: StackLayout {
    options.layout(along: .vertical)
  }

  /// Creates a column of views with no rows between them.
  ///
  /// - Parameters:
  ///   - alignment: Where a child narrower than the column sits in it. With `nil`, the
  ///     default, it starts at the leading edge.
  ///   - content: The children, from top to bottom.
  public init(
    alignment: HorizontalAlignment? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(options: StackOptions(alignment, spacing: nil), content: content())
  }

  /// Creates a column of views `spacing` rows apart.
  ///
  /// - Parameters:
  ///   - alignment: Where a child narrower than the column sits in it. With `nil`, the
  ///     default, it starts at the leading edge.
  ///   - spacing: The rows between neighboring children, which must not be negative.
  ///   - content: The children, from top to bottom.
  public init(
    alignment: HorizontalAlignment? = nil, spacing: Int,
    @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "VStack spacing must be nonnegative.")
    self.init(options: StackOptions(alignment, spacing: spacing), content: content())
  }

  package init(options: StackOptions, content: Content) {
    self.options = options
    self.content = content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var inside = environment
    inside._stackAxis = .vertical
    let overrides = environmentOverrides + [.named("stackAxis")]
    FieldRows(content, gap: options.gap)
      ._visitChildren(in: inside, environmentOverrides: overrides, visit)
    if marksCut(in: environment) {
      visit(
        _ViewChild(
          slot: .explicit(AnyHashable(CutMarkID())), view: _CutMark(),
          environment: inside, environmentOverrides: overrides))
    }
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    layout.sizeThatFits(proposal, subviews: arranged(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let children = arranged(subviews)
    layout.placeSubviews(in: bounds, proposal: proposal, subviews: children)
    guard marksCut(in: subviews.environment), let mark = Subviews(subviews).last else {
      return
    }
    let isCut = layout.isCut(in: bounds, proposal: proposal, subviews: children)
    // An uncut column gives the mark no cells and an empty clip, so it draws nothing.
    let size = isCut ? bounds.size : TerminalSize(columns: 0, rows: 0)
    mark.place(
      at: bounds.origin,
      proposal: ProposedSize(width: size.columns, height: size.rows),
      clip: Rect(origin: bounds.origin, size: size))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout
  }

  /// Whether the column holds a mark after its children, for where it is cut: in a row, no
  /// view around it shows that it goes on.
  private func marksCut(in environment: EnvironmentValues) -> Bool {
    environment._stackAxis == .horizontal
  }

  /// The children the column arranges, without its mark.
  private func arranged(_ subviews: _LayoutSubviewsProxy) -> Subviews {
    guard marksCut(in: subviews.environment) else {
      return Subviews(subviews)
    }
    return Subviews(_LayoutSubviewsProxy(Array(subviews.dropLast())))
  }
}

private struct CutMarkID: Hashable {}

/// How a border, a layer, a pane of a split view, a slot of a box, or a scroll view lays
/// out the views it holds: one view in the whole region it is given, as if nothing stood
/// between them, and several stacked top to bottom, flush leading, without spacing.
///
/// It leaves the stack axis its content sees as it was, so a `Divider` under a `border` in
/// an `HStack` draws vertical, whether it is the one view or one of several. A scroll view
/// stacks downwards whichever way it scrolls, so it says itself that the axis is vertical.
package struct _StackedLayout: Equatable, Layout {
  private var stack: StackLayout {
    StackLayout(
      axis: .vertical, gap: 0, alignment: .start
    )
  }

  package init() {}

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    switch subviews.count {
    case 0:
      TerminalSize(columns: 0, rows: 0)
    case 1:
      subviews[0].sizeThatFits(proposal)
    default:
      stack.sizeThatFits(proposal, subviews: subviews)
    }
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    if subviews.count == 1 {
      subviews[0].place(at: bounds.origin, proposal: proposal)
    } else {
      stack.placeSubviews(in: bounds, proposal: proposal, subviews: subviews)
    }
  }
}

/// A view that lays out what it holds by ``_StackedLayout``, as one subview of the layout
/// around it whether it holds none, one, or several, as a slot of a box does.
package struct _Stacked<Content: View>: View, _LayoutView {
  package typealias Body = Never

  private let content: Content

  package init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// Holds `content` as it was built, so its views stand directly under this one.
  package init(holding content: Content) {
    self.content = content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    _StackedLayout().sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    _StackedLayout().placeSubviews(
      in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }
}

/// Overlays children in source order inside common bounds.
public struct ZStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let alignment: Alignment
  private let content: Content

  /// Creates a pile of views.
  ///
  /// - Parameters:
  ///   - alignment: Where a child smaller than the stack sits in it.
  ///   - content: The children, from back to front.
  public init(
    alignment: Alignment = .topLeading,
    @ViewBuilder content: () -> Content
  ) {
    self.alignment = alignment
    self.content = content()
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
    var columns = 0
    var rows = 0
    for subview in Subviews(subviews) {
      let size = subview.sizeThatFits(proposal)
      columns = max(columns, size.columns)
      rows = max(rows, size.rows)
    }
    return TerminalSize(columns: columns, rows: rows)
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let childProposal = proposal.placed(in: bounds.size)
    for subview in Subviews(subviews) {
      let size = subview.sizeThatFits(childProposal)
      let horizontal = _alignmentOffset(
        slack: max(bounds.size.columns - size.columns, 0),
        alignment: alignment.horizontal
      )
      let vertical = _alignmentOffset(
        slack: max(bounds.size.rows - size.rows, 0),
        alignment: alignment.vertical
      )
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + horizontal,
          row: bounds.origin.row + vertical
        ),
        proposal: childProposal
      )
    }
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return alignment == other.alignment
  }
}

/// Flexible empty space in the main axis of a linear stack.
public struct Spacer: Equatable, LeafView, _LayoutValueProvider {
  public typealias Body = Never

  private enum Length: Equatable, Sendable {
    /// What the stack has to spare, and no fewer than `minimum` cells.
    case flexible(minimum: Int)
    /// The cells `size` names, no more and no fewer.
    case fixed(Spacing)
  }

  private let length: Length

  /// Creates flexible space.
  ///
  /// - Parameter minLength: The fewest cells the space takes along the stack, which must
  ///   not be negative.
  public init(minLength: Int = 0) {
    precondition(minLength >= 0, "Spacer minLength must be nonnegative.")
    length = .flexible(minimum: minLength)
  }

  /// Creates space of a set length, which neither grows nor shrinks.
  ///
  /// - Parameter size: How long the space is along the stack that holds it: columns in a row,
  ///   rows in a column and outside a stack. A border, a layer or a navigation stack keeps
  ///   the axis of the stack around it, as for a `Divider`. A row too short for its words
  ///   takes the space out before it cuts them off the screen.
  public init(_ size: Spacing) {
    length = .fixed(size)
  }

  public func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch length {
    case .flexible(let minLength):
      switch environment._stackAxis {
      case .horizontal:
        TerminalSize(columns: max(proposal.width ?? minLength, minLength), rows: 0)
      case .vertical:
        TerminalSize(columns: 0, rows: max(proposal.height ?? minLength, minLength))
      case nil:
        TerminalSize(columns: 0, rows: 0)
      }
    case .fixed(let size):
      switch environment._stackAxis {
      case .horizontal:
        TerminalSize(columns: size.cells(along: .horizontal), rows: 0)
      case .vertical, nil:
        TerminalSize(columns: 0, rows: size.cells(along: .vertical))
      }
    }
  }

  public func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}

  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    let own: any LayoutValueKey.Type =
      switch length {
      case .flexible: _SpacerLayoutValueKey.self
      case .fixed: _FixedSpaceLayoutValueKey.self
      }
    return key == ObjectIdentifier(own) ? true : nil
  }
}

extension Spacer: _BlankLeafView {}

extension HStack: _FillingView {
  package func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    layout._filledAxes(holding: content)
  }
}

extension VStack: _FillingView {
  package func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    layout._filledAxes(holding: content)
  }
}

extension HStack: DescribedView, _ArrangingView {
  /// A `row` with the options it was given.
  package var viewDescription: ViewDescription {
    ViewDescription(role: "row", props: options.props)
  }
}

/// A column of rows in a parent that puts rows under one another is those rows.
extension VStack: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    row
  }
}

extension VStack: DescribedView, _ArrangingView {
  /// A `col` with the options it was given.
  package var viewDescription: ViewDescription {
    ViewDescription(role: "col", props: options.props)
  }
}

extension Spacer: DescribedView {
  /// A `spacer` with the `minLength` in cells of a flexible one, or the `size` by name of a
  /// fixed one.
  package var viewDescription: ViewDescription {
    switch length {
    case .flexible(let minLength):
      ViewDescription(role: "spacer", props: ["minLength": .cells(minLength)])
    case .fixed(let size):
      ViewDescription(role: "spacer", props: ["size": .name(String(describing: size))])
    }
  }
}

/// A view cut to the size it is offered, on each axis.
///
/// The clamp is never larger than its proposal, so a part a layout gives no room (placed in
/// no cells) measures none, where a line of text offered no rows still measures one. By
/// default what it holds is measured and placed at its own height, so a body taller than
/// the box around it is cut at the box's edge; a clamp made to forward the height offers
/// what it holds the height it was offered, as ``_Stacked`` does, unless it was offered
/// none. What it holds lays out by ``_Stacked``.
package struct _Clamped<Content: View>: View {
  let forwardsHeight: Bool
  let content: Content

  package var body: some View {
    _ClampedLayout(forwardsHeight: forwardsHeight) { _Stacked { content } }
  }

  package init(forwardsHeight: Bool = false, @ViewBuilder content: () -> Content) {
    self.forwardsHeight = forwardsHeight
    self.content = content()
  }
}

private struct _ClampedLayout: Equatable, Layout {
  let forwardsHeight: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    // A view offered no columns is not measured: many measure a least width whatever they
    // are offered, and this one draws nothing.
    guard proposal.width != 0 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let content =
      subviews.first?.sizeThatFits(
        ProposedSize(
          width: proposal.width,
          height: forwardsHeight ? proposal.height.flatMap { $0 > 0 ? $0 : nil } : nil,
          givenHeight: forwardsHeight ? proposal.givenHeight : nil,
          base: proposal.fractionBase))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: proposal.width.map { min(content.columns, $0) } ?? content.columns,
      rows: proposal.height.map { min(content.rows, $0) } ?? content.rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    // Left unplaced, a view in no columns takes no size, and nothing below it keeps one.
    guard bounds.size.columns > 0 else {
      return
    }
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(
        width: bounds.size.columns,
        height: forwardsHeight && bounds.size.rows > 0 ? bounds.size.rows : nil,
        givenHeight: forwardsHeight ? proposal.givenHeight : nil,
        base: proposal.fractionBase)
    )
  }
}
