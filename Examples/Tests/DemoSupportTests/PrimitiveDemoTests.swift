import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The demos of the layout primitives: each renders at both its viewports, takes its keys, quits
/// on `q`, and keeps every invariant.
@MainActor
struct PrimitiveDemoTests {
  nonisolated static let demos = ["view-that-fits", "zstack"]

  private func key(_ character: Character) -> InputEvent {
    .key(Key(code: .character(character)))
  }

  @Test(arguments: Self.demos)
  func `a demo renders at each viewport it declares and passes its rules`(demo: String)
    async throws
  {
    let registry = Demos.registry()
    let entry = try registry.entry(named: demo)

    #expect(entry.viewports == [.desktop, .mobile])
    for viewport in entry.viewports {
      try await registry.withHeadlessHost(demo, at: viewport) { host in
        #expect(host.screenRows.contains { !$0.isEmpty }, "\(demo) at \(viewport.name)")
        let violations = Checker.run(CheckRule.allCases, on: host.projection)
        #expect(
          violations.isEmpty, "\(demo) at \(viewport.name): \(violations.map(\.text))")
      }
    }
  }

  @Test(arguments: Self.demos)
  func `a demo fits the minimum it declares and its mobile height is its natural height`(
    demo: String
  ) async throws {
    let registry = Demos.registry()
    let minimum = try #require(try registry.entry(named: demo).minimum)

    try await registry.withHeadlessHost(demo, at: .mobile) { host in
      #expect(host.size.columns == 40)
      #expect(
        host.size.rows == minimum.rows, "\(demo)'s natural height is its minimum rows")
      #expect(minimum.columns == 40)
    }
  }

  @Test(arguments: Self.demos)
  func `q finishes a demo and a modified q does not`(demo: String) async throws {
    try await Demos.registry().withHeadlessHost(demo, at: .desktop) { host in
      try await host.send(.key(Key(code: .character("q"), modifiers: .control)))
      #expect(!host.isFinished)
      try await host.send(key("q"))
      #expect(host.isFinished)
    }
  }

  @Test(arguments: Self.demos)
  func `a demo's key changes its screen and leaves no node dirty`(demo: String)
    async throws
  {
    let keys: [String: Character] = ["view-that-fits": "p", "zstack": "s"]
    try await Demos.registry().withHeadlessHost(demo, at: .desktop) { host in
      let before = host.screenRows
      try await host.send(key(try #require(keys[demo])))
      #expect(host.screenRows != before, "\(demo)")
      #expect(host.projection.nodes.allSatisfy { !$0.needsLayout && !$0.needsRender })
      #expect(host.projection.pass == 1)
    }
  }
}
