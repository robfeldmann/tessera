import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The demos of the layout primitives: each renders at both its viewports, takes its keys, quits
/// on `q`, and keeps the invariants that hold for it.
@MainActor
struct PrimitiveDemoTests {
  nonisolated static let demos = [
    "flex", "foreach", "frame-padding", "stacks", "text", "text-truncation",
    "view-that-fits",
    "zstack",
  ]

  /// The rules a demo keeps with no help: every rule, except for the demos that overflow or clip
  /// on purpose, where a fixed frame or a bar is wider than what it was offered by design and so
  /// `measured-within-proposal` and `frame-inside-clip` would flag the demonstration itself.
  private static func rules(for demo: String) -> [CheckRule] {
    ["flex", "frame-padding"].contains(demo)
      ? [.noDirtyAfterPass, .siblingsDisjoint, .requirementsAggregate]
      : CheckRule.allCases
  }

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
        let violations = Checker.run(Self.rules(for: demo), on: host.projection)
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
    let keys: [String: Character] = [
      "flex": "w", "foreach": "r", "frame-padding": "a", "stacks": "s", "text": "n",
      "text-truncation": "m", "view-that-fits": "p", "zstack": "s",
    ]
    try await Demos.registry().withHeadlessHost(demo, at: .desktop) { host in
      let before = host.screenRows
      try await host.send(key(try #require(keys[demo])))
      #expect(host.screenRows != before, "\(demo)")
      #expect(host.projection.nodes.allSatisfy { !$0.needsLayout && !$0.needsRender })
      #expect(host.projection.pass == 1)
    }
  }

  // MARK: What each demo shows

  @Test
  func `the padding keys change the reserved cells from none to three on every edge`()
    async throws
  {
    try await Demos.registry().withHeadlessHost("frame-padding", at: .desktop) { host in
      // `+` and `-` step the uniform padding of the `pad` sample, which starts at one cell and
      // stops at zero and at three: 2n + 2 columns by 2n + 1 rows around `Go`.
      var sizes: [[Int?]] = []
      for pressed in ["+", "+", "+", "-"] {
        try await host.send(key(Character(pressed)))
        let padding = host.projection.nodes.first { $0.layout == "_PaddingLayout" }
        sizes.append([padding?.frame.columns, padding?.frame.rows])
      }
      expectNoDifference(sizes, [[6, 5], [8, 7], [8, 7], [6, 5]])
      for _ in 0..<5 {
        try await host.send(key("-"))
      }
      let none = host.projection.nodes.first { $0.layout == "_PaddingLayout" }
      expectNoDifference(
        none?.frame, Projection.Box(column: 0, row: 7, columns: 2, rows: 1))
    }
  }
}
