import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// Every character a terminal obeys beyond the controls: the bidirectional controls, then the
/// line and paragraph separators.
private let obeyed =
  "\u{061C}\u{200E}\u{200F}\u{202A}\u{202B}\u{202C}\u{202D}\u{202E}"
  + "\u{2066}\u{2067}\u{2068}\u{2069}\u{2028}\u{2029}"

private final class NameApp: Application {
  var body: some View {
    TextRows("a\(String(obeyed.flatMap { "\($0)-" }))gpj.exe|")
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Test
func `a session writes no bidirectional control or line separator and shifts no cell`()
  async throws
{
  var rows: [String] = []
  var bytes: [UInt8] = []
  let make: @MainActor () -> NameApp = { NameApp() }
  try await HeadlessHost<NameApp>.run(
    name: "name",
    viewport: .custom(TerminalSize(columns: 26, rows: 3)),
    profile: TerminalProfile(colors: .truecolor, theme: .dark),
    make: make
  ) { host in
    rows = host.screenRows
    bytes = await host.writtenBytes()
  }

  let written = try #require(String(bytes: bytes, encoding: .utf8)).unicodeScalars
  #expect(!obeyed.unicodeScalars.contains { written.contains($0) })
  // Each separator starts a line of the text; no control takes a cell.
  #expect(rows == ["a------------", "-", "-gpj.exe|"])
}
