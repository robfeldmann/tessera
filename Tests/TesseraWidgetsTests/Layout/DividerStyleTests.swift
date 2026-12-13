import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import Testing

@MainActor
@Suite
struct `Divider style` {
  @Test
  func `a divider is drawn in the style it inherits`() async throws {
    let picture = try await drawnPicture(
      EnvironmentReader { environment in
        Divider().environment(\._stackAxis, .horizontal)
          .style(environment.styleRoles[.border])
      },
      columns: 1, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      │
      ── style ──
      A
      ── legend ──
      .  default
      A  fg=border

      """
    }
  }
}
