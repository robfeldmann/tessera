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
      TextRows("Downloading")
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
      TextRows("Status")
      Spacer()
      TextRows("ok")
    }
  }
  #expect(rows == ["Statusok", "        "])
}

@Test
@MainActor
func `labels too wide for the row share it before the spacer takes any`() {
  let rows = drawn(columns: 14) {
    HStack(alignment: .top, spacing: 1) {
      TextRows("Save")
      TextRows("Open")
      TextRows("Quit")
      Spacer()
      TextRows("Help")
    }
  }
  #expect(rows == ["Sav Ope Qu  He", "e   n   it  lp"])  // codespell:ignore sav
}

@Test
@MainActor
func `a spacer in a row one column short of its labels gets no cells`() {
  let rows = drawn(columns: 7) {
    HStack(alignment: .top, spacing: 0) {
      TextRows("Status")
      Spacer()
      TextRows("ok")
    }
  }
  #expect(rows == ["Statuok", "s      "])
}

@Test
@MainActor
func `a spacer in an overflowing row gets exactly its minimum length`() {
  let rows = drawn(columns: 9) {
    HStack(alignment: .top, spacing: 0) {
      TextRows("Status")
      Spacer(minLength: 2)
      TextRows("ok")
    }
  }
  #expect(rows == ["Statu  ok", "s        "])  // codespell:ignore statu
}

@Test
@MainActor
func `a label beside a bar that fills keeps its words when the row is one column short`()
{
  let rows = drawn(columns: 12) {
    HStack(alignment: .top, spacing: 1) {
      TextRows("Downloading")
      Bar()
    }
  }
  #expect(rows == ["Downloading ", "            "])
}

@Test
@MainActor
func `two spacers between labels split the room the labels leave evenly`() {
  let rows = drawn(columns: 9) {
    HStack(alignment: .top, spacing: 0) {
      TextRows("L")
      Spacer()
      TextRows("M")
      Spacer(minLength: 2)
      TextRows("R")
    }
  }
  #expect(rows == ["L   M   R", "         "])
}
