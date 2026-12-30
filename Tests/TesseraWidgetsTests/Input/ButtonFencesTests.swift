import TesseraCore
import TesseraLayout
import TesseraRuntime
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The wireframes of other pages that draw a `Button`: each is the kind drawn as the page
/// shows it, with the real button in the action's place.
@MainActor
@Suite
struct `Button in the wireframes of other pages` {
  private static let probe = TerminalProfile(colors: .truecolor, theme: .probe)

  private static func mail() -> some View {
    Empty("No messages", icon: .mail, text: "Messages from your team appear here.") {
      Button("New Message", role: .primary)
    }
  }

  private static func unavailable() -> some View {
    Empty(
      "Can't reach the server", icon: .warning,
      text: "Changes are saved here and sent when the connection returns."
    ) {
      Button("Retry", role: .primary)
      Button("Settings").buttonStyle(.plain)
    }
    .tone(.error)
  }

  private func pin<Root: View>(
    _ wireframe: Wireframe, columns: Int, _ view: @escaping @MainActor () -> Root
  ) async throws {
    let screen = try await screen(
      of: view, columns: columns, rows: wireframe.rowCount, profile: Self.probe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the empty state is the page's wireframe, framed`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/empty.md", "10"), columns: 40
    ) { Self.mail().border() }
  }

  @Test
  func `the unavailable state is the page's wireframe, framed`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/empty.md", "12"), columns: 40
    ) { Self.unavailable().border() }
  }

  @Test
  func `the mobile state is the page's wireframe at natural height`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/empty.md", "13"), columns: 40
    ) { Self.mail() }
  }

  @Test
  func `the narrow state is the page's wireframe at 24 columns`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/empty.md", "14"), columns: 24
    ) { Self.mail() }
  }

  @Test
  func `the minimum state is the page's wireframe at 13 by 3`() async throws {
    try await pin(
      try Wireframe.fence("docs/design/kinds/empty.md", "15"), columns: 13
    ) { Self.mail() }
  }
}
