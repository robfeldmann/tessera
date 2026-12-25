import TesseraCore

/// A view for one kind of the Tern element reference: its props, its slots, and its
/// description.
///
/// A kind states its props once, in ``props``: each entry names a prop and the stored
/// property that holds it. A prop's name is the one a caller writes to set it: the argument
/// label of the kind's initializer, the name of a positional parameter, or the name of the
/// modifier. The kind's description is built from that list, so a prop the kind stores and
/// lists is always described, under that name, as the value its type converts to. A prop
/// that is `nil` is left out of the description.
///
/// ```swift
/// package static var props: [KindProp<Self>] {
///   [KindProp("title", \.title), KindProp("collapsed", \.isCollapsed)]
/// }
/// ```
///
/// The description's label, which is also the title of the fallback box, follows from the
/// props' names: the text of the first prop named `title`, `head`, `label`, `name`, `path`
/// or `tag`, in that order, that holds text. It is what tells two views of one kind apart,
/// never the kind's content, and no kind chooses its own.
package protocol KindView: DescribedView {
  /// The role of the kind's description: its Swift name with the leading capitals
  /// lowercased, such as `card` for `Card` or `progressView` for `ProgressView`. A
  /// control named as SwiftUI names it keeps the role hosts know: ``Toggle`` describes a
  /// `switch`, and ``Picker`` a `select`.
  static var role: String { get }

  /// How the kind draws in cells.
  static var cells: KindCells { get }

  /// The kind's props, in the order the reference lists them.
  static var props: [KindProp<Self>] { get }
}

/// The Swift names of the props that name a view, in the order a view's label is looked
/// for: what a person reads to tell two views of one kind apart in a list of boxes.
private let labelProps = ["title", "head", "label", "name", "path", "tag"]

extension KindView {
  /// The name a person reads for this view, and the title of its fallback box: the text of
  /// its first prop named, in this order, `title`, `head`, `label`, `name`, `path` or `tag`
  /// that holds text; `nil` when it has none.
  ///
  /// A label tells two views of one kind apart, so it is never the kind's content: a
  /// toast's or a segment's text, an avatar's initials, an image's alt text, a block's
  /// command or a chart's summary is no label. A kind does not choose its label: it follows
  /// from the names of its props.
  package var descriptionLabel: String? {
    label(among: Self.props)
  }

  /// A description with the kind's role, its label, and every prop of ``props`` that holds
  /// a value.
  package var viewDescription: ViewDescription {
    let props = Self.props
    var described: [String: DescriptionValue] = [:]
    for prop in props {
      if let value = prop.value(self) {
        described[prop.name] = value
      }
    }
    return ViewDescription(
      role: Self.role, label: label(among: props), props: described)
  }

  /// The ``descriptionLabel``, read from `props`, the list of the kind's props.
  private func label(among props: [KindProp<Self>]) -> String? {
    for name in labelProps {
      guard let prop = props.first(where: { $0.name == name }) else {
        continue
      }
      switch prop.value(self) {
      case .string(let text): return text
      case .spans(let spans):
        if let label = spans.labelText {
          return label
        }
        continue
      default: continue
      }
    }
    return nil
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

  /// The names the prop's description can be, or hold as list elements.
  ///
  /// Built when read, since a kind lists its props on every question about its state, and
  /// only the checks of its descriptions ask for the names and fields.
  package var names: Set<String> { vocabulary().names }

  /// The fields the prop's description can hold, or hold in its list elements.
  package var fields: Set<String> { vocabulary().fields }

  private let vocabulary: () -> (names: Set<String>, fields: Set<String>)

  /// Whether the records the prop's description holds are keyed by the data's own keys.
  package let isKeyed: Bool

  /// The prop's description in `kind`, or `nil` when it holds no value.
  package let value: (Kind) -> DescriptionValue?

  /// The Swift value the prop's description is made from in `kind`.
  package let swiftValue: (Kind) -> Any

  /// The prop `name`, held at `keyPath`.
  package init<Value: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, Value>) {
    self.name = name
    kinds = Value.propKinds
    vocabulary = { (Value.names, Value.fields) }
    isKeyed = Value.isKeyed
    value = { $0[keyPath: keyPath].descriptionValue }
    swiftValue = { $0[keyPath: keyPath] }
  }

  /// The prop `name`, held at `keyPath` and absent while it is `nil`.
  package init<Value: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, Value?>) {
    self.name = name
    kinds = Value.propKinds
    vocabulary = { (Value.names, Value.fields) }
    isKeyed = Value.isKeyed
    value = { $0[keyPath: keyPath]?.descriptionValue }
    swiftValue = { $0[keyPath: keyPath] as Any }
  }

  /// The flag `name`, held at `keyPath` and absent while it is `false`.
  package init(_ name: String, _ keyPath: KeyPath<Kind, Bool>) {
    self.name = name
    kinds = .bool
    vocabulary = { ([], []) }
    isKeyed = false
    value = { $0[keyPath: keyPath] ? .bool(true) : nil }
    swiftValue = { $0[keyPath: keyPath] }
  }

  /// The list `name`, held at `keyPath` and absent while it is empty.
  package init<Element: PropValue>(_ name: String, _ keyPath: KeyPath<Kind, [Element]>) {
    self.name = name
    kinds = .list
    vocabulary = { (Element.names, Element.fields) }
    isKeyed = Element.isKeyed
    value = { kind in
      let elements = kind[keyPath: keyPath]
      return elements.isEmpty ? nil : .list(elements.map(\.descriptionValue))
    }
    swiftValue = { $0[keyPath: keyPath] }
  }

  /// The table `name`, held at `keyPath`, described as a record keyed by its own keys and
  /// absent while it is empty.
  package init<Element: PropValue>(
    _ name: String,
    _ keyPath: KeyPath<Kind, [String: Element]>
  ) {
    self.name = name
    kinds = .record
    vocabulary = { ([], []) }
    isKeyed = true
    value = { kind in
      let table = kind[keyPath: keyPath]
      return table.isEmpty ? nil : .record(table.mapValues(\.descriptionValue))
    }
    swiftValue = { $0[keyPath: keyPath] }
  }
}
