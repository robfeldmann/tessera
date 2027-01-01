/// An environment override whose value can be compared without exposing that value.
package protocol _EquatableEnvironmentModifier: _StructuralView {

  /// The key path selected by this override.
  var environmentOverrideKeyPath: AnyKeyPath { get }

  /// Returns whether `other` identifies the same override and carries an equal value.
  func _hasSameEnvironmentOverride(as other: any _EquatableEnvironmentModifier) -> Bool

  /// Compares an erased candidate against this override's value.
  func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool

  /// Visits the descendant using `resolvedEnvironment` when it is still valid.
  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    reusing resolvedEnvironment: EnvironmentValues?,
    _ visit: (_ViewChild) -> Void
  )
}

/// A modifier that arranges nothing and gives the view it holds as its one child, so that a
/// parent can put another view in that one's place and keep all the modifier does.
package protocol _ContentReplacingModifier: _SpreadableView, _StructuralView {
  var _content: any View { get }

  /// This modifier holding `content` instead.
  func _replacingContent(with content: some View) -> any View
}

extension _EnvironmentModifier: _ContentReplacingModifier {
  package static var _heldType: _HeldType { .type(Content.self) }

  package var _content: any View {
    content
  }

  package func _replacingContent(with content: some View) -> any View {
    _EnvironmentModifier<_, Value>(content: content, keyPath: keyPath, value: value)
  }
}

/// A structural environment override that applies only to its descendant subtree.
package struct _EnvironmentModifier<Content: View, Value>: View, _StructuralView {
  package typealias Body = Never

  package let content: Content
  package let keyPath: WritableKeyPath<EnvironmentValues, Value>
  package let value: Value

  package init(
    content: Content,
    keyPath: WritableKeyPath<EnvironmentValues, Value>,
    value: Value
  ) {
    self.content = content
    self.keyPath = keyPath
    self.value = value
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var resolvedEnvironment = environment
    resolvedEnvironment[keyPath: keyPath] = value

    var resolvedOverrides = environmentOverrides
    resolvedOverrides.append(.keyPath(keyPath))

    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: resolvedEnvironment,
        environmentOverrides: resolvedOverrides
      )
    )
  }
}

extension _EnvironmentModifier: _EquatableEnvironmentModifier where Value: Equatable {
  package var environmentOverrideKeyPath: AnyKeyPath {
    keyPath
  }

  package func _hasSameEnvironmentOverride(
    as other: any _EquatableEnvironmentModifier
  ) -> Bool {
    keyPath == other.environmentOverrideKeyPath
      && other._isEnvironmentOverrideValueEqual(to: value)
  }

  package func _isEnvironmentOverrideValueEqual(to other: Any) -> Bool {
    guard let other = other as? Value else {
      return false
    }
    return value == other
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    reusing resolvedEnvironment: EnvironmentValues?,
    _ visit: (_ViewChild) -> Void
  ) {
    let childEnvironment: EnvironmentValues
    if let resolvedEnvironment = resolvedEnvironment {
      childEnvironment = resolvedEnvironment
    } else {
      var resolved = environment
      resolved[keyPath: keyPath] = value
      childEnvironment = resolved
    }

    var resolvedOverrides = environmentOverrides
    resolvedOverrides.append(.keyPath(keyPath))

    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: childEnvironment,
        environmentOverrides: resolvedOverrides
      )
    )
  }
}

extension View {
  /// Overrides one environment value for this view's descendants.
  public func environment<Value>(
    _ keyPath: WritableKeyPath<EnvironmentValues, Value>,
    _ value: Value
  ) -> some View {
    _EnvironmentModifier(content: self, keyPath: keyPath, value: value)
  }
}
