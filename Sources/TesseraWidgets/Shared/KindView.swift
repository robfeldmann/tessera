import TesseraCore

/// A view for one kind of the Tern element reference: its props, its slots, and its
/// description.
///
/// A kind states its props once, in ``props``: each entry names a prop and the stored property
/// that holds it. The kind's description is built from that list, so a prop the kind stores
/// and lists is always described, under its own name, as the value its type converts to. A
/// prop that is `nil` is left out of the description.
///
/// ```swift
/// package static var props: [KindProp<Self>] {
///   [KindProp("title", \.title), KindProp("collapsed", \.collapsed)]
/// }
/// ```
package protocol KindView: DescribedView {
  /// The kind's name in the reference, such as `card`; the role of its description.
  static var role: String { get }

  /// How the kind draws in cells.
  static var cells: KindCells { get }

  /// The kind's props, in the order the reference lists them.
  static var props: [KindProp<Self>] { get }

  /// The name a person reads for this view, such as a card's title; `nil` when it has none.
  var label: String? { get }
}

extension KindView {
  /// No label.
  package var label: String? { nil }

  /// A description with the kind's role, its label, and every prop of ``props`` that holds
  /// a value.
  package var viewDescription: ViewDescription {
    var described: [String: DescriptionValue] = [:]
    for prop in Self.props {
      if let value = prop.value(self) {
        described[prop.name] = value
      }
    }
    return ViewDescription(role: Self.role, label: label, props: described)
  }

  /// A copy of this view with `value` at `keyPath`, for the modifiers that set one prop.
  package func setting<Value>(_ keyPath: WritableKeyPath<Self, Value>, _ value: Value)
    -> Self
  {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// How a kind draws in cells.
package enum KindCells: String, Sendable {
  /// A drawing of its own.
  case drawn
  /// The fallback box: the kind's name, its title, and its slots' content in a dashed box.
  case fallback
  /// A recorded stand-in: a cell drawing for content that cannot be cells.
  case standIn = "stand-in"
}

/// One prop of a kind: its name and how to read its value from the kind.
package struct KindProp<Kind> {
  /// The prop's name in the kind's description.
  package let name: String

  /// The value kinds the prop's description can hold.
  package let kinds: PropKinds

  /// The prop's description in `kind`, or `nil` when it holds no value.
  package let value: (Kind) -> DescriptionValue?

  /// The prop `name`, held at `keyPath`.
  package init<Value: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, Value>) {
    self.name = name
    kinds = Value.propKinds
    value = { $0[keyPath: keyPath].descriptionValue }
  }

  /// The prop `name`, held at `keyPath` and absent while it is `nil`.
  package init<Value: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, Value?>) {
    self.name = name
    kinds = Value.propKinds
    value = { $0[keyPath: keyPath]?.descriptionValue }
  }

  /// The flag `name`, held at `keyPath` and absent while it is `false`.
  package init(_ name: String, _ keyPath: KeyPath<Kind, Bool>) {
    self.name = name
    kinds = .bool
    value = { $0[keyPath: keyPath] ? .bool(true) : nil }
  }

  /// The list `name`, held at `keyPath` and absent while it is empty.
  package init<Element: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, [Element]>) {
    self.name = name
    kinds = .list
    value = { kind in
      let elements = kind[keyPath: keyPath]
      return elements.isEmpty ? nil : .list(elements.map(\.descriptionValue))
    }
  }
}
