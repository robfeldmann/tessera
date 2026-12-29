/// Where a `Text` cuts the last row it shows when its rows do not all fit, and so where it
/// draws the truncation mark.
public enum TruncationMode: Equatable, Sendable {
  /// Keeps the leading cells that fit and draws no mark.
  case clip

  /// Draws the mark in the first cell and keeps the trailing cells.
  case head

  /// Keeps the leading cells up to half the row, draws the mark, and fills the cells after it
  /// with the trailing cells. A cell the leading side cannot use, because a wide grapheme
  /// does not fit in it, goes to the trailing side.
  case middle

  /// Keeps the leading cells and draws the mark in the last cell.
  case tail
}

private enum LineLimitKey: EnvironmentKey {
  static let defaultValue: Int? = nil
}

private enum TruncationModeKey: EnvironmentKey {
  static let defaultValue = TruncationMode.tail
}

extension EnvironmentValues {
  /// The most rows a `Text` shows, or `nil` for every row it needs.
  ///
  /// A finite height bounds the rows too; the smaller bound wins. When the wrapped rows
  /// exceed it, the last row shown holds the rest of its source line, cut with the
  /// truncation mark where the truncation mode says. A tail cut inside a word ends after
  /// the whole word before it where it can, and the spaces beside the mark are dropped;
  /// the mark takes the style of the text it cuts.
  ///
  /// - Precondition: The limit is `nil` or at least 1.
  public var lineLimit: Int? {
    get { self[LineLimitKey.self] }
    set {
      if let newValue {
        precondition(newValue >= 1, "A line limit must be at least 1.")
      }
      self[LineLimitKey.self] = newValue
    }
  }

  /// Where a `Text` cuts the last row it shows when rows are hidden. The default is
  /// ``TruncationMode/tail``.
  public var truncationMode: TruncationMode {
    get { self[TruncationModeKey.self] }
    set { self[TruncationModeKey.self] = newValue }
  }
}

extension View {
  /// Limits every `Text` in this view to `limit` rows, or lifts the limit with `nil`.
  ///
  /// - Precondition: `limit` is `nil` or at least 1.
  public func lineLimit(_ limit: Int?) -> some View {
    environment(\.lineLimit, limit)
  }

  /// Sets where every `Text` in this view cuts the last row it shows when rows are hidden.
  public func truncationMode(_ mode: TruncationMode) -> some View {
    environment(\.truncationMode, mode)
  }
}
