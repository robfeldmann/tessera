import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The status page scrolls a page taller than the screen and stops at its end, where the dock
/// stops saying more is below.
@MainActor
struct StatusPageDemoTests {
  private static let phone = Viewport.custom(TerminalSize(columns: 40, rows: 30))

  private func key(_ character: Character) -> InputEvent {
    .key(Key(code: .character(character)))
  }

  private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
    .mouse(
      MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 0, row: 0)))
  }

  @Test
  func `scrolling stops at the last row of the page and the dock drops its more`()
    async throws
  {
    try await Demos.registry().withHeadlessHost("status-page", at: Self.phone) { host in
      #expect(host.screenRows.last?.contains("more") == true)
      for _ in 0..<20 {
        try await host.send(key(" "))
      }
      let end = host.screenRows
      #expect(end.contains { $0.contains("Last closed 6 days ago.") })
      #expect(end.last?.contains("more") == false)

      try await host.send(key("j"))
      #expect(host.screenRows == end)

      try await host.send(key("k"))
      #expect(host.screenRows != end)
      #expect(host.screenRows.last?.contains("more") == true)
    }
  }

  @Test
  func `the wheel scrolls to the end and g and G jump between the top and the end`()
    async throws
  {
    try await Demos.registry().withHeadlessHost("status-page", at: Self.phone) { host in
      let top = host.screenRows
      try await host.send(key("G"))
      let end = host.screenRows
      #expect(end != top)
      #expect(end.last?.contains("more") == false)

      try await host.send(key("g"))
      #expect(host.screenRows == top)
      for _ in 0..<20 {
        try await host.send(wheel(.down))
      }
      #expect(host.screenRows == end)
      try await host.send(wheel(.up))
      #expect(host.screenRows != end)
    }
  }

  @Test
  func `the page fits a tall screen with no scroll keys in the dock`() async throws {
    let tall = Viewport.custom(TerminalSize(columns: 120, rows: 40))
    try await Demos.registry().withHeadlessHost("status-page", at: tall) { host in
      let dock = try #require(host.screenRows.last)
      #expect(dock.contains("quit"))
      #expect(!dock.contains("scroll"))
      try await host.send(key("q"))
      #expect(host.isFinished)
    }
  }
}
