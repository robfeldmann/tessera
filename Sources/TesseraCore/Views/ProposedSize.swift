/// The size offered to a leaf during layout. `nil` means unconstrained.
public struct ProposedSize: Hashable, Sendable {
  public static let unspecified = Self(width: nil, height: nil)

  public var width: Int?
  public var height: Int?

  /// The rows the view is given to fill, `nil` when a height is only offered to it.
  ///
  /// A frame that sets a height gives it to the view it holds. A column shares out what it
  /// is given among its children that grow; any other view may ignore it.
  package var givenHeight: Int?

  public init(width: Int?, height: Int?) {
    self.width = width
    self.height = height
  }

  package init(width: Int?, height: Int?, givenHeight: Int?) {
    self.init(width: width, height: height)
    self.givenHeight = givenHeight
  }

  /// What is left inside an edge that takes `columns` and `rows` of the size.
  ///
  /// A view offered no cells answers with its least size, so an edge that leaves its content
  /// nothing offers it one cell, and passes on 0 only when it was offered 0.
  package func inset(columns: Int, rows: Int) -> Self {
    func left(of offered: Int?, less edge: Int) -> Int? {
      offered.map { $0 > 0 ? max($0 - edge, 1) : 0 }
    }
    return Self(
      width: left(of: width, less: columns), height: left(of: height, less: rows),
      givenHeight: givenHeight.map { max($0 - rows, 0) })
  }
}
