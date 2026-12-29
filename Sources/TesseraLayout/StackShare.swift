import TesseraCore

/// How a child of a stack shares the stack's length, as `grow`, `shrink` and `basis` set
/// it.
package struct StackShare: Equatable, LayoutValueKey {
  /// The length a child starts from before the stack shares out what is left.
  package enum Basis: Equatable, Sendable {
    /// The child's own length.
    case automatic
    /// The child's own length, which it never gives up.
    case content
    /// This fraction of the stack's length, between 0 and 1.
    case fraction(Double)
  }

  package static let defaultValue = Self()

  /// The shares of the spare length the child takes.
  package var grow: Double
  /// Whether the child gives up length when the children do not fit: not when this is 0.
  package var shrink: Double
  /// The length the child starts from.
  package var basis: Basis

  /// Whether the child gives up length when the children do not fit.
  package var shrinks: Bool {
    shrink > 0 && basis != .content
  }

  package init(grow: Double = 0, shrink: Double = 1, basis: Basis = .automatic) {
    self.grow = grow
    self.shrink = shrink
    self.basis = basis
  }
}

/// Which bounds of a view's frame along each axis are fractions.
///
/// A fraction is of the view's parent, so a stack measures a child whose bound along the
/// stack is one at the stack's own length, and keeps that length as what the fraction is of
/// (``ProposedSize/fractionBase``) when it offers the child the size it measured. When it
/// cuts the child, the fraction is of the length it comes to the child's share in.
package struct FrameFractions: Equatable, LayoutValueKey {
  /// The fraction bounds along one axis.
  package struct Axis: Equatable {
    /// The least bound's fraction, when it is one.
    package var least: Double?
    /// The greatest bound's fraction, when it is one.
    package var greatest: Double?

    /// Whether the least or the greatest bound is a fraction.
    package var isFraction: Bool {
      least != nil || greatest != nil
    }

    package init(least: Double? = nil, greatest: Double? = nil) {
      self.least = least
      self.greatest = greatest
    }
  }

  package static let defaultValue = Self()

  package var width: Axis
  package var height: Axis

  package init(width: Axis = Axis(), height: Axis = Axis()) {
    self.width = width
    self.height = height
  }
}

/// The layout value that marks a view that scrolls its rows, which a stack short of rows
/// makes shorter than its content.
package enum ScrollsRowsKey: LayoutValueKey {
  package static let defaultValue = false
}

/// A fraction of a length, in whole cells.
package enum FractionLength {
  /// The cells `fraction` of a parent `length` cells long comes to.
  package static func cells(_ fraction: Double, of length: Int) -> Int {
    Int((min(max(fraction, 0), 1) * Double(length)).rounded(.down))
  }

  /// The least length of a parent in which `fraction` comes to `cells`, `cells` itself when
  /// it comes to less in every parent at least that long.
  ///
  /// A fraction's cells grow by at most one with each cell of the parent, so the length
  /// found comes to exactly `cells`.
  package static func length(of fraction: Double, comingTo cells: Int) -> Int {
    guard fraction > 0 else {
      return cells
    }
    var length = max(cells, Int((Double(cells) / min(fraction, 1)).rounded(.up)))
    while length > cells, self.cells(fraction, of: length - 1) >= cells {
      length -= 1
    }
    while self.cells(fraction, of: length) < cells {
      length += 1
    }
    return length
  }
}
