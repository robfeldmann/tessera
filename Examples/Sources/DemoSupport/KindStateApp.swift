import KindCatalogue
import Tessera
@_spi(Kinds) import TesseraHarness

/// One state of the kind catalogue as an app: the state's view and nothing else, quitting
/// on `q`.
final class KindStateApp: Application {
  /// The state the app shows.
  let state: KindState
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  var body: some View {
    state.view()
  }

  /// The app showing `state`.
  init(_ state: KindState) {
    self.state = state
  }

  /// The viewport a state is checked at: 40 columns at its natural height, or at its fixed
  /// rows for a state that fills any height.
  static func viewport(for state: KindState) -> Viewport {
    state.rows.map { .custom(TerminalSize(columns: 40, rows: $0)) } ?? .mobile
  }

  /// Registers `state` under its ``KindState/appName``, read at its instant.
  @MainActor
  static func register(_ state: KindState, into registry: inout ApplicationRegistry) {
    registry.register(
      state.appName, at: state.instant, viewports: [viewport(for: state)]
    ) {
      KindStateApp(state)
    }
  }

  /// Registers every state of the catalogue as `kinds/<kind>/<state>`.
  @MainActor
  static func registerCatalogue(into registry: inout ApplicationRegistry) {
    for state in Catalogue.states {
      register(state, into: &registry)
    }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, isQuitKey(key) {
      quitRequested = true
    }
  }
}
