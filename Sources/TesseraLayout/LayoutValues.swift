import TesseraCore

package enum _LayoutPriorityKey: LayoutValueKey {
  package static let defaultValue = 0
}

/// A flexible `Spacer`, which grows into what its stack leaves.
package enum _SpacerLayoutValueKey: LayoutValueKey {
  package static let defaultValue = false
}

/// A `Spacer` of a set length, which never grows.
package enum _FixedSpaceLayoutValueKey: LayoutValueKey {
  package static let defaultValue = false
}

extension _TakesRowsKey: LayoutValueKey {
  package static var defaultValue: Bool { false }
}

extension _FrameFractionsKey: LayoutValueKey {
  package static var defaultValue: FrameFractions { FrameFractions() }
}

package struct _LayoutValueModifier<Content: View, Key: LayoutValueKey>: View,
  _LayoutValueProvider, _StructuralView
{
  package typealias Body = Never

  let content: Content
  let value: Key.Value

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

  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    guard key == ObjectIdentifier(Key.self) else {
      return nil
    }
    return value
  }

  package func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return _isEqual(value, other.value)
  }
}

extension View {
  /// Supplies a custom value to the nearest enclosing layout.
  public func layoutValue<Key: LayoutValueKey>(
    key: Key.Type,
    value: Key.Value
  ) -> some View {
    _LayoutValueModifier<Self, Key>(content: self, value: value)
  }

  /// Sets the allocation priority read by an enclosing linear stack.
  public func layoutPriority(_ priority: Int) -> some View {
    layoutValue(key: _LayoutPriorityKey.self, value: priority)
  }
}

extension _LayoutValueModifier: _DescriptionWalkable {
  /// A layout value is dropped from the described tree, and the node it marks carries the
  /// ones a described surface can use: a ``FlexConstraint`` and a layout priority.
  package var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }

  package func _describeLayout(into layout: inout DescribedLayout) {
    if Key.self == FlexConstraint.self, let constraint = value as? FlexConstraint {
      layout.constraint = layout.constraint ?? constraint.describedConstraint
    } else if Key.self == _LayoutPriorityKey.self, let priority = value as? Int {
      layout.priority = layout.priority ?? priority
    }
  }
}
