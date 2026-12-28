import Tessera
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import KindCatalogue
@testable import TesseraHarness

/// The page the demos stand on, with less on it than fills the window.
@MainActor
struct DemoFrameTests {
  /// The rows of a page of `content` in `size`.
  private func rows<Content: View>(
    in size: TerminalSize, glyphs: TerminalGlyphs = .unicode,
    pressing key: KeyCode? = nil,
    @ViewBuilder of content: @escaping @MainActor () -> Content
  ) async throws -> [String] {
    let rows = ScreenRows()
    var registry = ApplicationRegistry()
    registry.register("page", viewports: [.mobileScreen]) { FramedPage(content) }
    try await registry.withHeadlessHost(
      "page", at: .custom(size), terminal: TerminalProfile(colors: .none, glyphs: glyphs)
    ) { host in
      if let key {
        try await host.send(.key(Key(code: key)))
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  @Test(arguments: [
    TerminalSize(columns: 40, rows: 16), TerminalSize(columns: 90, rows: 26),
  ])
  func `the keys are in the last row under a short page`(_ size: TerminalSize)
    async throws
  {
    let rows = try await rows(in: size) { TesseraWidgets.Text("Short") }

    #expect(rows.count == size.rows)
    #expect(rows.first?.contains("Page") == true)
    #expect(rows.dropFirst().first?.contains("Short") == true)
    #expect(rows.last?.contains("q quit") == true)
  }

  @Test
  func `the keys are in the last row under a page too long for the window`() async throws
  {
    let rows = try await rows(in: TerminalSize(columns: 40, rows: 6)) {
      ForEach(0..<20, id: \.self) { TesseraWidgets.Text("Line \($0)") }
    }

    #expect(rows.first?.contains("Page") == true)
    #expect(rows.last?.contains("q quit") == true)
  }

  @Test(arguments: [
    TerminalSize(columns: 40, rows: 16), TerminalSize(columns: 90, rows: 26),
  ])
  func `a card with one row in it reaches the row above the keys`(_ size: TerminalSize)
    async throws
  {
    let rows = try await rows(in: size) {
      FillingCard("Card") { TesseraWidgets.Text("Short") }
    }

    #expect(rows[1].contains("Card"))
    #expect(rows[2].contains("Short"))
    #expect(rows[size.rows - 2].contains("╰"))
    #expect(rows[size.rows - 1].contains("q quit"))
  }

  @Test(arguments: [
    TerminalSize(columns: 40, rows: 16), TerminalSize(columns: 90, rows: 26),
  ])
  func `a card with too many rows in it ends above the keys, and they scroll`(
    _ size: TerminalSize
  ) async throws {
    let source = (1...60).map { "line \($0)" }.joined(separator: "\n")
    let rows = try await rows(in: size, pressing: .end) {
      FillingCard("Card") { Code(source) }
    }

    #expect(rows[1].contains("Card"))
    #expect(rows[size.rows - 3].contains("line 60"))
    #expect(rows[size.rows - 2].contains("╰"))
    #expect(rows[size.rows - 1].contains("q quit"))
  }

  @Test
  func `the key to quit stays where the row has to drop a key of the page`() async throws
  {
    let rows = try await rows(in: TerminalSize(columns: 40, rows: 6)) {
      TesseraWidgets.Text("Short")
        .keyBinding("a", label: "archive the letter", priority: 4) {}
        .keyBinding("b", label: "bring it back again", priority: 4) {}
    }

    let keys = try #require(rows.last)
    #expect(!keys.contains("bring it back again"))
    #expect(keys.contains("q quit"))
  }

  @Test(arguments: [TerminalGlyphs.ascii, .unicode])
  func `a demo's key to leave its field is shown at 40 columns`(
    _ glyphs: TerminalGlyphs
  ) async throws {
    let rows = try await rows(in: TerminalSize(columns: 40, rows: 10), glyphs: glyphs) {
      Input().prefersDefaultFocus()
      Button("Send") {}
        .keyBinding("esc", label: "conversation", priority: 3) {}
    }

    #expect(rows.last?.contains("esc conversation") == true)
  }
}

/// A program of one framed page.
@MainActor
private final class FramedPage<Content: View>: @MainActor Application {
  private let content: @MainActor () -> Content
  private(set) var isFinished = false

  var body: some View {
    DemoFrame("Page", goal: "what it is for", quit: finish) {
      content()
    }
  }

  init(_ content: @escaping @MainActor () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}

  private func finish() {
    isFinished = true
  }
}

/// The rows a host's closure saw, handed out of it.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
