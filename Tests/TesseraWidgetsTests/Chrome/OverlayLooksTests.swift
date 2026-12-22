import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraTerminalCore
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let cast: KindLooks = {
  var looks = KindLooks()
  looks.overlayShadow = .cast
  return looks
}()

@MainActor
private func screen(_ view: some View, looks: KindLooks) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp { view.environment(\.kindLooks, looks) } }, columns: 48, rows: 8)
}

@MainActor
private var card: some View {
  Overlay("Remove 3 notes?", size: .sm) {
    Text("This can't be undone.")
  } foot: {
    Button("Cancel") {}.variant(.quiet).keyboardShortcut("esc")
    Button("Delete") {}.variant(.danger).keyboardShortcut("enter")
  }
  .inPlace()
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Overlay looks` {
  @Test
  func `the shadow look casts a surface shadow right of a card and below it`()
    async throws
  {
    let shot = try await screen(card, looks: cast)

    // `D` is the surface fill: the column right of the card and the row under it, from the
    // second row and column.
    let styled = try shot.styledGridText()
    let shadowed = styled.split(separator: "\n").drop { $0 != "── style ──" }
      .dropFirst().prefix(6)
    assertInlineSnapshot(of: shadowed.joined(separator: "\n"), as: .lines) {
      """
      AA.BBBBBBBBBBBBBBB.AAAAAAAAAAAAAAAAAAAAA
      A.CCCCCCCCCCCCCCCCCCCCC................AD
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD
      A.............CCCCCCEEEEE..FGGGGGGGGGF.AD
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD
      .DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD
      """
    }
    #expect(styled.contains("D  bg=surface"))
  }

  @Test
  func `a docked sheet casts no shadow`() async throws {
    let sheet = Overlay("Filters", side: .right, size: .sm) { Text("Owner") }.inPlace()

    let drawn = try await screen(sheet, looks: KindLooks())
    let other = try await screen(sheet, looks: cast)

    #expect(try drawn.styledGridText() == other.styledGridText())
  }
}
