import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// Lines of text, each cut at the edge of its pane.
private struct Rows: View {
  let lines: [String]

  var body: some View {
    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
      TextRows(line).lineLimit(1)
    }
  }

  init(_ lines: String...) {
    self.lines = lines
  }
}

/// The panes a program holds, so that a drag has somewhere to write.
@MainActor
private final class Panes {
  var value: [SplitViewPane]
  var isFixed: Bool

  var binding: Binding<[SplitViewPane]> {
    isFixed
      ? .constant(value) : Binding(get: { self.value }, set: { self.value = $0 })
  }

  /// Panes of `sizes` cells, each at least one unless `minimums` has its own, whose dividers move unless `isFixed`.
  init(_ sizes: [Int], minimums: [Int] = [], isFixed: Bool = true) {
    value = sizes.enumerated().map { index, cells in
      let minimum = index < minimums.count ? minimums[index] : 1
      return SplitViewPane(
        id: index, sizing: .init(minimum: .cells(minimum), ideal: cells))
    }
    self.isFixed = isFixed
  }
}

/// Holds `root` to the characters of `fence` at its size.
@MainActor
private func expect<Root: View>(
  _ fence: Wireframe,
  sourceLocation: SourceLocation = #_sourceLocation,
  @ViewBuilder _ root: @escaping @MainActor () -> Root
) async throws {
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: fence.columns, rows: fence.rows.count)
  let difference = fence.difference(from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(
    difference == nil,
    "\(fence.reference): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows.joined(separator: "\n"))",
    sourceLocation: sourceLocation)
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// Files, a letter, and what is known of it, in three panes.
@MainActor
private func letter(_ panes: Panes) -> some View {
  SplitView(panes: panes.binding) {
    Rows(" Files", " Inbox", " Sent", " Drafts")
    Rows(" Letter.md", " To: Ada", "", " Body…")
    Rows(" Info", " 3 changes")
  }
}

/// The wireframes of the panes of a split view.
@MainActor
@Suite
struct `Split view wireframes` {
  @Test
  func `two and three panes stand at the sizes the program asks for`() async throws {
    let two = Panes([24, 55])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-two-80")) {
      SplitView(panes: two.binding) {
        Rows(" Mailboxes", " Inbox (3)", " Sent", " Drafts")
        Rows(
          " Subject: Sprint plan", " From: Ada", "", " The proposal keeps its own state.")
      }
    }
    let three = Panes([16, 46, 16])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-three-80")) {
      letter(three)
    }
  }

  @Test
  func `a drag moves cells between the two panes beside the divider`() async throws {
    let panes = Panes([16, 46, 16], isFixed: false)
    _ = try await listScreen(
      of: { ListViewApp { letter(panes) } }, columns: 80, rows: 8,
      keys: [
        mouse(.press(.left), 16, 5), mouse(.drag(.left), 24, 5),
        mouse(.release(.left), 24, 5),
      ])
    #expect(panes.value.map(\.sizing.ideal) == [24, 38, 16])
    // The page draws the panes with the divider at rest.
    panes.isFixed = true
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-dragged-80")) {
      letter(panes)
    }
  }

  @Test
  func `a collapsed pane has neither cells nor a divider`() async throws {
    let panes = Panes([16, 46, 16])
    panes.value[0].isCollapsed = true
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-collapsed-80"))
    {
      SplitView(panes: panes.binding) {
        Rows(" Files", " Inbox", " Sent", " Drafts")
        Rows(" Letter.md", " To: Ada", "", " Body…").layoutPriority(1)
        Rows(" Info", " 3 changes")
      }
    }
  }

  @Test
  func `the last pane is cut where the minimums do not fit`() async throws {
    let tight = Panes([16, 46, 16], minimums: [8, 12, 8])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-tight-24")) {
      SplitView(panes: tight.binding) {
        Rows(" Files", " Inbox", " Sent", " Drafts")
        Rows(" Edit", " To: Ada", "", " Body…")
        Rows("Info")
      }
    }
    let least = Panes([24, 55], minimums: [8, 8])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-minimum-17")) {
      SplitView(panes: least.binding) {
        Rows(" Files", " Inbox", " Sent")
        Rows("Body")
      }
    }
  }

  @Test
  func `three panes stay in sight at 40 columns`() async throws {
    let panes = Panes([8, 24, 6])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-mobile-40")) {
      SplitView(panes: panes.binding) {
        Rows("Files", "Inbox", "Sent", "Drafts")
        Rows("Letter.md", "To: Ada", "", "Body…")
        Rows("Info", "3 chg")
      }
    }
  }

  @Test
  func `stacked panes have a divider across the whole width`() async throws {
    let panes = Panes([3, 4])
    try await expect(Wireframe.fence("docs/design/kinds/split.md", "panes-stacked-24")) {
      SplitView(axis: .constant(.vertical), panes: panes.binding) {
        Rows(" Project", " files/", " src/")
        Rows(" Preview", " Build passed", " Ready")
      }
    }
  }
}
