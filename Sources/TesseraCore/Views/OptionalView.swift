extension Optional: View where Wrapped: View {
  public typealias Body = Never
}

/// An `Optional` of a view, which the graph knows by its type: Swift's casts look through an
/// `Optional`, so its value would answer as the view it holds.
package protocol _OptionalView {}

extension Optional: _OptionalView, _StructuralView, _ViewList where Wrapped: View {
  package static func _holdsKeyedViews(
    passing passed: inout Set<ObjectIdentifier>
  ) -> Bool {
    TesseraCore._holdsKeyedViews(Wrapped.self, passing: &passed)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    guard let content = self else {
      return
    }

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
