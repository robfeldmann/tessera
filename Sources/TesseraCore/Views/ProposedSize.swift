/// A height a view is given, not only offered: a column shares it out among its children that
/// grow or are justified, and any other view may ignore it.
///
/// What stands between the giver and the column, such as a padding, passes it on.
package struct GivenHeight: Hashable, Sendable {
  /// Who gives the height, which decides whether a column takes all of it.
  package enum Giver: Hashable, Sendable {
    /// A frame, which aligns a column that has nothing to share the height out among.
    case frame
    /// A pane of a split. A column in it is as tall as the pane, and taller where its
    /// children need more, which the pane scrolls.
    case pane
    /// A row that stretches its children, or a column its child grows in. A column in it
    /// takes the whole height.
    case stack
  }

  package var rows: Int
  package var giver: Giver

  package init(rows: Int, by giver: Giver) {
    self.rows = rows
    self.giver = giver
  }

  /// What a frame with the least height `rows` gives when it is given `outer` itself: the
  /// greater of the two.
  package static func least(_ rows: Int?, within outer: Self?) -> Self? {
    guard let rows, rows > outer?.rows ?? -1 else {
      return outer
    }
    return Self(rows: rows, by: .frame)
  }

  /// This height, at most `rows`.
  package func capped(to rows: Int?) -> Self {
    Self(rows: rows.map { min(self.rows, $0) } ?? self.rows, by: giver)
  }

  func inset(rows: Int) -> Self {
    Self(rows: max(self.rows - rows, 0), by: giver)
  }
}

/// The size offered to a leaf during layout. `nil` means unconstrained.
public struct ProposedSize: Hashable, Sendable {
  public static let unspecified = Self(width: nil, height: nil)

  public var width: Int?
  public var height: Int?

  /// The height the view is given to fill, `nil` when a height is only offered to it.
  package var givenHeight: GivenHeight?

  public init(width: Int?, height: Int?) {
    self.width = width
    self.height = height
  }

  package init(width: Int?, height: Int?, givenHeight: GivenHeight?) {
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
      givenHeight: givenHeight?.inset(rows: rows))
  }
}
