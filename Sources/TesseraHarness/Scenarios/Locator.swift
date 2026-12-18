/// `key=value` node selector: `type=Text id=root/index(1) text="Submit" nth=2`, or
/// `role=row label="Save"`.
///
/// A selector addresses nodes by meaning and is re-resolved against a fresh ``Projection`` at
/// every statement. Every key filters; `nth` then picks one match by zero-based position in tree
/// order. Without `nth` the selector must match exactly one node, and a selector that matches
/// nothing is an error, never an empty result.
package struct Locator: CustomStringConvertible, Equatable, Sendable {
  struct Failure: Error {
    var message: String
  }

  enum Resolution {
    case node(Projection.Node)
    case none
    case ambiguous([Projection.Node])
  }

  static let accepted = "type, layout, role, label, id, text, focused, focusable, nth"

  package var type: String?
  package var layout: String?
  package var role: String?
  package var label: String?
  package var id: String?
  package var text: String?

  /// `focused=true` keeps the node that holds focus, `focused=false` every other node.
  package var focused: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// `focusable=true` keeps the nodes whose view asks to be in the focus order.
  package var focusable: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  package var nth: Int?

  package var description: String {
    var terms: [String] = []
    if let type { terms.append("type=\(type)") }
    if let layout { terms.append("layout=\(layout)") }
    if let role { terms.append("role=\(role)") }
    if let label { terms.append("label=\"\(label)\"") }
    if let id { terms.append("id=\(id)") }
    if let text { terms.append("text=\"\(text)\"") }
    if let focused { terms.append("focused=\(focused)") }
    if let focusable { terms.append("focusable=\(focusable)") }
    if let nth { terms.append("nth=\(nth)") }
    return terms.joined(separator: " ")
  }

  static func parse(_ tokens: [String]) throws -> Self {
    var locator = Self()
    for token in tokens {
      guard let equals = token.firstIndex(of: "=") else {
        throw Failure(
          message: "locator term `\(token)` is not key=value; accepted keys: \(accepted)")
      }
      let key = String(token[..<equals])
      let value = String(token[token.index(after: equals)...])
      // An empty `text=` would match every leaf that shows anything, and an empty `type=`,
      // `layout=`, `role=`, `label=`, or `id=` nothing at all; either is a mistake in the
      // scenario, not a query.
      if value.isEmpty, ["type", "layout", "role", "label", "id", "text"].contains(key) {
        throw Failure(message: "locator key `\(key)` needs a value that is not empty")
      }
      switch key {
      case "type": locator.type = value
      case "layout": locator.layout = value
      case "role": locator.role = value
      case "label": locator.label = value
      case "id": locator.id = value
      case "text": locator.text = value
      case "focused", "focusable":
        guard let flag = Bool(value) else {
          throw Failure(message: "\(key) must be `true` or `false`, got `\(value)`")
        }
        if key == "focused" {
          locator.focused = flag
        } else {
          locator.focusable = flag
        }
      case "nth":
        guard let nth = Int(value), nth >= 0 else {
          throw Failure(message: "nth must be a non-negative integer, got `\(value)`")
        }
        locator.nth = nth
      default:
        throw Failure(message: "unknown locator key `\(key)`; accepted: \(accepted)")
      }
    }
    return locator
  }

  /// The identity path component that names a node by what the app wrote: `explicit(X)` for a
  /// `.id(X)` modifier and `id(X)` for a `ForEach` key. `nil` for a positional component such as
  /// `index(2)`.
  static func userID(ofPath path: String) -> String? {
    guard let last = path.split(separator: "/", omittingEmptySubsequences: true).last
    else {
      return nil
    }
    for prefix in ["explicit(", "id("] where last.hasPrefix(prefix) && last.hasSuffix(")")
    {
      return String(last.dropFirst(prefix.count).dropLast())
    }
    return nil
  }

  /// Re-resolves against a fresh projection.
  ///
  /// - `type` is the short type name (`Text`, `_LayoutContainer`), `layout` the short name of a
  ///   `_LayoutContainer`'s algorithm (`_FrameLayout`, `_PaddingLayout`).
  /// - `role` is the node's role exactly: a described view's (`row`, `rule`), or one derived
  ///   from the type of any other (`text`), or for an app's own `Layout` from the layout's
  ///   type (`myGrid`). The library's view lists, modifiers, `frame`, and `padding` have
  ///   none. `label` is the node's label exactly: a described view's, or for a `Text` that
  ///   is not described the text it shows.
  /// - `id` is a node's full identity path, or the id the app gave it: the `X` of `.id(X)` or of
  ///   a `ForEach` key.
  /// - `text` is a substring of the text the node's own cells show, so a container has none and
  ///   text that another node paints over does not match: `text="atus"` finds `status` under
  ///   `OK`, whose own cells show only `atus`, and `text="OKatus"` finds nothing.
  /// - `focused` and `focusable` are `true` or `false`: whether the node's view holds focus,
  ///   and whether it asks to be in the focus order.
  ///
  /// A part of a view, a tab or a table row, is matched by its own role and label like a
  /// node: `role=tab label=Logs`. Its `type` is `part`, and it takes no focus.
  ///
  /// With `isCandidate`, only the nodes it accepts are matched, so `nth` counts among them.
  func resolve(
    in projection: Projection,
    where isCandidate: (Projection.Node) -> Bool = { _ in true }
  ) -> Resolution {
    let matches = (projection.nodes + projection.parts).filter { node in
      if !isCandidate(node) {
        return false
      }
      if let type, node.type != type {
        return false
      }
      if let layout, node.layout != layout {
        return false
      }
      if let role, node.role != role {
        return false
      }
      if let label, node.label != label {
        return false
      }
      if let id, node.path != id, Self.userID(ofPath: node.path) != id {
        return false
      }
      if let text, node.text?.contains(text) != true {
        return false
      }
      if let focused, node.focused != focused {
        return false
      }
      if let focusable, node.focusable != focusable {
        return false
      }
      return true
    }
    if let nth {
      return nth < matches.count ? .node(matches[nth]) : .none
    }
    switch matches.count {
    case 0: return .none
    case 1: return .node(matches[0])
    default: return .ambiguous(matches)
    }
  }
}
