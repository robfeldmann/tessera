import Tessera
import Testing
import _KindCatalogue

@testable import DemoSupport
@testable import TesseraHarness

/// The catalogue's states of the lists group that draw a menu open, against the keys of the
/// app that shows them.
@MainActor
struct ListsQuitTests {
  private let quit = InputEvent.key(Key(code: .character("q")))

  @Test
  func
    `every state of a menu bar takes no key, so q quits the catalogue from an open menu`()
    async throws
  {
    let states = Catalogue.states.filter { $0.kind == "menubar" && $0.name != "driven" }
    #expect(states.count >= 5)
    let registry = Demos.registry()
    for state in states {
      try await registry.withHeadlessHost(state.appName, at: .desktop) { host in
        try await host.send(.key(Key(code: .function(10))))
        try await host.send(quit)
        #expect(host.isFinished, "\(state.appName) did not quit on q")
      }
    }
  }

  @Test
  func `every state of a nav leaves q to the catalogue, open group or not`()
    async throws
  {
    let states = Catalogue.states.filter { $0.kind == "nav" && $0.name != "driven" }
    #expect(states.count >= 4)
    let registry = Demos.registry()
    for state in states {
      try await registry.withHeadlessHost(state.appName, at: .desktop) { host in
        try await host.send(quit)
        #expect(host.isFinished, "\(state.appName) did not quit on q")
      }
    }
  }

  @Test
  func `a person closes the breadcrumb's open fold with Esc, and q then quits`()
    async throws
  {
    let state = try #require(
      Catalogue.states.first { $0.kind == "breadcrumb" && $0.name == "fold" })
    try await Demos.registry().withHeadlessHost(state.appName, at: .desktop) { host in
      try await host.send(quit)
      #expect(!host.isFinished)
      try await host.send(.key(Key(code: .escape)))
      try await host.send(quit)
      #expect(host.isFinished)
    }
  }
}
