import Foundation
import TesseraLocales
import TesseraWidgets
import Testing

private func zone(_ identifier: String) throws -> TimeZone {
  try #require(TimeZone(identifier: identifier))
}

private func day(_ year: Int, _ month: Int, _ day: Int) throws -> CalendarDay {
  try #require(CalendarDay(year: year, month: month, day: day))
}

struct CalendarDayDateTests {
  /// 2026-10-31 23:30 UTC.
  private let lateOctober = Date(timeIntervalSince1970: 1_793_489_400)

  @Test
  func `a moment is another day in another time zone`() throws {
    #expect(try CalendarDay(lateOctober, in: zone("UTC")) == day(2_026, 10, 31))
    #expect(try CalendarDay(lateOctober, in: zone("Asia/Tokyo")) == day(2_026, 11, 1))
    #expect(
      try CalendarDay(lateOctober, in: zone("America/Los_Angeles")) == day(2_026, 10, 31))
  }

  @Test
  func `a moment before 1970 is the day it was`() throws {
    let second = Date(timeIntervalSince1970: -1)
    #expect(try CalendarDay(second, in: zone("UTC")) == day(1_969, 12, 31))
  }

  @Test(arguments: ["UTC", "America/New_York", "Asia/Kolkata", "Pacific/Kiritimati"])
  func `every day of a year comes back from the moment it begins`(name: String) throws {
    let timeZone = try zone(name)
    for month in 1...12 {
      for number in 1...28 {
        let shown = try day(2_026, month, number)
        let start = Date(shown, in: timeZone)
        #expect(CalendarDay(start, in: timeZone) == shown)
        #expect(CalendarDay(start.addingTimeInterval(-1), in: timeZone) < shown)
      }
    }
  }

  @Test
  func `a day whose midnight the clocks skip begins at the first moment after it`() throws
  {
    // Clocks in São Paulo went from 24:00 on November 3, 2018 to 01:00 on the 4th.
    let timeZone = try zone("America/Sao_Paulo")
    let start = try Date(day(2_018, 11, 4), in: timeZone)

    #expect(start == Date(timeIntervalSince1970: 1_541_300_400))
    #expect(try CalendarDay(start, in: timeZone) == day(2_018, 11, 4))
  }

  @Test
  func `a day the time zone skipped begins as the next one does`() throws {
    // Samoa went from the end of December 29, 2011 to December 31.
    let apia = try zone("Pacific/Apia")
    let skipped = try Date(day(2_011, 12, 30), in: apia)

    #expect(skipped == Date(timeIntervalSince1970: 1_325_239_200))
    #expect(try skipped == Date(day(2_011, 12, 31), in: apia))
    #expect(try CalendarDay(skipped, in: apia) == day(2_011, 12, 31))
    #expect(
      try CalendarDay(Date(day(2_011, 12, 29), in: apia), in: apia) == day(2_011, 12, 29))

    let manila = try zone("Asia/Manila")
    #expect(
      try CalendarDay(Date(day(1_844, 12, 31), in: manila), in: manila)
        == day(1_845, 1, 1))
  }

  @Test
  func `a date outside the years a day holds is the nearest day`() throws {
    #expect(try CalendarDay(.distantPast, in: zone("UTC")) == day(1, 1, 1))
    #expect(
      try CalendarDay(Date(timeIntervalSince1970: 1e13), in: zone("UTC"))
        == day(9_999, 12, 31))
  }
}
