import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

@MainActor
@Suite
struct `SpacerView drawing` {
  /// The rows between two lines of text with a spacer between them.
  private func gap(_ spacer: SpacerView) -> Int {
    let drawn = drawnText(
      Col(spacing: .none) {
        Text("above")
        spacer
        Text("below")
      },
      columns: 20, rows: 8
    )
    let lines = drawn.split(separator: "\n", omittingEmptySubsequences: false)
    let below = lines.firstIndex { $0 == "below" } ?? 0
    return below - 1
  }

  @Test
  func `a spacer is as many blank rows as its size gives on the spacing scale`() {
    #expect(gap(SpacerView(.none)) == 0)
    #expect(gap(SpacerView(.xs)) == 0)
    #expect(gap(SpacerView(.sm)) == 1)
    #expect(gap(SpacerView(.md)) == 1)
    #expect(gap(SpacerView(.lg)) == 2)
  }

  @Test
  func `a spacer with no size is the md size`() {
    #expect(gap(SpacerView()) == gap(SpacerView(.md)))
  }

  @Test
  func `a spacer draws no cell`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Text("above")
        SpacerView(.lg)
        Text("below")
      },
      columns: 12, rows: 5, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      above


      below
      ── style ──
      ── legend ──
      .  default

      """
    }
  }
}
