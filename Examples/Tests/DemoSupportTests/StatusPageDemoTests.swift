import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The status page scrolls a page taller than the screen and stops at its end, where the dock
/// stops saying more is below, and `c` draws the whole screen in colour, no colour or ASCII.
@MainActor
struct StatusPageDemoTests {
  private static let phone = Viewport.custom(TerminalSize(columns: 40, rows: 30))

  private func key(_ character: Character) -> InputEvent {
    .key(Key(code: .character(character)))
  }

  private func isASCII(_ rows: [String]) -> Bool {
    rows.allSatisfy { $0.unicodeScalars.allSatisfy(\.isASCII) }
  }

  private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
    .mouse(
      MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 0, row: 0)))
  }

  /// The screen a fresh status page at `viewport` shows after `events`.
  private func screen(at viewport: Viewport, after events: [InputEvent]) async throws
    -> [String]
  {
    let rows = ScreenRows()
    try await Demos.registry().withHeadlessHost("status-page", at: viewport) { host in
      for event in events {
        try await host.send(event)
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  @Test
  func `k at the end of the page goes up a row after a taller resize`() async throws {
    let taller = TerminalSize(columns: 40, rows: 36)
    let resized = try await screen(
      at: Self.phone, after: [key("G"), .resize(taller), key("k")])
    let fresh = try await screen(at: .custom(taller), after: [key("G"), key("k")])
    #expect(resized == fresh)
  }

  /// The ASCII page is taller than the colour one at 40 columns, so its end lies further
  /// down.
  @Test
  func `k at the end of the page goes up a row after ASCII turns back to colour`()
    async throws
  {
    let cycled = try await screen(
      at: Self.phone, after: [key("c"), key("c"), key("G"), key("c"), key("k")])
    let fresh = try await screen(at: Self.phone, after: [key("G"), key("k")])
    #expect(cycled == fresh)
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
      #expect(end.contains { $0.contains("No open incidents") })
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
      for _ in 0..<100 {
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

  @Test
  func `c cycles the whole screen through colour, no colour and ASCII, and round again`()
    async throws
  {
    try await Demos.registry().withHeadlessHost("status-page", at: Self.phone) { host in
      let colour = host.screenRows
      #expect((host.screenRows.last ?? "").contains("C  mode: colour"))
      #expect(!isASCII(colour))

      try await host.send(key("c"))
      #expect((host.screenRows.last ?? "").contains("C  mode: no colour"))
      #expect(host.screenRows.dropLast() == colour.dropLast())

      try await host.send(key("c"))
      #expect((host.screenRows.last ?? "").contains("C  mode: ASCII"))
      #expect(isASCII(host.screenRows))

      try await host.send(key("c"))
      #expect(host.screenRows == colour)
    }
  }

  @Test
  func `the mode holds while the page scrolls`() async throws {
    try await Demos.registry().withHeadlessHost("status-page", at: Self.phone) { host in
      try await host.send(key("c"))
      try await host.send(key("c"))
      try await host.send(key("G"))
      #expect(host.screenRows.last?.contains("C  mode: ASCII") == true)
      #expect(isASCII(host.screenRows))
    }
  }

  @Test(
    arguments: [
      ("page up", InputEvent.key(Key(code: .pageUp))),
      ("b", InputEvent.key(Key(code: .character("b")))),
      (
        "shift and space",
        InputEvent.key(Key(code: .character(" "), modifiers: .shift))
      ),
    ])
  func `each page-up key undoes a page down and stops at the top`(
    name: String, pageUp: InputEvent
  ) async throws {
    try await Demos.registry().withHeadlessHost("status-page", at: Self.phone) { host in
      let top = host.screenRows
      try await host.send(pageUp)
      #expect(host.screenRows == top, "\(name) at the top stays there")

      try await host.send(key(" "))
      #expect(host.screenRows != top)
      try await host.send(pageUp)
      #expect(host.screenRows == top, "\(name) returns the page space moved down")

      try await host.send(key("G"))
      let end = host.screenRows
      try await host.send(pageUp)
      #expect(host.screenRows != end)
      #expect(host.screenRows.last?.contains("more") == true)
    }
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
