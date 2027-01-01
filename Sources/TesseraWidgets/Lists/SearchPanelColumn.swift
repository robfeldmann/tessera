import TesseraCore

/// A column of a ``SearchPanel``, in which a fact of every row stands.
///
/// ```swift
/// SearchPanel(items: recipes.map { recipe in
///   SearchPanelItem(recipe.name, value: recipe.id)
///     .facts("\(recipe.minutes) min", "\(recipe.serves)")
/// })
/// .columns {
///   SearchPanelColumn("Time").trailing()
///   SearchPanelColumn("Serves").trailing().priority(1)
/// }
/// ```
///
/// A column is as wide as its widest fact. When the panel has no room for all of them beside
/// the labels, it leaves out the one with the smallest ``priority(_:)`` first.
public struct SearchPanelColumn: Hashable, Sendable {
  private(set) var record: SearchPanelColumnRecord

  /// A column under `head`, with its facts at the left. An empty `head` shows none.
  public init(_ head: String) {
    record = SearchPanelColumnRecord(id: "", head: head)
  }

  /// The id of the column at `place`, by which a row's fact is found.
  static func id(at place: Int) -> String {
    "\(place + 1)"
  }

  /// This column with its facts at the right, as numbers stand.
  public func trailing(_ trailing: Bool = true) -> Self {
    // A format whose facts are sent as text, and stand at the right.
    setting(\.format, trailing ? .time : nil)
  }

  /// This column with `priority`: a narrow panel leaves out the column with the smallest one
  /// first, and one that has none last. Of columns with the same, the last goes first.
  public func priority(_ priority: Int) -> Self {
    setting(\.priority, priority)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<SearchPanelColumnRecord, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy.record[keyPath: keyPath] = value
    return copy
  }
}
