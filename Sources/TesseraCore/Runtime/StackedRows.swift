/// A described view that only arranges what it holds, as a stack does. The rows it holds are
/// laid out as columns where it stands in such a subtree; those inside any other described
/// view, the parts of one label or control, stay rows.
package protocol _ArrangingView: View {}

private enum StacksRowsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the rows here lay their children out as columns, as a footer too narrow for its
  /// buttons in a row asks. The graph ends it at a described view that is no
  /// ``_ArrangingView``.
  package var stacksRows: Bool {
    get { self[StacksRowsKey.self] }
    set { self[StacksRowsKey.self] = newValue }
  }
}
