import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

@MainActor
struct ScrollDemoTests {
  private func press(_ character: Character) -> InputEvent {
    .key(Key(code: .character(character)))
  }

  @Test
  func `a step's key marks it and counts it in the head`() async throws {
    for viewport in ScrollDemo.viewports {
      try await Demos.registry().withHeadlessHost("scroll", at: viewport) { host in
        try await host.send(press("n"))
        #expect(host.screenRows[0].hasSuffix("running · 1 of 4 done"))
        #expect(host.screenRows[1].hasPrefix("[x] 1 Announce the window"))
      }
    }
  }

  @Test
  func `the thousand-row fixture's trail holds a thousand rows`() async throws {
    let registry = Demos.registry()
    try await registry.withHeadlessHost("scroll/1000-rows", at: .desktop) { host in
      let trail = host.projection.nodes.first { $0.path.hasSuffix("explicit(trail)") }
      #expect(trail?.state?["content"] == "1000")
      #expect(trail?.state?["viewport"] == "5")
    }
  }

  @Test
  func `the five-row fixture's trail fits its viewport`() async throws {
    let registry = Demos.registry()
    try await registry.withHeadlessHost("scroll/5-rows", at: .desktop) { host in
      let trail = host.projection.nodes.first { $0.path.hasSuffix("explicit(trail)") }
      #expect(trail?.state?["content"] == "5")
      #expect(trail?.state?["viewport"] == "5")
    }
  }
}
