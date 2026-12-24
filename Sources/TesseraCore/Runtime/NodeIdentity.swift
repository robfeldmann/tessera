/// A stable, human-readable path to a node in a ``ViewGraph``.
public struct NodeIdentity: CustomStringConvertible, Hashable, Sendable {
  /// The root node identity.
  public static let root = Self(components: ["root"])

  /// The components joined with slashes.
  private let path: String

  /// What tells apart two paths that read alike because a component holds a slash.
  private let components: [String]

  /// The slash-delimited structural path from the root.
  public var description: String {
    path
  }

  package init(components: [String]) {
    self.init(path: components.joined(separator: "/"), components: components)
  }

  private init(path: String, components: [String]) {
    self.path = path
    self.components = components
  }

  package func appending(_ component: String) -> Self {
    Self(path: "\(path)/\(component)", components: components + [component])
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(path)
  }

  /// Whether `other` is this identity or lies below it.
  package func isPrefix(of other: Self) -> Bool {
    other.components.starts(with: components)
  }
}
