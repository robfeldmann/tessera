/// A fixed structural container whose children retain their individual dynamic view types.
public struct TupleView<each Content: View>: View, _StructuralView, _ViewList {
  public typealias Body = Never

  package let content: (repeat each Content)

  package init(_ content: repeat each Content) {
    self.content = (repeat each content)
  }

  package static func _heldCount(passing passed: Set<ObjectIdentifier>) -> _HeldCount {
    var held: _HeldCount?
    for type in repeat (each Content).self {
      guard held == nil else {
        return .unknown
      }
      held = TesseraCore._heldCount(of: type, passing: passed)
    }
    return held ?? .unknown
  }

  package static func _holdsKeyedViews(
    passing passed: inout Set<ObjectIdentifier>
  ) -> Bool {
    var holds = false
    for type in repeat (each Content).self {
      holds = holds || TesseraCore._holdsKeyedViews(type, passing: &passed)
    }
    return holds
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var index = 0

    for child in repeat each content {
      visit(
        _ViewChild(
          slot: .index(index),
          view: child,
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
      index += 1
    }
  }
}

/// A list whose views the program wrote one by one.
package protocol _FixedList: _ViewList {
  /// The type of the view at `index`, `nil` past the last.
  static func _viewType(at index: Int) -> (any View.Type)?
}

extension TupleView: _FixedList {
  package static func _viewType(at index: Int) -> (any View.Type)? {
    var types: [any View.Type] = []
    for type in repeat (each Content).self {
      types.append(type)
    }
    return types.indices.contains(index) ? types[index] : nil
  }
}
