import ReplayBench
import TernWire

/// What a click on a node comes to: the answer of the nearest node around it that has one.
enum ClickAnswer: Equatable {
  /// The program is told that `act` was asked of the node `id`.
  case action(id: String, act: String)
  /// The disclosure of the node `id` turns to `collapsed`.
  case toggle(id: String, collapsed: Bool)

  /// The actions a terminal does itself, on the user's clipboard, browser or pictures, and
  /// does not tell the program of. The host does none of them.
  private static let ownActions: Set<String> = ["annotate", "copy", "open", "zoom"]

  /// The answer to a click on the node `id` of `document`; `nil` when no node from there up
  /// has one, or one on the way is disabled.
  init?(to id: String, in document: Document) {
    guard
      let path = document.regions.lazy.map({ $0.path(to: id) }).first(where: {
        !$0.isEmpty
      })
    else {
      return nil
    }
    for (index, node) in path.enumerated().reversed() {
      if case .bool(true)? = node.props["disabled"] {
        return nil
      }
      let child = path.indices.contains(index + 1) ? path[index + 1] : nil
      if let answer = Self.answer(of: node, clickedIn: child) {
        self = answer
        return
      }
    }
    return nil
  }

  private static func answer(of node: Node, clickedIn child: Node?) -> Self? {
    let toggled: Self? =
      if case .bool(true)? = node.props["collapsible"] {
        .toggle(id: node.id, collapsed: node.props["collapsed"] != .bool(true))
      } else {
        nil
      }
    if case .object(let actions)? = node.props["actions"],
      case .string(let act)? = actions["click"]
    {
      return act == "toggle"
        ? toggled : ownActions.contains(act) ? nil : .action(id: node.id, act: act)
    }
    if node.kind.rawValue == "button" {
      return .action(id: node.id, act: "click")
    }
    // A disclosure turns by its head, not by what it discloses.
    return child == nil || child?.id == node.headID ? toggled : nil
  }
}

extension Node {
  /// The id of the child that is this node's head.
  fileprivate var headID: String {
    if case .object(let head)? = props["head"], case .string(let id)? = head["id"] {
      return id
    }
    return "\(id).head"
  }

  /// The nodes from this one to its descendant `id`, both included; none when it has no
  /// such descendant.
  fileprivate func path(to id: String) -> [Node] {
    if self.id == id {
      return [self]
    }
    for child in children {
      let rest = child.path(to: id)
      if !rest.isEmpty {
        return [self] + rest
      }
    }
    return []
  }
}
