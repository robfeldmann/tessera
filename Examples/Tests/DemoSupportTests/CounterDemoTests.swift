import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import Tessera
import Testing
import _KindCatalogue

@testable import DemoSupport
@testable import TesseraHarness

@MainActor
struct CounterDemoTests {
  private let plus = InputEvent.key(Key(code: .character("+")))

  @Test
  func `the counter renders at desktop`() async throws {
    try await Demos.registry().withHeadlessHost("counter", at: .desktop) { host in
      #expect(host.size == TerminalSize(columns: 80, rows: 24))
      assertInlineSnapshot(of: host.screenRows.joined(separator: "\n"), as: .lines) {
        """
        Counter
        ────────────────────────────────────────────────────────────────────────────────
        Count                                                                          0
        ────────────────────────────────────────────────────────────────────────────────
        + up   - down   0 reset   q quit



















        """
      }
    }
  }

  @Test
  func `the counter renders at mobile in the rows its content needs`() async throws {
    try await Demos.registry().withHeadlessHost("counter", at: .mobile) { host in
      #expect(host.size == TerminalSize(columns: 40, rows: 5))
      assertInlineSnapshot(of: host.screenRows.joined(separator: "\n"), as: .lines) {
        """
        Counter
        ────────────────────────────────────────
        Count                                  0
        ────────────────────────────────────────
        + up   - down   0 reset   q quit
        """
      }
    }
  }

  @Test
  func `plus and minus step the count and zero resets it`() async throws {
    try await Demos.registry().withHeadlessHost("counter", at: .mobile) { host in
      var counts: [String] = []
      try await host.send(plus)
      try await host.send(plus)
      counts.append(host.screenRows[2])
      try await host.send(.key(Key(code: .character("-"))))
      counts.append(host.screenRows[2])
      try await host.send(.key(Key(code: .character("0"))))
      counts.append(host.screenRows[2])
      assertInlineSnapshot(of: counts, as: .customDump) {
        """
        [
          [0]: "Count                                  2",
          [1]: "Count                                  1",
          [2]: "Count                                  0"
        ]
        """
      }
    }
  }

  @Test
  func `q finishes the demo and other keys do not`() async throws {
    try await Demos.registry().withHeadlessHost("counter", at: .desktop) { host in
      try await host.send(.key(Key(code: .character("x"))))
      try await host.send(.key(Key(code: .character("q"), modifiers: .control)))
      #expect(host.isFinished == false)
      try await host.send(.key(Key(code: .character("q"))))
      #expect(host.isFinished)
    }
  }

  @Test
  func `the fixture starts from its own state`() async throws {
    try await Demos.registry().withHeadlessHost("counter-high", at: .desktop) { host in
      #expect(host.screenRows[2].hasSuffix("12345"))
    }
  }

  /// The states of the catalogue are left out: `GoldenTests` draws each at its viewport's
  /// size, compares it with a golden, and requires that it draws something.
  @Test
  func `every registered demo renders at every viewport it declares`() async throws {
    let registry = Demos.registry()
    let states = Set(Catalogue.states.map(\.appName))
    for entry in try registry.checkedEntries() where !states.contains(entry.name) {
      for viewport in entry.viewports {
        try await registry.withHeadlessHost(entry.name, at: viewport) { host in
          let drawn = host.screenRows.contains { !$0.isEmpty }
          #expect(drawn, "\(entry.name) at \(viewport.name)")
        }
      }
    }
  }

  /// The catalogue's states, `kinds/<kind>/<state>`, the recordings a folder names,
  /// `replay/<recording>`, and the looks program's pages, `looks/<id>`, are left out: the
  /// catalogue's own tests, the folder's and the page list's hold their names.
  @Test
  func `the demo registry has no duplicate names`() throws {
    let names = try Demos.registry().names().filter {
      !$0.hasPrefix("kinds/") && !$0.hasPrefix("replay/") && !$0.hasPrefix("looks/")
    }

    expectNoDifference(
      names,
      [
        "aquarium", "bakery", "capsule", "capsule/2026", "cheese", "claw",
        "counter", "counter-high", "crew", "demos", "demos/test", "demos/test-broken",
        "demos/test-refused", "deploy-dashboard", "dinosaurs", "dollhouse", "elements",
        "elements/chrome",
        "elements/data", "elements/input", "elements/layout",
        "elements/lists",
        "elements/motion", "elements/text", "elements/work", "layout",
        "live-log", "live-log/error", "live-log/full", "live-log/loading",
        "live-log/lost", "live-log/running",
        "looks", "queue", "scroll", "scroll/1000-rows", "scroll/5-rows",
        "scroll/log",
        "scroll/sign-off", "second-draft", "settings", "snowman",
        "snowman/7", "split", "status-page",
        "tale", "text", "treehouse", "view-that-fits", "weather", "worlds",
        "zstack",
      ]
    )
  }
}
