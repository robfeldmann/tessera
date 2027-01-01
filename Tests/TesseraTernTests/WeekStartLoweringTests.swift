import TesseraCore
import TesseraTern
import TesseraWidgets
import Testing

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WeekStartLoweringTests {
  /// The `weekStart` of each kind of `content`, `nil` for one that sends none.
  private func sent(@ViewBuilder _ content: @escaping () -> some View) throws -> [String?]
  {
    try #require(surface(of: content).regions.main).children.map { node in
      if case .string(let day)? = node.props["weekStart"] { day } else { nil }
    }
  }

  /// A host starts a week on Monday or on Sunday only, so another day is sent as Monday.
  @Test(arguments: Wording.Weekday.allCases)
  func `a week that starts on a day a host lacks is sent as one from Monday`(
    start: Wording.Weekday
  ) throws {
    let day = start == .sunday ? "sun" : "mon"

    let days = try sent {
      CalendarControl(.day("2026-10-30")).weekStart(start)
      DateControl(.day("2026-10-30")).weekStart(start)
    }

    #expect(days == [day, day])
  }

  @Test
  func `the wording's first day of a week is sent, but for a Monday nobody asked for`()
    throws
  {
    var words = Wording()
    words.dates.firstWeekday = .sunday
    let sunday = words

    let plain = try sent { CalendarControl(.day("2026-10-30")) }
    let worded = try sent {
      CalendarControl(.day("2026-10-30")).wording(sunday)
      DateControl(.day("2026-10-30")).wording(sunday)
    }

    #expect(plain == [nil])
    #expect(worded == ["sun", "sun"])
  }
}
