import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// How the splits under test size their panes.
private enum Panes: CaseIterable {
  case panes
  case sizes
}

/// What fills the first pane with more rows than it has.
private enum Overflow: CaseIterable {
  /// Lines, none of which takes the rows it is offered.
  case lines
  /// Lines over a scroll view, which takes the rows it is offered.
  case linesAndScrollView
  /// Lines in a column with a spacer, which takes the rows of the pane.
  case linesAndSpacer
  /// A split in the pane, whose own panes scroll.
  case split
  /// Text that wraps to more rows.
  case text
}

@MainActor
@ViewBuilder
private func content(_ overflow: Overflow) -> some View {
  switch overflow {
  case .lines:
    ForEach(0..<9, id: \.self) { Text("row \($0)") }
  case .linesAndScrollView:
    VStack(spacing: 0) {
      ForEach(0..<9, id: \.self) { Text("row \($0)") }
      ScrollView { ForEach(0..<9, id: \.self) { Text("item \($0)") } }
    }
  case .linesAndSpacer:
    VStack(spacing: 0) {
      ForEach(0..<9, id: \.self) { Text("row \($0)") }
      Spacer()
    }
  case .text:
    Text("row 0 and as many words after it as wrap to more rows than the pane is tall")
  case .split:
    SplitView(.vertical) {
      VStack(spacing: 0) {
        ForEach(0..<9, id: \.self) { Text("row \($0)") }
      }
      Text("below")
    }
  }
}

@MainActor
private func split(_ panes: Panes, isInset: Bool, _ overflow: Overflow) -> some View {
  let split =
    switch panes {
    case .sizes:
      SplitView(.horizontal, sizes: [0.5, 0.5]) {
        VStack(spacing: 0) { content(overflow) }
        Text("beside")
      }
    case .panes:
      SplitView(
        panes: .constant([
          SplitViewPane(id: "a", sizing: .init(ideal: 12)),
          SplitViewPane(id: "b", sizing: .init(ideal: 12)),
        ])
      ) {
        VStack(spacing: 0) { content(overflow) }
        Text("beside")
      }
    }
  return split.inset(isInset)
}

@Test(arguments: Overflow.allCases, [SplitViewStyle.hairline, .gutter])
@MainActor
private func `a pane with more rows than it has room for passes the checks`(
  overflow: Overflow, style: SplitViewStyle
) async throws {
  for panes in Panes.allCases {
    for isInset in [false, true] {
      var registry = ApplicationRegistry()
      registry.register("split", viewports: [.desktop]) {
        ListViewApp {
          split(panes, isInset: isInset, overflow).frame(height: 6).splitViewStyle(style)
        }
      }
      let size = TerminalSize(columns: 30, rows: 6)
      try await registry.withHeadlessHost("split", at: .custom(size)) { host in
        let errors = host.violations(of: CheckRule.allCases)
          .filter { $0.severity == "error" }
        #expect(errors.isEmpty, "\(panes), inset \(isInset): \(errors.map(\.text))")
        #expect(host.screenRows.contains { $0.contains("row 0") })
        #expect(!host.screenRows.contains { $0.contains("row 8") })
      }
    }
  }
}
