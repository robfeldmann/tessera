import TesseraCore

private enum IsFieldRuledKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether a `row` field here follows another with no space between them, so it draws the
  /// hairline that parts them.
  package var isFieldRuled: Bool {
    get { self[IsFieldRuledKey.self] }
    set { self[IsFieldRuledKey.self] = newValue }
  }
}

/// A modifier that can hide the view it holds, which a stack then gives no room.
package protocol _HideableView: View {
  /// Whether the run of modifiers this one is in hides the view.
  var _isHidden: Bool { get }
}

/// The children of a column, where a `row` field that follows a `row` field with no space
/// between them is told to draw the hairline that parts them. A hidden field parts nothing.
///
/// Every column holds one, so what stands above a `row` field is looked into only when
/// there is such a field to part from it.
///
/// A column puts this inside its `Slot`, which has to stay a view of its own for the node
/// tree to find the children in it.
package struct FieldRows<Content: View>: View, _StandInList {
  package typealias Body = Never
  package typealias Original = Content

  private let content: Content
  /// Whether the column leaves no space between its children.
  private let isTight: Bool
  /// What stands right above the first child.
  private let above: RowAbove

  /// The children `content` of a column that leaves `gap` rows between them.
  package init(_ content: Content, gap: Int) {
    self.init(content, isTight: gap == 0)
  }

  private init(_ content: Content, isTight: Bool, above: RowAbove = .nothing) {
    self.content = content
    self.isTight = isTight
    self.above = above
  }

  /// `list` with its rows parted as the column's are.
  private static func parting<List: _ViewList>(_ list: List, above: RowAbove) -> any View
  {
    FieldRows<List>(list, isTight: true, above: above)
  }

  /// `view`, which is `list` or modifiers that hold it, with the rows of the list parted
  /// and the modifiers kept.
  private static func parting(
    _ list: any _ViewList, under view: any View, above: RowAbove
  ) -> any View {
    guard let modifier = view as? any _ContentReplacingModifier else {
      return parting(list, above: above)
    }
    return modifier._replacingContent(
      with: parting(list, under: modifier._content, above: above))
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var above = above
    // The last type found to hold no field, as the text of a long list is: the views of it
    // that follow need no questions.
    var plain: Any.Type?
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides,
      keepingSlot: true
    ) { child in
      guard isTight else {
        visit(child)
        return
      }
      let type: Any.Type = Swift.type(of: child.view)
      if type == plain {
        above = .nothing
        visit(child)
        return
      }
      // Only a structural view holds others or is hidden.
      let isRow: Bool
      let traits = RowTraits.of(child.view)
      if traits.contains(.structural) {
        let held = unwrapped(child)
        let heldTraits = RowTraits.of(held.view)
        guard
          !heldTraits.contains(.hideable)
            || (held.view as? any _HideableView)?._isHidden != true
        else {
          visit(child)
          return
        }
        // The children of a `ForEach` or a condition stand in the column like any other.
        if heldTraits.contains(.list), let list = held.view as? any _ViewList {
          if heldTraits.contains(.plainBlock) {
            plain = type
            above = .nothing
            visit(child)
            return
          }
          visit(
            _ViewChild(
              slot: child.slot,
              view: Self.parting(list, under: child.view, above: above),
              environment: child.environment,
              environmentOverrides: child.environmentOverrides))
          above = .list(list, held.environment, after: above)
          return
        }
        isRow = isLoneRowField(held.view, in: held.environment)
      } else if traits.contains(.field), let field = child.view as? any FieldRow {
        isRow = field.isRow(in: child.environment)
      } else {
        plain = type
        isRow = false
      }
      var child = child
      if isRow, above.isRowField {
        child.environment.isFieldRuled = true
        child.environmentOverrides.append(.keyPath(\EnvironmentValues.isFieldRuled))
      }
      above = .view(child.view, child.environment)
      visit(child)
    }
  }
}

/// A block of a view builder, whose type fixes the views it holds.
protocol FixedBlock: _ViewList {}

extension TupleView: FixedBlock {}

extension FixedBlock {
  /// Whether the block has views and each of them holds no other and is no field, so that
  /// nothing in it is to be parted.
  var isInert: Bool {
    var count = 0
    var isPlain = true
    _visitChildren(in: EnvironmentValues(), environmentOverrides: []) { child in
      count += 1
      if child.view is any _StructuralView || child.view is any FieldRow {
        isPlain = false
      }
    }
    return count > 0 && isPlain
  }
}

/// What stands right above a place in a column.
private enum RowAbove {
  /// The views of a list, or, when it shows none, what stands above the list.
  indirect case list(any _ViewList, EnvironmentValues, after: Self)
  case nothing
  /// A view and the environment it stands in, which holds its style.
  case view(any View, EnvironmentValues)

  /// Whether the last shown view above is a `row` field.
  var isRowField: Bool {
    switch self {
    case .list(let list, let environment, let earlier):
      var above = earlier
      list._visitChildren(in: environment, environmentOverrides: []) { child in
        let held = unwrapped(child)
        guard (held.view as? any _HideableView)?._isHidden != true else {
          return
        }
        if let list = held.view as? any _ViewList, !(held.view is any _SlotMarker) {
          above = .list(list, held.environment, after: above)
        } else {
          above = .view(held.view, held.environment)
        }
      }
      return above.isRowField
    case .nothing:
      return false
    case .view(let view, let environment):
      return isLoneRowField(view, in: environment)
    }
  }
}

/// `child`, or what it holds under modifiers that arrange nothing, in the environment they
/// give it.
private func unwrapped(_ child: _ViewChild) -> _ViewChild {
  var held = child
  while RowTraits.of(held.view).contains(.modifier),
    let modifier = held.view as? any _ContentReplacingModifier
  {
    modifier._visitChildren(in: held.environment, environmentOverrides: []) { held = $0 }
  }
  return held
}

/// Whether `view` is a `row` field in `environment`, under any modifiers that hold it alone.
private func isLoneRowField(_ view: any View, in environment: EnvironmentValues) -> Bool {
  let traits = RowTraits.of(view)
  if traits.contains(.structural), let structural = view as? any _StructuralView {
    guard traits.isDisjoint(with: [.arranging, .list]) else {
      return false
    }
    return holdsLoneRowField(structural, in: environment)
  }
  return traits.contains(.field)
    && (view as? any FieldRow)?.isRow(in: environment) == true
}

/// Whether `modifier`, which arranges no views itself, holds a `row` field and nothing else.
private func holdsLoneRowField(
  _ modifier: any _StructuralView, in environment: EnvironmentValues
) -> Bool {
  var held: [_ViewChild] = []
  modifier._visitChildren(in: environment, environmentOverrides: []) { held.append($0) }
  return held.count == 1 && isLoneRowField(held[0].view, in: held[0].environment)
}

/// A view a column may part from its neighbour with a hairline: a field.
package protocol FieldRow {
  /// Whether the field is a `row` one under the style `environment` holds. The view a
  /// column reads is the program's, which the graph has not given its style yet.
  func isRow(in environment: EnvironmentValues) -> Bool
}
