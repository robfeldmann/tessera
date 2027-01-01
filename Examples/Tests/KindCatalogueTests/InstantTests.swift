import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraCore
@testable import TesseraHarness
@testable import _KindCatalogue

/// Says how long it has been since it appeared, at each beat of 80ms.
struct Age: StatefulView {
  var viewState: Duration?
  var viewDescription: ViewDescription { ViewDescription(role: "label", label: "age") }
  var body: some View {
    EnvironmentReader { environment in
      Text(
        "\(Int((environment.now - (viewState ?? environment.now)) / .milliseconds(1)))ms")
    }
  }

  func reconcile(
    _ appeared: inout Duration?, isFocused: Bool, in environment: EnvironmentValues
  ) {
    appeared = appeared ?? environment.now
  }

  func tickRequirement(state: Duration?, in environment: EnvironmentValues)
    -> TickRequirement
  {
    .every(.milliseconds(80))
  }
}

/// A catalogue state that is read at an instant on the views' clock.
@MainActor
struct InstantTests {
  @Test
  func `a state at an instant draws what its view showed at its last beat by then`()
    async throws
  {
    let state = KindState("elapsed", "later", at: .milliseconds(250)) { Age() }
    var registry = ApplicationRegistry()
    KindStateApp.register(state, into: &registry)

    try await registry.withHeadlessHost(state.appName, at: .mobile) { host in
      expectNoDifference(Array(host.screenRows.dropTrailingEmptyRows()), ["240ms"])
    }
    let picture = try await ScenarioPlayer.picture(
      of: state.appName, at: .mobile, registry: registry)
    expectNoDifference(Array(picture.rows), ["240ms"])
  }
}
