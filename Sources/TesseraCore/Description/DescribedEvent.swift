/// What happens to a described view, in the view's own vocabulary: a name such as `select`,
/// `click`, or `change`, and the value the event carries, when it carries one.
///
/// A described event is neutral in the way a ``ViewDescription`` is: it names what a person
/// or a surface did to a kind, never how an input or a wire spelled it. Every route to a
/// kind ends in one of these handed to ``DescribedView/receive(_:)``: a key or a click in
/// cells is translated into one, a scenario's `event` statement writes one, and an emitter
/// turns an event of its protocol into one.
package struct DescribedEvent: Equatable, Sendable {
  /// What happened: `select`, `click`, `change`, or another name the kind takes.
  package var name: String

  /// What the event carries: the key of the item selected, the text or number a field
  /// changed to; `nil` for an event that carries nothing.
  package var value: DescriptionValue?

  /// An event called `name`, with its `value` if it has one.
  package init(name: String, value: DescriptionValue? = nil) {
    self.name = name
    self.value = value
  }
}

/// Why an event could not be delivered to a node.
package enum EventDeliveryError: Error, Equatable, Sendable {
  /// The node is in the described tree, but it is hidden, or a hidden view holds it, so it
  /// takes no events until it is shown.
  case hidden(NodeIdentity)

  /// No node of the graph has this identity: it was never there, or it has been removed.
  case nodeGone(NodeIdentity)

  /// The node exists but is not in the described tree, so it takes no events.
  case notDescribed(NodeIdentity, Reason)

  /// More than one node of the described tree has this identity, as rows of a `ForEach` do
  /// when the app gave them the same id, so no event can be said to reach the one meant.
  case sharedIdentity(NodeIdentity, count: Int)

  /// Why a node that exists is not a described node and so receives nothing.
  package enum Reason: Equatable, Sendable {
    /// It is a cells node of the described tree.
    case cells
    /// It is part of a kind's own drawing, not of one of the kind's slots; the kind is named
    /// by its type.
    case insideKind(String)
    /// It is drawn as part of the cells of an opaque layout, a `ZStack` or an app's own
    /// `Layout`, named by its type.
    case insideLayout(String)
    /// The last layout did not place it, so it draws nothing.
    case notPlaced
  }
}

extension EventDeliveryError: CustomStringConvertible {
  package var description: String {
    switch self {
    case .nodeGone(let identity):
      "no node `\(identity)` is in the graph"
    case .hidden(let identity):
      "`\(identity)` is hidden, or inside a hidden view, so it draws nothing and takes no "
        + "events"
    case .notDescribed(let identity, let reason):
      switch reason {
      case .cells:
        "`\(identity)` is drawn as cells, not as a described view, and takes no events"
      case .insideLayout(let layout):
        "`\(identity)` is drawn as cells inside `\(layout)`, an opaque layout, and takes "
          + "no events"
      case .insideKind(let kind):
        "`\(identity)` is part of the cells `\(kind)` draws for itself, and takes no events"
      case .notPlaced:
        "`\(identity)` is not placed by the last layout, so it draws nothing and takes no "
          + "events"
      }
    case .sharedIdentity(let identity, let count):
      "the id of `\(identity)` is shared by \(count) nodes, so no event can tell which it is "
        + "for (duplicate `ForEach` ids?)"
    }
  }
}
