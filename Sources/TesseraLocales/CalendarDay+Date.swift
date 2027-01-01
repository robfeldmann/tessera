import Foundation
import TesseraWidgets

/// The seconds of a day that no clock change shortens or lengthens.
private let secondsPerDay = 86_400.0

extension CalendarDay {
  /// The day it is at `date` in `timeZone`.
  ///
  /// ```swift
  /// DatePicker("Opens", selection: $day)
  ///   .today(CalendarDay(Date()))
  /// ```
  ///
  /// The day is of the Gregorian calendar, whatever calendar the person's settings have. A
  /// date before the year 1 is that year's first day, and one after 9999 that year's last.
  public init(_ date: Date, in timeZone: TimeZone = .current) {
    let local = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
    let held = Double(Self.ordinals.lowerBound)...Double(Self.ordinals.upperBound)
    let day = (local / secondsPerDay).rounded(.down)
    self.init(held: Int(min(max(day, held.lowerBound), held.upperBound)))
  }
}

extension Date {
  /// The moment `day` begins in `timeZone`: midnight, or the first moment after it where the
  /// clocks skip midnight that day.
  ///
  /// A day that the time zone skipped becomes the next one, and the moment is the one that
  /// day begins. Samoa skipped December 30, 2011 as it crossed the date line, and the
  /// Philippines and four other places December 31, 1844.
  public init(_ day: CalendarDay, in timeZone: TimeZone = .current) {
    // Noon is on the day whatever the clocks do in its night.
    let noon = Date(timeIntervalSince1970: (Double(day.ordinal) + 0.5) * secondsPerDay)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    self = calendar.startOfDay(
      for: noon.addingTimeInterval(-Double(timeZone.secondsFromGMT(for: noon))))
    if CalendarDay(self, in: timeZone) < day, let next = day.adding(days: 1) {
      self.init(next, in: timeZone)
    }
  }
}
