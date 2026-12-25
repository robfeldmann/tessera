import Tessera

/// Finds the node of the program under a cell.
///
/// Each view decoded from a node has the node's wire id for its identity, so the page laid out
/// once more tells where each node is. That costs a layout for a click, and nothing for a
/// frame.
@MainActor
enum NodeHit {
  /// The id of the topmost node of `page` at `position`, in a terminal of `size`.
  static func node(
    at position: TerminalPosition, in page: ProgramPage, size: TerminalSize
  ) -> String? {
    let graph = ViewGraph(root: { page }, size: size)
    graph.update()
    graph.layoutIfNeeded()
    let known = page.surface?.document.ids ?? []
    // The graph lists a view after those it is drawn over.
    let views = graph.diagnostics.nodes.lazy.reversed().filter { view in
      view.frame.contains(position) && view.clip.contains(position)
    }
    for view in views {
      if let id = ids(in: view.identity.description).first(where: known.contains) {
        return id
      }
    }
    return nil
  }

  /// The ids that views were given on `path`, an identity, the innermost first.
  ///
  /// The views of a node's own body, such as the text of a button, stand for the node, and a
  /// node with a `key` has that for an id of its own besides the wire's.
  private static func ids(in path: String) -> [String] {
    var ids: [String] = []
    var rest = path[...]
    while let start = ["/id(", "/explicit("].compactMap({
      rest.range(of: $0, options: .backwards)
    }).max(by: { $0.lowerBound < $1.lowerBound }) {
      let tail = rest[start.upperBound...]
      if let end = tail.range(of: ")/")?.lowerBound ?? tail.lastIndex(of: ")") {
        ids.append(String(tail[..<end]))
      }
      rest = rest[..<start.lowerBound]
    }
    return ids
  }
}
