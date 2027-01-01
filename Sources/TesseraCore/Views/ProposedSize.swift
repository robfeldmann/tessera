import TesseraTerminalCore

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
  /// The rows the least height of the nearest frame comes to when it is a fraction. `rows`
  /// can be more, given by what stands around the frame.
  package var leastRows: Int?

  package init(rows: Int, by giver: Giver) {
    self.rows = rows
    self.giver = giver
  }

  /// What a frame with the least height `rows` gives when it is given `outer` itself: the
  /// greater of the two. A frame whose least height `isFraction` says what it comes to.
  package static func least(
    _ rows: Int?, isFraction: Bool = false, within outer: Self?
  ) -> Self? {
    var given = outer
    if let rows, rows > outer?.rows ?? -1 {
      given = Self(rows: rows, by: .frame)
    }
    if isFraction {
      given?.leastRows = rows
    }
    return given
  }

  /// This height, at most `rows`.
  package func capped(to rows: Int?) -> Self {
    guard let rows else {
      return self
    }
    var capped = self
    capped.rows = min(self.rows, rows)
    capped.leastRows = leastRows.map { min($0, rows) }
    return capped
  }

  /// This height less `rows`.
  package func inset(rows: Int) -> Self {
    var inset = self
    inset.rows = max(self.rows - rows, 0)
    inset.leastRows = leastRows.map { max($0 - rows, 0) }
    return inset
  }
}

/// The lengths a view's fractions are of, `nil` along an axis that has none, where a fraction
/// bounds nothing.
package struct FractionBase: Hashable, Sendable {
  package static let none = Self(width: nil, height: nil)

  package var width: Int?
  package var height: Int?

  package init(width: Int?, height: Int?) {
    self.width = width
    self.height = height
  }
}

/// The size offered to a leaf during layout. `nil` means unconstrained.
public struct ProposedSize: Hashable, Sendable {
  public static let unspecified = Self(width: nil, height: nil)

  public var width: Int? {
    didSet { separateBase = nil }
  }
  public var height: Int? {
    didSet { separateBase = nil }
  }

  /// The height the view is given to fill, `nil` when a height is only offered to it.
  package var givenHeight: GivenHeight?

  /// The lengths a fraction is of, when they are not those offered. A copy whose width or
  /// height is set is another offer, so it has none until it is given one.
  private var separateBase: FractionBase?

  /// The lengths a fraction, such as a `frame` bound, is of: those offered, unless a layout
  /// says otherwise.
  ///
  /// A layout that measures a view, takes the size the view answers with, and places the
  /// view in it offers it that size, no longer the room the fraction was of. It passes on
  /// the room as the base, so the fraction comes to the same length both times.
  package var fractionBase: FractionBase {
    get { separateBase ?? FractionBase(width: width, height: height) }
    set {
      separateBase =
        newValue == FractionBase(width: width, height: height) ? nil : newValue
    }
  }

  /// Whether a fraction is of other lengths than those offered.
  package var hasSeparateBase: Bool {
    separateBase != nil
  }

  /// This offer with no height, neither offered nor for a fraction to be of.
  package var withoutHeight: Self {
    Self(
      width: width, height: nil,
      base: FractionBase(width: fractionBase.width, height: nil))
  }

  public init(width: Int?, height: Int?) {
    self.width = width
    self.height = height
  }

  /// `base` is `nil` for the lengths offered.
  package init(
    width: Int?, height: Int?, givenHeight: GivenHeight? = nil, base: FractionBase?
  ) {
    self.init(width: width, height: height)
    self.givenHeight = givenHeight
    separateBase = base
  }

  /// This offer with another height, and the same lengths for a fraction if they were not
  /// those offered.
  package func with(height: Int?) -> Self {
    Self(width: width, height: height, givenHeight: givenHeight, base: separateBase)
  }

  /// This offer as a layout that was placed in `size` passes it on: the cells it has, with
  /// the same height given and the same lengths for a fraction.
  package func placed(in size: TerminalSize) -> Self {
    Self(
      width: size.columns, height: size.rows, givenHeight: givenHeight, base: fractionBase
    )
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
      givenHeight: givenHeight?.inset(rows: rows),
      base: separateBase.map {
        FractionBase(
          width: left(of: $0.width, less: columns),
          height: left(of: $0.height, less: rows))
      })
  }
}
