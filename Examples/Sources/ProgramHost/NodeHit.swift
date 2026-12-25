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
      if let id = node(on: view.identity.description, among: known) {
        return id
      }
    }
    return nil
  }

  /// The innermost node of `known` on `path`, an identity.
  ///
  /// The views of a node's own body, such as the text of a button, stand for the node, and a
  /// node with a `key` has that for an id of its own besides the wire's. An id may itself read
  /// like a piece of a path, so the longest known one is taken where an id starts, and the
  /// search goes on behind it.
  private static func node(on path: String, among known: Set<String>) -> String? {
    var found: String?
    var rest = path[...]
    while let start = ["/id(", "/explicit("].compactMap({ rest.firstRange(of: $0) })
      .min(by: { $0.lowerBound < $1.lowerBound })
    {
      rest = rest[start.upperBound...]
      let end = rest.indices.last { index in
        rest[index] == ")" && ["/", nil].contains(rest[index...].dropFirst().first)
          && known.contains(String(rest[..<index]))
      }
      if let end {
        found = String(rest[..<end])
        rest = rest[end...]
      }
    }
    return found
  }
}
