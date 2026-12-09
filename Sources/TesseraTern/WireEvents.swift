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
  /// The described event a wire event stands for: its name is the event's (`ev`), and its
  /// value the record of its other fields, without the surface (`sf`) and the node (`id`) that
  /// route it, or none when it has no other field.
  package init(wire event: Event) {
    guard case .object(var fields) = event.json else {
      self.init(name: "")
      return
    }
    let name: String
    if case .string(let ev)? = fields.removeValue(forKey: "ev") {
      name = ev
    } else {
      name = ""
    }
    fields["sf"] = nil
    fields["id"] = nil
    self.init(
      name: name, value: fields.isEmpty ? nil : DescriptionValue(json: .object(fields)))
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
