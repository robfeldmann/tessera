import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

struct CheeseDemoTests {
  @Test
  func `every cheese is on the counter once, with a smell from 1 to 5`() {
    #expect(Set(Cheese.all.map(\.name)).count == Cheese.all.count)
    #expect(Cheese.all.map(\.id) == Array(Cheese.all.indices))
    #expect(Cheese.all.allSatisfy { (1...5).contains($0.smell) })
    #expect(Cheese.all.contains { $0.name == Cheese.forbidden })
  }

  @Test
  @MainActor
  func `q is text on the counter and quits from the board`() async throws {
    try await Demos.registry().withHeadlessHost("cheese", at: .desktop) { host in
      try await host.send(.key(Key(code: .character("q"))))
      #expect(!host.isFinished)
      // The first Escape clears the query, the second leaves the counter.
      try await host.send(.key(Key(code: .escape)))
      try await host.send(.key(Key(code: .escape)))
      #expect(!host.isFinished)
      try await host.send(.key(Key(code: .character("q"))))
      #expect(host.isFinished)
    }
  }
}
