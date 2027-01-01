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

  /// Whether the event moves what its view shows and changes nothing else. A kind names such
  /// an event `scroll`; one that moves a chosen row or a cursor has another name, because the
  /// view is brought into sight for it.
  package var isScroll: Bool { name == "scroll" }

  /// Whether the event carries a secret, such as a letter typed into a password. Whatever
  /// records events leaves out this one's value and the input it came from.
  package var isSecret: Bool

  /// What a terminal's `action` event carried beside its act, which is then the event's
  /// name; `nil` for every other event. It is how the event arrived and no part of what
  /// happened, so two events compare equal whatever it holds. A kind reads it through
  /// ``action``.
  package var terminalAction: (data: DescriptionValue?, item: String?)?

  /// Whether the event is a press refused because it comes too soon after the last one to
  /// answer a question. Such a press is not the last one the next is timed from, so the wait
  /// runs from the press that asked. Like ``terminalAction``, two events compare equal
  /// whatever it says.
  package var isTooSoon = false

  /// The act this event is and what it carries, `nil` for an event that is not one. A
  /// terminal's act is named by the event, and a scenario's `action` event carries the act
  /// as its value, or in a record beside its data and its item. Every kind reads acts
  /// here, so that no handler of an act takes an event of another type.
  package var action: DescribedAction? {
    if let terminalAction {
      return DescribedAction(
        name: name, data: terminalAction.data, item: terminalAction.item)
    }
    guard name == "action" else {
      return nil
    }
    switch value {
    case .name(let text)?, .string(let text)?:
      return DescribedAction(name: text)
    case .record(let fields)?:
      let name: String
      switch fields["act"] {
      case .name(let text)?, .string(let text)?: name = text
      default: return nil
      }
      var item: String?
      if case .string(let text)? = fields["item"] {
        item = text
      }
      return DescribedAction(
        name: name, data: fields["value"], item: item, fields: fields)
    default:
      return nil
    }
  }

  /// An event called `name`, with its `value` if it has one.
  package init(name: String, value: DescriptionValue? = nil, isSecret: Bool = false) {
    self.name = name
    self.value = value
    self.isSecret = isSecret
  }

  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.name == rhs.name && lhs.value == rhs.value && lhs.isSecret == rhs.isSecret
  }
}

/// An act a person ran on a kind, with what came with it.
package struct DescribedAction: Sendable {
  /// The act's name.
  package var name: String

  /// The act's data, such as a sort's column and direction or the picked rows' ids.
  package var data: DescriptionValue?

  /// The row, menu or question the act ran on.
  package var item: String?

  /// The record of a scenario's `action` event, whole; empty for a terminal's act.
  package var fields: [String: DescriptionValue] = [:]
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
