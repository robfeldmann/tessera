/// Props that modifiers give the node the walk makes of a view, beside what the view
/// describes of itself, such as a tone or a tooltip.
///
/// A modifier sets them in the environment, where the view's body reads them to draw. They
/// reach the views below the modifier as far as the first node the walk makes, and stop
/// there: the content of a ``Slot`` and the views a described stack arranges do not inherit
/// them, so they describe on that node alone. A modifier above several views, such as a
/// `ForEach`, gives them to the node of each.
package protocol NodeProps: Hashable, Sendable {
  /// The props as a described node carries them, each under its own name and with a value
  /// only when it is set.
  var describedProps: [String: DescriptionValue] { get }
}

/// A described view that carries some of its node's props itself, as a button does the
/// `help` written on it.
package protocol _NodePropsView: DescribedView {
  /// The props of the view's node: `given`, which the modifiers above the view set, under
  /// the view's own.
  func nodeProps(over given: (any NodeProps)?) -> (any NodeProps)?
}

/// A described view that names the only control under it, as a label names what it labels.
///
/// The control's described node carries the name as its `accessibilityLabel` unless it has
/// one. A control under another control is part of it, so it takes no name, and a view that
/// holds several controls names none of them.
package protocol _ControlNamingView: DescribedView {
  /// The name, or `nil` when the view gives none.
  var controlName: String? { get }
}

package enum _NodePropsKey: EnvironmentKey {
  package static var defaultValue: AnyHashable? { nil }
}

extension EnvironmentValues {
  /// The override a modifier that sets node props records among the environment overrides
  /// of the views below it.
  package static var nodePropsOverride: EnvironmentOverride {
    .keyPath(\Self.nodeProps)
  }

  /// The props the modifiers above the view gave the node the walk makes of it, or `nil`
  /// when none did.
  package var nodeProps: (any NodeProps)? {
    get { self[_NodePropsKey.self]?.base as? any NodeProps }
    set { self[_NodePropsKey.self] = newValue.map { AnyHashable($0) } }
  }

  /// Whether a modifier above the view gave its node props.
  var _hasNodeProps: Bool {
    self[_NodePropsKey.self] != nil
  }
}
