/// What a described view is, for a surface that draws its kinds itself.
///
/// A description is neutral: its role and prop names are the view's own vocabulary, and its
/// values are typed (a width is a count of cells, text is a list of spans), never a wire
/// encoding. An emitter for one protocol reads it and spells it in that protocol's terms, so a
/// second emitter for another protocol can read the same value. A view's slots and children
/// are not part of its description: ``ViewGraph/describedNodes()`` finds them.
package struct ViewDescription: Equatable, Sendable {
  /// The kind of thing the view is, such as `row`, `rule`, or `button`.
  package var role: String

  /// The name a person reads for the view, such as a button's title; `nil` when it has none.
  package var label: String?

  /// The view's parameters, under the names it gives them.
  package var props: [String: DescriptionValue]

  /// Describes a view as `role`, with an optional `label` and its `props`.
  package init(
    role: String,
    label: String? = nil,
    props: [String: DescriptionValue] = [:]
  ) {
    self.role = role
    self.label = label
    self.props = props
  }
}

/// A typed value of a description's prop.
package enum DescriptionValue: Equatable, Sendable {
  /// A flag.
  case bool(Bool)
  /// A count of terminal cells: a width, a height, a gap.
  case cells(Int)
  /// A count or an index that is not a measure of cells.
  case integer(Int)
  /// Several values, in the order the view gave them.
  case list([Self])
  /// One of the view's own named options, spelled as its Swift case: an alignment's `top`, a
  /// tone's `warning`.
  case name(String)
  /// A fractional number, such as a progress between 0 and 1.
  case number(Double)
  /// Named fields, each with its value: a column's title and width, a tree node's label and
  /// children. A field that is absent has no entry.
  case record([String: Self])
  /// Text as styled runs.
  case spans([TextSpan])
  /// A plain string that is not text a person reads as content: an identifier, a URL.
  case string(String)
}

/// A view that gives a description of itself to a described surface.
///
/// A described view still draws itself into cells through its `body`. The walk that builds
/// the described tree reads ``viewDescription`` instead and never sends the view's own cells:
/// it continues into the view only through the ``Slot`` markers its body places, or, for a
/// structural view such as a stack, through the children it holds.
package protocol DescribedView: View {
  /// What this view is.
  var viewDescription: ViewDescription { get }

  /// Takes a described event the view's node was sent, and says whether it did.
  ///
  /// This is the one place a kind changes the app's state: it writes through the app's
  /// ``Binding`` or calls the app's closure, as the kind's controlled contract says, and
  /// answers ``EventDisposition/handled``. A kind's key and pointer handlers in cells only
  /// translate input into described events and pass them here, so a surface that sends
  /// events itself reaches the same code. An event the kind does not take, by name or by
  /// value, is answered ``EventDisposition/ignored`` and changes nothing.
  func receive(_ event: DescribedEvent) -> EventDisposition
}

extension DescribedView {
  /// A view that takes no event, such as a stack.
  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}
