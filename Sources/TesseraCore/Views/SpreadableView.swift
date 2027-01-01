/// A view around one other view that a parent arranging rows can look through, so that a
/// `ForEach` in it is as many rows as it has elements, each with what the view adds.
///
/// It is for a parent that needs the rows before the graph has built them, as a list does to
/// count and name them. A layout arranges the views the graph has built, and so spreads a
/// modifier over them by itself.
package protocol _SpreadableView: View {
  /// The type of the view it holds.
  static var _heldType: _HeldType { get }

  /// The view it holds, `nil` for a value that holds none.
  func _held(in environment: EnvironmentValues) -> (any View)?

  /// The environment of the view it holds, in `environment`.
  func _heldEnvironment(in environment: EnvironmentValues) -> EnvironmentValues

  /// What this view adds, around `row` alone, a row one line high: what takes room above or
  /// below a view is left out. It is `row` itself when this view adds nothing.
  func _spread(over row: some View) -> any View
}

/// What a type of view holds for a parent that looks through it, as far as the type says.
package enum _HeldType {
  /// Nothing: a view of the type is one view.
  case none
  /// A view of a type.
  case type(any View.Type)
  /// A view of a type that only a value tells.
  case unknown
}

extension _SpreadableView {
  package func _heldEnvironment(in environment: EnvironmentValues) -> EnvironmentValues {
    environment
  }
}

extension _ContentReplacingModifier {
  package func _held(in environment: EnvironmentValues) -> (any View)? {
    _content
  }

  package func _heldEnvironment(in environment: EnvironmentValues) -> EnvironmentValues {
    var held = environment
    _visitChildren(in: environment, environmentOverrides: []) { held = $0.environment }
    return held
  }

  package func _spread(over row: some View) -> any View {
    _replacingContent(with: row)
  }
}

// MARK: - What a type can hold

/// How many views the values of a type are, as far as the type says.
package enum _HeldCount {
  /// One view, the same in every value.
  case one
  /// One view, which of several only a value tells.
  case oneOfSeveral
  /// Any number.
  case unknown
}

/// How many views every value of `type` is, in all the views around it that can be looked
/// through, so that a parent can count its elements without building them.
///
/// The branches of an `if` can hold the view it is in, so `passed` keeps the types of the
/// branches around `type`.
package func _heldCount(
  of type: any View.Type, passing passed: Set<ObjectIdentifier> = []
) -> _HeldCount {
  if let list = type as? any _ViewList.Type {
    return list._heldCount(passing: passed)
  }
  switch _heldType(of: type) {
  case .none: return .one
  case .unknown: return .unknown
  case .type(let held): return _heldCount(of: held, passing: passed)
  }
}

/// Whether views of `type` can hold views made from data that take part in the layout
/// around them.
///
/// A view's `body` can hold the view's own type, so `passed` keeps the types looked into.
package func _holdsKeyedViews(
  _ type: any View.Type, passing passed: inout Set<ObjectIdentifier>
) -> Bool {
  if let list = type as? any _ViewList.Type {
    return list._holdsKeyedViews(passing: &passed)
  }
  guard case .type(let held) = _heldType(of: type),
    passed.insert(ObjectIdentifier(type)).inserted
  else {
    return false
  }
  return _holdsKeyedViews(held, passing: &passed)
}

/// What a parent that looks through `view` finds in it.
///
/// - Returns: The view it holds, in the environment it gives it, and `view` itself when it
///   adds something of its own; `nil` when `view` is one view to every parent.
package func _lookedThrough(
  _ view: any View, in environment: EnvironmentValues
) -> (held: any View, environment: EnvironmentValues, around: (any _SpreadableView)?)? {
  if let spreadable = view as? any _SpreadableView {
    return spreadable._held(in: environment).map {
      ($0, spreadable._heldEnvironment(in: environment), spreadable)
    }
  }
  guard case .type = _heldType(of: type(of: view)) else {
    return nil
  }
  return (view.body, environment, nil)
}

/// What `type` holds when a parent looks through it: what a modifier is written on, and the
/// body of a view that is no control. A view's `body` reads nothing but the view, so a
/// parent can ask for it as the graph does.
private func _heldType(of type: any View.Type) -> _HeldType {
  if let spreadable = type as? any _SpreadableView.Type {
    return spreadable._heldType
  }
  func body<Content: View>(of type: Content.Type) -> any View.Type { Content.Body.self }
  let held = body(of: type)
  return held == Never.self || type is any DescribedView.Type ? .none : .type(held)
}
