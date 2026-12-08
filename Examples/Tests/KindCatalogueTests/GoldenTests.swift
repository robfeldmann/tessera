import Foundation
import KindCatalogue
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// Every state of the catalogue drawn at 40, 80, and 120 columns against its committed
/// goldens, and checked against the harness's invariant rules at each width.
///
/// A state's goldens are `Examples/KindGoldens/<kind>/<state>/<width>.txt` and
/// `<width>.grid.txt`, the pair a scenario's `shot` writes. The height is the state's natural
/// height at that width, or its fixed rows for a state that fills any height. Set
/// `TESSERA_RECORD_GOLDENS=1` to write the goldens instead of comparing them.
@MainActor
struct GoldenTests {
  /// The widths every state is drawn at.
  nonisolated static let widths = [40, 80, 120]

  /// `Examples/KindGoldens`, found from this file's own path: three components up (the
  /// file, `KindCatalogueTests`, and `Tests`), split at either separator so a Windows path
  /// works.
  private static let goldens: String = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(3)
    return (parts + ["KindGoldens"]).joined(separator: "/")
  }()

  private static var record: Bool {
    ProcessInfo.processInfo.environment["TESSERA_RECORD_GOLDENS"] == "1"
  }

  /// The store of one state's goldens: the directory `<kind>/<state>`, one shot per width.
  ///
  /// A later axis, such as a colour tier or ASCII glyphs, names its shot `<width>-<axis>`
  /// beside today's, so no existing file is renamed.
  private static func store(for state: KindState) -> GoldenStore {
    GoldenStore(
      scenarioPath:
        "\(goldens)/\(state.kind)/\(state.name)\(ScenarioFiles.fileExtension)",
      record: record)
  }

  /// The size `state` is drawn at, `width` columns wide.
  static func size(of state: KindState, width: Int) throws -> TerminalSize {
    if let rows = state.rows {
      return TerminalSize(columns: width, rows: rows)
    }
    let natural = NaturalHeight.measure(KindStateApp(state), columns: width)
    try #require(
      !natural.fillsProposal,
      "\(state.appName) fills any height at \(width) columns; give it `rows:`")
    return TerminalSize(columns: width, rows: max(1, natural.rows))
  }

  private static func state(named name: String) throws -> KindState {
    try #require(Catalogue.states.first { $0.appName == name })
  }

  /// Whether `violation` is an error other than the fallback box's own overlap: the box
  /// lays its dashed frame over its heading and its content by design, so its parts are
  /// siblings that share cells.
  private static func isError(_ violation: Violation) -> Bool {
    violation.severity == CheckRule.Severity.error.rawValue
      && !(violation.rule == CheckRule.siblingsDisjoint.rawValue
        && violation.detail.hasSuffix("under _FallbackLayout"))
  }

  @Test(arguments: Catalogue.states.map(\.appName))
  func `a state matches its goldens at each width`(name: String) async throws {
    let state = try Self.state(named: name)
    let store = Self.store(for: state)
    let registry = Demos.registry()
    for width in Self.widths {
      let size = try Self.size(of: state, width: width)
      try await registry.withHeadlessHost(name, at: .custom(size)) { host in
        let outcome = store.check(shot: "\(width)", screen: host.screen)
        switch outcome {
        case .matches, .recorded:
          break
        case .drifted(let message, _, _), .unusable(let message), .failed(let message):
          Issue.record("\(name): \(message)")
        }
      }
    }
  }

  @Test(arguments: Catalogue.states.map(\.appName))
  func `a state keeps every invariant rule at each width`(name: String) async throws {
    let state = try Self.state(named: name)
    let registry = Demos.registry()
    for width in Self.widths {
      let size = try Self.size(of: state, width: width)
      try await registry.withHeadlessHost(name, at: .custom(size)) { host in
        let errors = Checker.run(CheckRule.allCases, on: host.projection).filter(
          Self.isError)
        #expect(errors.isEmpty, "\(name) at \(width) columns: \(errors.map(\.text))")
      }
    }
  }

  @Test
  func `a state is registered at 40 columns and quits on q`() async throws {
    let registry = Demos.registry()
    for state in Catalogue.states {
      let entry = try registry.entry(named: state.appName)
      #expect(entry.viewports == [KindStateApp.viewport(for: state)])
    }
    let first = try #require(Catalogue.states.first)
    try await registry.withHeadlessHost(first.appName, at: .desktop) { host in
      try await host.send(.key(Key(code: .character("q"))))
      #expect(host.isFinished)
    }
  }
}
