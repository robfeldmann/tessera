import TesseraTerminalCore

/// What tells a child of a layout from its siblings, and stays the child's while others come
/// and go.
///
/// A child in an element of a ``ForEach`` is known by the element and its position among the
/// children the element gives, so it stays the same child when the element draws another
/// view in its place. Any other child is known by its own node.
package struct _LayoutSubviewID: Hashable, Sendable {
  /// The serial of the element's node, or of the child's own.
  let node: Int
  /// The child's position among those the element gives; 0 without an element.
  var position = 0
}

/// Type-erased callbacks that let a downstream layout module measure and place one child.
package struct _LayoutSubviewProxy {
  package let id: _LayoutSubviewID
  package let measure: (ProposedSize) -> TerminalSize
  package let place: (TerminalPosition, ProposedSize) -> Void
  package let placeClipped: (TerminalPosition, ProposedSize, Rect) -> Void
  package let value: (ObjectIdentifier) -> Any?

  package init(
    id: _LayoutSubviewID,
    measure: @escaping (ProposedSize) -> TerminalSize,
    place: @escaping (TerminalPosition, ProposedSize) -> Void,
    value: @escaping (ObjectIdentifier) -> Any?
  ) {
    self.id = id
    self.measure = measure
    self.place = place
    placeClipped = { origin, proposal, _ in
      place(origin, proposal)
    }
    self.value = value
  }

  package init(
    id: _LayoutSubviewID,
    measure: @escaping (ProposedSize) -> TerminalSize,
    place: @escaping (TerminalPosition, ProposedSize, Rect?) -> Void,
    value: @escaping (ObjectIdentifier) -> Any?
  ) {
    self.id = id
    self.measure = measure
    self.place = { origin, proposal in
      place(origin, proposal, nil)
    }
    placeClipped = { origin, proposal, clip in
      place(origin, proposal, clip)
    }
    self.value = value
  }
}

/// The direct children offered to a downstream layout implementation.
package struct _LayoutSubviewsProxy: RandomAccessCollection {
  package typealias Index = Int

  private let elements: [_LayoutSubviewProxy]

  package var startIndex: Int { elements.startIndex }
  package var endIndex: Int { elements.endIndex }

  package init(_ elements: [_LayoutSubviewProxy]) {
    self.elements = elements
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
