import TesseraTerminalCore

/// What tells a child of a layout from its siblings, and stays the child's while others come
/// and go.
///
/// A child in an element of a ``ForEach`` is known by the element and its place in the
/// element's structure, so it stays the same child when the element draws another view in
/// its place, and when a view beside it comes or goes. Any other child is known by its own
/// node.
package struct _LayoutSubviewID: Hashable, Sendable {
  /// The serial of the element's node, or of the child's own.
  let node: Int
  /// The child's place in the element's structure; 0 without an element.
  ///
  /// It holds the index the child, or a view around it, has in each list of several views
  /// between the two, the outermost list's in the lowest bits, each in as many bits as
  /// that list's indices need. A list of one view adds nothing, so the views the branches
  /// of a condition give take the same places.
  var place: UInt = 0
}

/// Where a layout looking for its children stands in an element of a ``ForEach``.
struct _LayoutElementPlace {
  /// The id of a child that stands here.
  private(set) var id: _LayoutSubviewID
  /// The bits of the id's place in use.
  private var width = 0

  init(element: RuntimeNode) {
    id = _LayoutSubviewID(node: element.serial)
  }

  /// The place of the view at `index` in a list of `count` views that stands here.
  func member(_ index: Int, of count: Int) -> Self {
    guard count > 1 else {
      return self
    }
    var place = self
    place.id.place |= UInt(index) << width
    place.width += Int.bitWidth - (count - 1).leadingZeroBitCount
    return place
  }
}

/// Type-erased callbacks that let a downstream layout module measure and place one child.
package struct _LayoutSubviewProxy {
  package let id: _LayoutSubviewID
  package let measure: (ProposedSize) -> TerminalSize
  package let value: (ObjectIdentifier) -> Any?
  private let placeInClip: (TerminalPosition, ProposedSize, Rect?) -> Void

  /// A subview placed by `place`, which is given the clip the layout asks for, if any.
  package init(
    id: _LayoutSubviewID,
    measure: @escaping (ProposedSize) -> TerminalSize,
    place: @escaping (TerminalPosition, ProposedSize, Rect?) -> Void,
    value: @escaping (ObjectIdentifier) -> Any?
  ) {
    self.id = id
    self.measure = measure
    self.value = value
    placeInClip = place
  }

  /// A subview placed as `inner` is, and measured by `measure`.
  package init(
    _ inner: Self, measure: @escaping (ProposedSize) -> TerminalSize
  ) {
    self.init(
      id: inner.id, measure: measure, place: inner.placeInClip, value: inner.value)
  }

  package func place(_ origin: TerminalPosition, _ proposal: ProposedSize) {
    placeInClip(origin, proposal, nil)
  }

  package func placeClipped(
    _ origin: TerminalPosition, _ proposal: ProposedSize, _ clip: Rect
  ) {
    placeInClip(origin, proposal, clip)
  }
}

/// The direct children offered to a downstream layout implementation.
package struct _LayoutSubviewsProxy: RandomAccessCollection {
  package typealias Index = Int

  private let elements: [_LayoutSubviewProxy]
  /// The environment of the view that lays them out. A change of it lays the view out again.
  package let environment: EnvironmentValues
  /// Whether one of them, or a view inside one, has a fraction.
  package let hasFraction: () -> Bool

  package var startIndex: Int { elements.startIndex }
  package var endIndex: Int { elements.endIndex }

  package init(
    _ elements: [_LayoutSubviewProxy],
    environment: EnvironmentValues = EnvironmentValues(),
    hasFraction: @escaping () -> Bool = { false }
  ) {
    self.elements = elements
    self.environment = environment
    self.hasFraction = hasFraction
  }

  package subscript(position: Int) -> _LayoutSubviewProxy {
    elements[position]
  }
}

/// A structural view whose direct children are measured and placed by a custom algorithm.
package protocol _LayoutView: _StructuralView {
  /// Whether this layout modifies the one view it holds, as a frame or padding does, rather
  /// than arranging several.
  ///
  /// When what such a layout holds gives several subviews, as a `ForEach` does, the layout
  /// holding it lays each of them out through this layout on its own. The default is
  /// `false`.
  var _modifiesEachSubview: Bool { get }

  func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize

  func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  )

  /// Whether `other` measures and places the same subviews exactly as this view does.
  ///
  /// Reconciliation lays out a view whose children did not change again only when this is
  /// `false`. The default is `false`, which a view keeps when its layout reads something it
  /// cannot compare, such as a binding.
  func _hasSameLayout(as other: any View) -> Bool
}

