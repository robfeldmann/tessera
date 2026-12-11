import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

/// A bar that fills whatever width it is offered, one row tall; its frame clips the rest.
private struct Bar: Equatable, LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: "=", count: 40),
      at: TerminalPosition(column: 0, row: 0))
  }
}

@MainActor
private func drawn<Content: View>(
  columns: Int,
  @ViewBuilder _ content: @escaping () -> Content
) -> [String] {
  let size = TerminalSize(columns: columns, rows: 2)
  let graph = ViewGraph(root: { content().frame(width: columns, height: 2) }, size: size)
  return drawnLines(of: graph, size: size)
}

@Test
@MainActor
func `a label beside a bar that fills keeps its words when both fit`() {
  let rows = drawn(columns: 20) {
    HStack(alignment: .top, spacing: 1) {
      Text("Downloading")
      Bar()
    }
  }
  #expect(rows == ["Downloading ========", "                    "])
}

@Test
@MainActor
func `labels around a spacer keep their words when the row is exactly wide enough`() {
  let rows = drawn(columns: 8) {
    HStack(alignment: .top, spacing: 0) {
      Text("Status")
      Spacer()
      Text("ok")
    }
  }
  #expect(rows == ["Statusok", "        "])
}

@Test
@MainActor
func `labels too wide for the row share it and wrap`() {
  let rows = drawn(columns: 14) {
    HStack(alignment: .top, spacing: 1) {
      Text("Save")
      Text("Open")
      Text("Quit")
      Spacer()
      Text("Help")
    }
  }
  #expect(rows == ["Sa Op Qu    He", "ve en it    lp"])
}

@Test
@MainActor
func `two spacers between labels split the room the labels leave evenly`() {
  let rows = drawn(columns: 9) {
    HStack(alignment: .top, spacing: 0) {
      Text("L")
      Spacer()
      Text("M")
      Spacer(minLength: 2)
      Text("R")
    }
  }
  #expect(rows == ["L   M   R", "         "])
}
