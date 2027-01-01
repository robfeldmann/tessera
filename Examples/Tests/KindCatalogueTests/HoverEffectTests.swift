import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraCore
@testable import TesseraHarness
@testable import _KindCatalogue

/// `app` with the hover effect disabled for its whole page.
private final class HoverOff<App: Application>: Application {
  private let app: App
  var isFinished: Bool { app.isFinished }
  var body: some View { app.body.hoverEffectDisabled() }

  init(_ app: App) {
    self.app = app
  }

  func apply(_ event: InputEvent) { app.apply(event) }
}

/// The kinds that ask the terminal for the pointer's movements, inside
/// `hoverEffectDisabled(_:)`: they ask for none, and look the same wherever the pointer is.
@MainActor
struct HoverEffectTests {
  /// The kinds whose states in the catalogue are only read, so that only the app that drives
  /// the kind asks for movements.
  nonisolated private static let driven:
    [String: @MainActor (inout ApplicationRegistry) -> Void] = [
      "calendar": { register(InputPage.DrivenCalendar(), into: &$0) },
      "checklist": { register(WorkPage.DrivenChecklist(), into: &$0) },
      "diff": { register(TextPage.DrivenDiff(), into: &$0) },
      "image": { register(DataPage.DrivenImage(), into: &$0) },
      "menubar": { register(ListsPage.DrivenMenuBar(), into: &$0) },
      "otp": { register(InputPage.DrivenOneTimeCodeField(), into: &$0) },
      "picker": { register(ListsPage.DrivenSearchPanel(), into: &$0) },
      "slider": { register(InputPage.DrivenSlider(), into: &$0) },
      "split": { register(LayoutPage.DrivenSplit(), into: &$0) },
      "toast": { register(ChromePage.DrivenToast(), into: &$0) },
    ]
  private static let screen = TerminalSize(columns: 40, rows: 24)

  private static func register<App: Application>(
    _ app: App, into registry: inout ApplicationRegistry
  ) {
    registry.register("off", viewports: [.custom(screen)]) { HoverOff(app) }
  }

  private static func open(
    _ name: String, of registry: ApplicationRegistry, in size: TerminalSize,
    _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    try await registry.withHeadlessHost(
      name, at: .custom(size),
      terminal: TerminalProfile(colors: .truecolor, theme: .probe),
      body)
  }

  /// The cells to rest the pointer on, a few in each row of each view of the app `name` that
  /// follows the pointer; none when the app does not ask for movements.
  private static func cells(
    of name: String, of registry: ApplicationRegistry, in size: TerminalSize
  ) async throws -> [TerminalPosition] {
    var cells: Set<TerminalPosition> = []
    try await open(name, of: registry, in: size) { host in
      guard host.pointerTracking == .motion else {
        return
      }
      for node in host.diagnostics.nodes
      where !node.pointerInterest.isDisjoint(with: [.hover, .hoverWithin, .motion]) {
        guard let frame = node.frame.intersection(node.clip) else {
          continue
        }
        for row in 0..<frame.size.rows {
          for column in stride(from: 0, to: frame.size.columns, by: 6) {
            cells.insert(
              TerminalPosition(
                column: frame.origin.column + column, row: frame.origin.row + row))
          }
        }
      }
    }
    return cells.sorted { ($0.row, $0.column) < ($1.row, $1.column) }
  }

  /// Checks that the app `name` asks for no movements and that none of `cells` changes it.
  private static func expectStill(
    _ name: String, of registry: ApplicationRegistry, in size: TerminalSize,
    under cells: [TerminalPosition], as label: String
  ) async throws {
    try await open(name, of: registry, in: size) { host in
      #expect(host.pointerTracking != .motion, "\(label)")
      let still = host.screen.rows
      for cell in cells {
        try await host.send(.mouse(MouseEvent(kind: .move, position: cell)), queued: [])
        // A frame that wrote nothing is the one before it; reading each screen is slow.
        guard host.lastRecord?.cost.bytes != 0 else {
          continue
        }
        guard host.screen.rows == still else {
          Issue.record("\(label) changes under the pointer at \(cell)")
          return
        }
      }
    }
  }

  @Test(arguments: Set(Catalogue.states.map(\.kind)).sorted())
  func `no state of a kind follows the pointer where the effect is disabled`(
    kind: String
  ) async throws {
    let registry = Demos.registry()
    for state in Catalogue.states where state.kind == kind {
      let size = try GoldenTests.size(of: state, width: 40)
      let cells = try await Self.cells(of: state.appName, of: registry, in: size)
      guard !cells.isEmpty else {
        continue
      }
      let disabled = KindState(
        state.kind, state.name, at: state.instant, rows: size.rows,
        coversScreen: state.coversScreen
      ) { state.view().hoverEffectDisabled() }
      var off = ApplicationRegistry()
      KindStateApp.register(disabled, into: &off)
      try await Self.expectStill(
        state.appName, of: off, in: size, under: cells, as: state.appName)
    }
  }

  @Test(arguments: Self.driven.keys.sorted())
  func `no app that drives a kind follows the pointer where the effect is disabled`(
    kind: String
  ) async throws {
    let name = "kinds/\(kind)/driven"
    let cells = try await Self.cells(of: name, of: Demos.registry(), in: Self.screen)
    #expect(!cells.isEmpty, "\(name) asks for no movements, so it shows nothing here")
    var off = ApplicationRegistry()
    let register = try #require(Self.driven[kind])
    register(&off)
    try await Self.expectStill("off", of: off, in: Self.screen, under: cells, as: name)
  }

  @Test
  func `every kind that follows the pointer is checked`() async throws {
    let registry = Demos.registry()
    let names = try Set(registry.names())
    var unchecked: [String] = []
    for kind in Set(Catalogue.states.map(\.kind)).sorted() where Self.driven[kind] == nil
    {
      let name = "kinds/\(kind)/driven"
      guard names.contains(name),
        try await !Self.cells(of: name, of: registry, in: Self.screen).isEmpty
      else {
        continue
      }
      var isChecked = false
      for state in Catalogue.states where state.kind == kind && !isChecked {
        let size = try GoldenTests.size(of: state, width: 40)
        isChecked = try await !Self.cells(of: state.appName, of: registry, in: size)
          .isEmpty
      }
      if !isChecked {
        unchecked.append(kind)
      }
    }
    #expect(unchecked.isEmpty, "give these a line in `driven`")
  }
}
