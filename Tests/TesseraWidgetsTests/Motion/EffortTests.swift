import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite
struct `Effort kind` {
  @Test
  func `takes six cells, then the count of six, then the count alone`() {
    let widths: [Int?] = [nil, 80, 6, 5, 3, 2, 1]

    let sizes = widths.map {
      measuredSize(Effort(.high), ProposedSize(width: $0, height: nil))
    }

    #expect(sizes.map(\.columns) == [6, 6, 6, 3, 3, 1, 1])
    #expect(sizes.allSatisfy { $0.rows == 1 })
  }

  @Test
  func `under three cells writes the lit pips as a digit, and a dash when not known`() {
    #expect(drawnText(Effort(.high), columns: 2, rows: 1) == "4")
    #expect(drawnText(Effort(.off), columns: 1, rows: 1) == "0")
    #expect(drawnText(Effort(.auto), columns: 2, rows: 1) == "-")
    #expect(drawnText(Effort(), columns: 1, rows: 1) == "-")
  }

  @Test
  func `draws hashes and periods in ASCII, in the colours of the levels`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Effort(.off)
        Effort(.minimal)
        Effort(.low)
        Effort(.medium)
        Effort(.high)
        Effort(.xhigh)
        Effort(.max)
        Effort(.auto)
      },
      columns: 6, rows: 8, profile: .ascii)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ......
      #.....
      ##....
      ###...
      ####..
      #####.
      ######
      ------
      ── style ──
      AAAAAA
      BAAAAA
      CCAAAA
      DDDAAA
      EEEEAA
      FFFFFA
      GGGGGG
      AAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=info
      D  fg=accent
      E  fg=warning
      F  fg=error
      G  fg=error bold

      """
    }
  }
}
