import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraTerminalCore
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

@MainActor
private func screen(
  _ calendar: CalendarView, looks: KindLooks, rows: Int,
  profile: TerminalProfile = listProbe
) async throws -> ScreenGrid {
  try await listScreen(
    of: { ListViewApp { calendar.environment(\.kindLooks, looks) } },
    columns: 28, rows: rows, profile: profile)
}

private let brackets: KindLooks = {
  var looks = KindLooks()
  looks.calendarEnds = .brackets
  return looks
}()

private let twoRows: KindLooks = {
  var looks = KindLooks()
  looks.calendarWeek = .twoRows
  return looks
}()

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Calendar looks` {
  @Test
  func `the bracket look brackets each end and only underlines today`() async throws {
    let calendar = CalendarView(.range("2026-10-12", "2026-10-16"))
      .range().month("2026-10").today("2026-10-30")

    let shot = try await screen(calendar, looks: brackets, rows: 8, profile: listNoColour)

    assertInlineSnapshot(of: shot.textRows.joined(separator: "\n"), as: .lines) {
      """
       October 2026         ◂   ▸
       Mo  Tu  We  Th  Fr  Sa  Su
                    1   2   3   4
        5   6   7   8   9  10  11
      [12] 13  14  15 [16] 17  18
       19  20  21  22  23  24  25
       26  27  28  29  30  31

      """
    }
    #expect(try shot.styledGridText().contains("underline"))
  }

  @Test
  func `the two-row look puts a blank row under each week`() async throws {
    let calendar = CalendarView(.day("2026-10-21")).month("2026-10")
      .marks([CalendarMark("2026-10-08")])

    let shot = try await screen(calendar, looks: twoRows, rows: 13)

    assertInlineSnapshot(of: shot.textRows.joined(separator: "\n"), as: .lines) {
      """
       October 2026         ◂   ▸
       Mo  Tu  We  Th  Fr  Sa  Su
                    1   2   3   4

        5   6   7   8•  9  10  11

       12  13  14  15  16  17  18

       19  20 ▐21▌ 22  23  24  25

       26  27  28  29  30  31


      """
    }
  }

  @Test
  func `the looks draw alike where they have nothing to change`() async throws {
    let plain = CalendarView().month("2026-10")
    let week = CalendarView(.day("2026-10-21")).variant(.week)

    for (calendar, looks) in [(plain, brackets), (week, twoRows)] {
      let drawn = try await screen(calendar, looks: KindLooks(), rows: 8)
      let other = try await screen(calendar, looks: looks, rows: 8)
      #expect(try drawn.styledGridText() == other.styledGridText())
    }
  }

  @Test(arguments: [(KindLooks(), 8, 1), (twoRows, 13, 2)])
  func `a day's part is as tall as the look's week`(
    looks: KindLooks, rows: Int, partRows: Int
  ) throws {
    let calendar = CalendarView(.day("2026-10-21")).month("2026-10")
    let graph = ViewGraph(
      root: { calendar.environment(\.kindLooks, looks) },
      size: TerminalSize(columns: 28, rows: rows))
    graph.layoutIfNeeded()

    let parts = graph.describedParts().values.flatMap(\.self)
      .filter { $0.role == "calendarDay" }
    // The first of the third week, and the last day, on the grid's last row.
    let day = try #require(parts.first { $0.label == "2026-10-12" })
    let last = try #require(parts.first { $0.label == "2026-10-31" })

    #expect(
      day.rect == Rect(column: 0, row: 2 + 2 * partRows, columns: 4, rows: partRows))
    #expect(last.rect.origin.row == 2 + 4 * partRows)
    #expect(last.rect.size.rows == partRows)
  }

  @Test
  func `a press on the blank row under a week is that week's`() {
    let layout = CalendarLayout(
      variant: nil, presets: [], note: nil, tallWeeks: true, width: nil)

    #expect(layout.size == TerminalSize(columns: 28, rows: 13))
    // The third week's row and the blank one under it.
    for row in [6, 7] {
      #expect(layout.day(at: TerminalPosition(column: 9, row: row)) == 16)
    }
    #expect(layout.day(at: TerminalPosition(column: 9, row: 13)) == nil)
  }
}
