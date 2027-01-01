import Synchronization
import TesseraCore

/// What the type of a view in a column says of how the column parts its rows.
///
/// A column asks this of every view it holds on every update. Each answer is a search for a
/// conformance that the Swift runtime does, and nearly every one is no, so they are kept for
/// each type.
struct RowTraits: OptionSet {
  /// The view arranges several views itself, so it is no field and hides none.
  static let arranging = Self(rawValue: 1 << 0)
  /// The view is a ``FieldRow``.
  static let field = Self(rawValue: 1 << 1)
  /// The view is a ``_HideableView``.
  static let hideable = Self(rawValue: 1 << 2)
  /// The view is a list whose views stand in the column, and not a slot.
  static let list = Self(rawValue: 1 << 3)
  /// The view is a ``_ContentReplacingModifier``.
  static let modifier = Self(rawValue: 1 << 4)
  /// The view is a block of a view builder that holds nothing to part.
  static let plainBlock = Self(rawValue: 1 << 5)
  /// The view is a ``_StructuralView``, which holds others or is hidden.
  static let structural = Self(rawValue: 1 << 6)
  /// The view is an optional, which a cast looks through to the view in it, so its type
  /// does not settle the rest.
  private static let optional = Self(rawValue: 1 << 7)

  private static let known = Mutex<[ObjectIdentifier: Self]>([:])

  let rawValue: UInt8

  init(rawValue: UInt8) {
    self.rawValue = rawValue
  }

  private init(asking view: any View) {
    self = []
    if let layout = view as? any _LayoutView, !layout._modifiesEachSubview {
      insert(.arranging)
    }
    if view is any FieldRow {
      insert(.field)
    }
    if view is any _HideableView {
      insert(.hideable)
    }
    if view is any _ViewList, !(view is any _SlotMarker) {
      insert(.list)
    }
    if view is any _ContentReplacingModifier {
      insert(.modifier)
    }
    if (view as? any FixedBlock)?.isInert == true {
      insert(.plainBlock)
    }
    if view is any _StructuralView {
      insert(.structural)
    }
    if type(of: view) is any _OptionalView.Type {
      insert(.optional)
    }
  }

  static func of(_ view: any View) -> Self {
    let type = ObjectIdentifier(Swift.type(of: view))
    if let traits = known.withLock({ $0[type] }), !traits.contains(.optional) {
      return traits
    }
    let traits = Self(asking: view)
    known.withLock { $0[type] = traits }
    return traits
  }
}
