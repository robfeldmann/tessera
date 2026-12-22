/// Defines a value that can be supplied through a view subtree.
public protocol EnvironmentKey {
  /// The value stored for this environment key.
  associatedtype Value

  /// The value supplied when no ancestor overrides this key.
  static var defaultValue: Value { get }
}

/// A key whose value says something of the views around a place rather than of the screen,
/// so a layer opened from there reads its default.
package protocol _LayerLocalKey: EnvironmentKey {}
