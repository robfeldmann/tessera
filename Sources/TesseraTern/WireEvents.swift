import TernWire
import TesseraCore
import TesseraRuntime

/// Why a wire event reached no view.
package enum WireEventError: Error, Equatable {
  /// The graph could not deliver the event to the node that held its id.
  case delivery(EventDeliveryError)
  /// The event names an id the last frame sent did not hold, or a column the walk added.
  case unknownNode(String)
}

extension DescribedEvent {
  /// The described event a wire event stands for, the one a scenario's `event` statement
  /// sends for the same input. An event with a main field carries that field as its
  /// value: `select` and `activate` their item, `change` its value (or, for a check, its
  /// `checked`; with neither, or with an `item` or `on` saying what the value is of, the
  /// record below), `send` its text. An `action` is named by its action (`act`), so a
  /// button's click is `click`, and carries its data, its item, its `checked`, or the
  /// record of its form's values, the first it has. Any other event carries the record of
  /// its fields, without its name (`ev`) and the surface (`sf`) and the node (`id`) that
  /// route it, or no value when it has no other field. An `action` also keeps its data and
  /// its item apart, so that ``DescribedEvent/action`` can tell it from any other event.
  package init(wire event: Event) {
    switch event {
    case .action(let action):
      let value = action.value.map(DescriptionValue.init(json:))
      let checked = action.checked.map(DescriptionValue.bool)
      let values =
        action.values.isEmpty
        ? nil : DescriptionValue(json: .object(action.values))
      self.init(
        name: action.act,
        value: value ?? action.item.map(DescriptionValue.string) ?? checked ?? values)
      terminalAction = (value ?? checked ?? values, action.item)
    case .activate(let item):
      self.init(name: "activate", value: DescriptionValue(json: item.item))
    case .change(let change):
      let isAlone = change.item == nil && change.on == nil
      self.init(
        name: "change",
        value: (isAlone
          ? change.value.map(DescriptionValue.init(json:))
            ?? change.checked.map(DescriptionValue.bool) : nil)
          ?? Self.record(of: event))
    case .select(let item):
      self.init(name: "select", value: DescriptionValue(json: item.item))
    case .send(let send):
      self.init(name: "send", value: .string(send.text))
    default:
      var name = ""
      if case .object(let fields) = event.json, case .string(let ev)? = fields["ev"] {
        name = ev
      }
      self.init(name: name, value: Self.record(of: event))
    }
  }

  /// The record of `event`'s fields other than its name and the surface and node that
  /// route it, or `nil` when it has no other field.
  private static func record(of event: Event) -> DescriptionValue? {
    guard case .object(var fields) = event.json else {
      return nil
    }
    for routing in ["ev", "sf", "id"] {
      fields[routing] = nil
    }
    return fields.isEmpty ? nil : DescriptionValue(json: .object(fields))
  }
}

extension DescriptionValue {
  /// `json` as a description value: JSON's `null` is the name `null`.
  package init(json: JSONValue) {
    switch json {
    case .array(let items): self = .list(items.map(Self.init(json:)))
    case .bool(let flag): self = .bool(flag)
    case .integer(let count): self = .integer(count)
    case .null: self = .name("null")
    case .number(let number): self = .number(number)
    case .object(let object): self = .record(object.mapValues(Self.init(json:)))
    case .string(let text): self = .string(text)
    }
  }
}

extension SurfaceView {
  /// Delivers `event`, which the terminal sent for the node `node` of this surface,
  /// through the one event path to the graph node that held that id when this surface
  /// was sent.
  ///
  /// - Returns: Whether the node's view took the event.
  @discardableResult
  package func deliver(
    _ event: Event,
    to node: String,
    graph: ViewGraph,
    isolation: isolated any Actor
  ) throws(WireEventError) -> EventDisposition {
    guard let identity = identities[node] else {
      throw .unknownNode(node)
    }
    do {
      return try Step.deliver(
        DescribedEvent(wire: event), to: identity, graph: graph, isolation: isolation)
    } catch {
      throw .delivery(error)
    }
  }
}
