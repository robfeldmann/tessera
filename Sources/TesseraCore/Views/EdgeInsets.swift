/// Nonnegative terminal-cell insets around a child view.
public struct EdgeInsets: Equatable, Sendable {
  /// No cells on any edge.
  public static let zero = Self(0)

  public let top: Int
  public let leading: Int
  public let bottom: Int
  public let trailing: Int

  public init(top: Int, leading: Int, bottom: Int, trailing: Int) {
    precondition(top >= 0, "EdgeInsets.top must be nonnegative.")
    precondition(leading >= 0, "EdgeInsets.leading must be nonnegative.")
    precondition(bottom >= 0, "EdgeInsets.bottom must be nonnegative.")
    precondition(trailing >= 0, "EdgeInsets.trailing must be nonnegative.")
    self.top = top
    self.leading = leading
    self.bottom = bottom
    self.trailing = trailing
  }

  public init(_ all: Int) {
    self.init(top: all, leading: all, bottom: all, trailing: all)
  }
}
