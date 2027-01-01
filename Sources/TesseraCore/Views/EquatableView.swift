/// A wrapper around an `Equatable` view. While its content equals the last one and the
/// environment is unchanged, reconciliation keeps the whole subtree as it was built.
public struct EquatableView<Content: View & Equatable>: View, _EquatableView {
  public typealias Body = Never

  package let content: Content

  /// Creates an equatable wrapper for `content`.
  public init(_ content: Content) {
    self.content = content
  }

  package func _isContentEqual(to other: any View) -> Bool {
    guard let other = other as? EquatableView<Content> else {
      return false
    }

    return content == other.content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    )
  }
}

extension View where Self: Equatable {
  /// Wraps this view in an ``EquatableView``, which says at the place of use that an equal
  /// replacement keeps what it built. Tessera compares any `Equatable` view, wrapped or not.
  public func equatable() -> EquatableView<Self> {
    EquatableView(self)
  }
}

/// Lets reconciliation compare the concrete value inside an ``EquatableView``.
package protocol _EquatableView: _StructuralView {
  func _isContentEqual(to other: any View) -> Bool
}

extension EquatableView: _SpreadableView {
  package static var _heldType: _HeldType { .type(Content.self) }

  package func _held(in environment: EnvironmentValues) -> (any View)? {
    content
  }

  package func _spread(over row: some View) -> any View {
    row
  }
}
