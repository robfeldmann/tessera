/// A view that open layers are placed by.
///
/// The graph keeps a list of the nodes with such a view, so it finds one without walking
/// the tree.
package protocol _LayerMark: View {}

/// A view whose rows open layers stay off while it reaches the top or the bottom edge of the
/// window, itself or through others that do.
package protocol _SafeAreaInsetView: _LayerMark {
  /// Whether it is an inset on `edge`, when it reaches it.
  func _isInset(on edge: VerticalEdge) -> Bool
}

/// A view with a name that a layer can open beside.
package protocol _NamedView: _LayerMark {
  var anchorName: String { get }
}

/// Names its content.
private struct NamedView<Content: View>: _NamedView, _StructuralView {
  typealias Body = Never

  var content: Content
  var anchorName: String

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .body, view: content, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}

extension View {
  /// Names this view, so that an overlay can open beside it or at its caret.
  ///
  /// Of several views in sight with one name, the first in document order has it. An
  /// overlay that opens beside a name no view has is asked to close.
  ///
  /// ```swift
  /// Button("Region") { isChoosing = true }.overlayAnchor("region")
  /// ```
  ///
  /// - Parameter name: The name the overlay's anchor gives.
  package func overlayAnchor(_ name: String) -> some View {
    NamedView(content: self, anchorName: name)
  }
}

/// A name a layer opens beside that does not say which view it means.
package struct LayerAnchorProblem: Equatable, Sendable {
  package enum Kind: Hashable, Sendable {
    /// No view has the name, so the layer is not drawn.
    case missing
    /// More than one view in sight has the name; the layer is beside the first.
    case shared
  }

  package var kind: Kind
  package var name: String
  /// The described view that owns the layer.
  package var owner: NodeIdentity
}

extension NamedView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    NamedView<_>(content: row, anchorName: anchorName)
  }
}