extension _LayoutView {
  package var _modifiesEachSubview: Bool {
    false
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    false
  }
}

/// A modifier whose effect on the view it holds depends on that view, so that applied to
/// each element of a view list it holds, it must see the element as it would see one view.
///
/// A modifier that reads the run of modifiers below it, as the common props' `frame` and
/// `hidden` do, sees a view list as the end of that run. Wherever the graph applies the
/// modifier to each element of a list it holds, it uses the modifier this returns for that
/// element in its place, for the element's layout, its layout values, and the described
/// tree, so a list of one view or of several lays out as each view would on its own.
package protocol _SubviewFittedModifier: View {
  /// This modifier as it applies to `subview`, an element of a view list it holds.
  func _fitted(to subview: any View) -> any View
}

/// A view that stands for content of its own before the layout around it, some of whose
/// layout values are its content's, which stands further below it than a wrapper's does.
package protocol _LayoutValueRelay {
  /// Whether the value of `key` is the one of the first ``_LayoutValueSource`` below.
  func _relaysLayoutValue(for key: ObjectIdentifier) -> Bool
}

/// A mark a layout lays over the views it arranges, such as the one of a cut column, as its
/// last child. It is none of them: a layout with one view and a mark holds a single child,
/// and the described tree leaves the mark out, since a host draws its own.
package protocol _LayoutMark: LeafView {}

/// The view a ``_LayoutValueRelay`` above it reads its content's layout values from.
package protocol _LayoutValueSource {}

/// A view that takes the rows it is offered, by scrolling rows of its own or by growing
/// into them.
package protocol _RowTakingView {
  func _takesRows(in environment: EnvironmentValues) -> Bool
}

extension _RowTakingView {
  package func _takesRows(in environment: EnvironmentValues) -> Bool {
    true
  }
}

/// A view that resolves a fraction of the lengths ``ProposedSize/fractionBase`` gives, as a
/// frame with a fraction bound does.
package protocol _FractionView {
  var _hasFraction: Bool { get }
}

/// Whether a subview, or any view inside it, takes the rows it is offered. A layout that
/// holds a view in fewer rows than it needs cuts it when nothing does, and can scroll it
/// instead.
package enum _TakesRowsKey {}

/// The axes a view fills: along each it takes all the length it is offered.
package struct _FilledAxes: OptionSet, Sendable {
  package static let width = Self(rawValue: 1)
  package static let height = Self(rawValue: 2)

  package let rawValue: UInt8

  package init(rawValue: UInt8) {
    self.rawValue = rawValue
  }
}

/// A view that says which axes it fills, as a frame with an infinite maximum does. Any other
/// view fills those that something in it fills.
package protocol _FillingView {
  /// The place of the child whose axes count, `nil` when those of every child do.
  var _fillingIndex: Int? { get }

  /// The axes the view fills when what it holds fills `content`.
  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes
}

extension _FillingView {
  package var _fillingIndex: Int? { nil }
}

/// The axes a subview fills. It is read from the views, not measured, and a layout between
/// them may still keep what it holds to its own size.
package enum _FilledAxesKey {}

/// Which bounds of a subview's own frame are fractions. A layout that arranges what it holds
/// is offered a length of its own, so a frame inside it says nothing of the layout, however
/// many views it holds.
package enum _FrameFractionsKey {}

/// Supplies type-erased values read by an enclosing layout.
package protocol _LayoutValueProvider {
  func _layoutValue(for key: ObjectIdentifier) -> Any?

  /// Whether `other` supplies the same values to the enclosing layout as this view does.
  ///
  /// Reconciliation asks a structural provider, such as a modifier, and lays out the
  /// enclosing layout again when this is `false`, which is the default. A leaf that changed
  /// is laid out again without asking, and an equatable leaf that did not is skipped.
  func _hasSameLayoutValues(as other: any View) -> Bool
}

extension _LayoutValueProvider {
  package func _hasSameLayoutValues(as other: any View) -> Bool {
    false
  }
}
