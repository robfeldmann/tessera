/// The sort of surface a view is shown on.
package enum SurfaceKind: Equatable, Sendable {
  /// A terminal Tessera draws into, cell by cell.
  case cells
  /// A surface that receives descriptions and draws the described views itself, laying out
  /// and animating them; Tessera draws only its cells nodes.
  case described
}

package enum _SurfaceKindKey: EnvironmentKey {
  package static let defaultValue = SurfaceKind.cells
}

extension EnvironmentValues {
  /// The sort of surface the view is shown on, so a view can leave to a described surface
  /// what it does itself, such as animating: a motion view asks for no ticks there.
  package var surfaceKind: SurfaceKind {
    get { self[_SurfaceKindKey.self] }
    set { self[_SurfaceKindKey.self] = newValue }
  }
}
