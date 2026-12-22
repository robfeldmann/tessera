/// How a layer shares focus, keys and presses with what is below it.
///
/// Only an `exclusive` layer takes focus and keys. The views in a layer of any other policy
/// take no input.
package enum LayerPolicy: Hashable, Sendable {
  /// Stands beside a view that keeps focus, whose keys the layer answers first.
  case companion
  /// Takes focus and every key from what is below it until it closes.
  case exclusive
  /// Takes neither focus nor keys.
  case passive
  /// Takes focus, which Tab can move back out of it.
  case shared
}

/// Why a layer asks its owner to close it.
package enum LayerCloseReason: Hashable, Sendable {
  /// The control the layer follows went out of sight.
  case anchorHidden
  /// The person pressed Escape.
  case escape
  /// The person pressed outside the layer.
  case outsidePress
}

/// A view that can open a layer above the page.
///
/// The graph reads it as it builds the view and brings it up to date, and keeps the layer's
/// content in a tree of its own. Such a view is no described view: layout, drawing and the
/// described tree look through it.
package protocol _LayerView: View {
  /// Whether the layer stays clear of the focused view.
  var avoidsFocus: Bool { get }
  /// Makes the event that asks the layer's owner to close it.
  var closeEvent: (LayerCloseReason) -> DescribedEvent { get }
  /// Whether the layer lies over its control when neither side of it has the rows.
  var coversAnchorWhenShort: Bool { get }
  /// What the layer holds, or `nil` while it is closed.
  var layerContent: (any View)? { get }
  /// Where the layer opens.
  var placement: LayerPlacement { get }
  /// How the layer shares focus, keys and presses.
  var policy: LayerPolicy { get }
}

/// The view that opens a layer above the page, beside the content it is written on.
struct LayerView<Content: View, Layered: View>: _LayerView, _StructuralView {
  typealias Body = Never

  var content: Content
  var layered: Layered?
  var policy: LayerPolicy
  var placement: LayerPlacement
  var coversAnchorWhenShort: Bool
  var avoidsFocus: Bool
  var closeEvent: (LayerCloseReason) -> DescribedEvent

  var layerContent: (any View)? {
    layered
  }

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
  /// This view with a layer above the page while `isOpen` is true.
  ///
  /// The layer belongs to its **owner**, the nearest described view around this one: a kind
  /// writes the modifier in its body, and receives the event that asks it to close. The
  /// layer's content takes no room in the page. It reads the environment of this view, and
  /// goes when this view does.
  ///
  /// While an `exclusive` layer is open, focus and keys stay in it and nothing below it is
  /// offered a key. Focus moves to the view in the layer that prefers default focus, else to
  /// the first that takes focus, else to the owner, which then has the layer's keys though
  /// it may take no focus itself. When the layer closes, focus goes back to the view that
  /// had it, even one scrolled out of sight, or, when that view is gone, to the default
  /// focus of what is below.
  ///
  /// - Parameters:
  ///   - isOpen: Whether the layer is open. The content of a closed layer is not built.
  ///   - policy: How the layer shares focus, keys and presses with what is below it.
  ///   - placement: Where the layer opens.
  ///   - coversAnchorWhenShort: Whether the layer keeps its height and lies over its
  ///     control when neither side of the control has the rows.
  ///   - avoidsFocus: Whether a layer on the bottom edge goes to the top edge when it would
  ///     cover the focused view.
  ///   - closeEvent: Makes the event the owner receives when the layer asks to be closed.
  ///   - content: What the layer holds.
  package func layer<Content: View>(
    isOpen: Bool,
    policy: LayerPolicy,
    placement: LayerPlacement,
    coversAnchorWhenShort: Bool = false,
    avoidsFocus: Bool = false,
    closeEvent: @escaping (LayerCloseReason) -> DescribedEvent,
    @ViewBuilder content: () -> Content
  ) -> some View {
    LayerView(
      content: self,
      layered: isOpen ? content() : nil,
      policy: policy,
      placement: placement,
      coversAnchorWhenShort: coversAnchorWhenShort,
      avoidsFocus: avoidsFocus,
      closeEvent: closeEvent
    )
  }
}
