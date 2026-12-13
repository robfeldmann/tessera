import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraWidgets

@Test
@MainActor
func `one view in a split pane is offered the whole pane and sees the split's axis`() {
  let drawn = drawnText(
    SplitView(
      axis: .constant(.horizontal),
      panes: .constant([
        SplitViewPane(id: "left", sizing: .init(requestedIdeal: 3)),
        SplitViewPane(id: "right", sizing: .init(requestedIdeal: 4)),
      ])
    ) {
      VStack(alignment: .leading, spacing: 0) {
        Text("u")
        Spacer()
        Text("v")
      }
      Divider()
    },
    columns: 8,
    rows: 4
  )
  assertInlineSnapshot(of: drawn, as: .lines) {
    """
    u  ││
       ││
       ││
    v  ││
    """
  }
}
