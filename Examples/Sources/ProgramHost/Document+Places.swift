import ReplayBench
import TernWire

extension Document {
  /// The ids of the nodes.
  var ids: Set<String> {
    var ids: Set<String> = []
    for region in regions {
      region.visit { ids.insert($0.id) }
    }
    return ids
  }

  /// The ids of the nodes that cards are placed beside, at their caret or on a side.
  var anchorIDs: Set<String> {
    var ids: Set<String> = []
    for region in regions {
      region.visit { node in
        guard case .object(let anchor)? = node.props["anchor"] else {
          return
        }
        for name in ["caret", "node"] {
          if case .string(let id)? = anchor[name] { ids.insert(id) }
        }
      }
    }
    return ids
  }

  /// The id of the field to draw the caret in; `nil` when no field takes text.
  ///
  /// The protocol leaves the keyboard's place to the terminal's own guess: every field sends
  /// where its caret is, and none says that it has the keys. The last field of the topmost
  /// region that has one is where a program puts its prompt or a dialog its entry.
  var caretID: String? {
    for name in ["layer", "dock", "main"] {
      var found: String?
      for region in regions where region.id == name {
        region.visit { node in
          if ["editor", "input"].contains(node.kind.rawValue),
            node.props["cursor"] != nil,
            node.props["readonly"] != .bool(true)
          {
            found = node.id
          }
        }
      }
      if let found {
        return found
      }
    }
    return nil
  }
}

extension Node {
  /// Calls `body` with this node and each one under it, in document order.
  fileprivate func visit(_ body: (Node) -> Void) {
    body(self)
    for child in children {
      child.visit(body)
    }
  }
}
