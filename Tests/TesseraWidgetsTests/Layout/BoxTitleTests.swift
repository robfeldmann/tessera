import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraWidgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct BoxTitleTests {
  @Test
  func `a title too long for the top edge is cut at a word on its one row`() {
    let box = Box(title: "deploy the booking service") {
      EmptyView()
    }

    assertInlineSnapshot(of: drawnText(box, columns: 20, rows: 3), as: .lines) {
      """
      ╭─ deploy the… ────╮
      │                  │
      ╰──────────────────╯
      """
    }
  }
}
