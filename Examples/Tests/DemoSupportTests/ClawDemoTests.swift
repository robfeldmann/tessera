import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

struct ClawDemoTests {
  @Test
  func `every toy has a name of its own and fits the box it is drawn in`() {
    #expect(Set(Toy.all.map(\.id)).count == Toy.all.count)
    for toy in Toy.all {
      for (shape, columns, rows) in [(toy.large, 13, 6), (toy.small, 7, 3)] {
        let lines = shape.outline.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines.count <= rows, "\(toy.name)")
        #expect(lines.allSatisfy { $0.count <= columns }, "\(toy.name)")
      }
    }
  }

  /// Toys that slip or stick would otherwise leave a shelf that can never be filled.
  @Test
  @MainActor
  func `every toy can be won`() async throws {
    try await Demos.registry().withHeadlessHost("claw", at: .desktop) { host in
      try await host.send(.key(Key(code: .enter)))
      for _ in Toy.all.dropFirst() {
        try await host.send(.key(Key(code: .character("l"))))
        // The second try holds whatever the first one did.
        for _ in 0..<2 where !host.screenRows.contains(where: { $0.contains("Keep") }) {
          for key: Character in ["c", "y", "g"] {
            try await host.send(.key(Key(code: .character(key))))
          }
          // Second by second, since the toast of a stuck claw starts its time when shown.
          for _ in 0..<15 { try await host.advance(to: host.time + .seconds(1)) }
        }
        try await host.send(.key(Key(code: .enter)))
      }
      try await host.send(.key(Key(code: .character("p"))))
      #expect(host.screenRows.contains { $0.contains("Prizes  5 of 5") })
    }
  }
}
