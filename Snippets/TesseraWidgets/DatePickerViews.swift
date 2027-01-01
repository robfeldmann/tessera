// The views pictured on the DatePicker page: the calendar of the menagerie.

import Tessera
import TesseraHarness

extension CalendarDay {
  /// The day `day` of October 2026, which the samples tell of.
  static func october(_ day: Int) -> Self {
    guard let day = Self(year: 2_026, month: 10, day: day) else {
      fatalError("October has no such day.")
    }
    return day
  }
}

// snippet.field
final class Opening: Application {
  var day: CalendarDay
  let today: CalendarDay

  var body: some View {
    DatePicker(
      "Opens", selection: Binding(get: { self.day }, set: { self.day = $0 }), in: today...
    )
    .today(today)
  }

  init(today: CalendarDay) {
    day = today
    self.today = today
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.calendar
struct Feast: View {
  let day: Binding<CalendarDay>
  let birthdays: [CalendarDay]
  let bathDay: CalendarDay

  var body: some View {
    DatePicker(selection: day)
      .marks(marks)
      .note("The hippo is bathed on a day with a warning.")
      .datePickerStyle(.calendar)
  }

  private var marks: [CalendarDay: Tone] {
    var marks: [CalendarDay: Tone] = [bathDay: .warning]
    for birthday in birthdays {
      marks[birthday] = .accent
    }
    return marks
  }
}
// snippet.end

// snippet.optional
final class Checkup: Application {
  var day: CalendarDay?
  let today: CalendarDay

  var body: some View {
    DatePicker("Vet", selection: Binding(get: { self.day }, set: { self.day = $0 }))
      .today(today)
      .placeholder("No visit yet")
  }

  init(today: CalendarDay) {
    self.today = today
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.range
final class Holiday: Application {
  var away: ClosedRange<CalendarDay>?
  let today: CalendarDay

  var body: some View {
    DatePicker("Away", selection: Binding(get: { self.away }, set: { self.away = $0 }))
      .today(today)
      .datePickerStyle(.calendar)
  }

  init(today: CalendarDay) {
    self.today = today
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.month
final class Migration: Application {
  var day: CalendarDay
  var month: CalendarMonth
  var isOpen = false

  var body: some View {
    VStack(spacing: 1) {
      Button("When do the geese go?") {
        self.month = CalendarMonth(of: self.day)
        self.isOpen = true
      }
      DatePicker("Geese", selection: Binding(get: { self.day }, set: { self.day = $0 }))
        .month(Binding(get: { self.month }, set: { self.month = $0 }))
        .open(Binding(get: { self.isOpen }, set: { self.isOpen = $0 }))
    }
  }

  init(day: CalendarDay) {
    self.day = day
    month = CalendarMonth(of: day)
  }

  func apply(_ event: InputEvent) {}
}
// snippet.end

// snippet.disabled
struct Hibernation: View {
  let wakes: Binding<CalendarDay>

  var body: some View {
    DatePicker("Wakes", selection: wakes)
      .disabled(reason: "Nobody wakes the bear")
  }
}
// snippet.end

final class Page<Content: View>: Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

@MainActor
func use<App: Application>(
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String],
  _ app: @escaping @MainActor () -> App
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)], make: app)
}

use("date-picker-field", 32, 2, after: []) { Opening(today: .october(14)) }
use("date-picker-open", 32, 12, after: ["key Enter"]) { Opening(today: .october(14)) }
picture("date-picker-calendar", 30, 10) {
  Feast(
    day: .constant(.october(16)), birthdays: [.october(8), .october(20)],
    bathDay: .october(23))
}
use("date-picker-optional", 32, 2, after: []) { Checkup(today: .october(14)) }
use("date-picker-first", 36, 9, after: ["key ArrowDown", "key Enter", "key ArrowUp"]) {
  Holiday(today: .october(14))
}
use(
  "date-picker-range", 36, 9,
  after: ["key ArrowDown", "key Enter", "key ArrowUp", "key ArrowUp", "key Enter"]
) { Holiday(today: .october(14)) }
use("date-picker-month", 32, 14, after: ["key Enter"]) { Migration(day: .october(28)) }
picture("date-picker-disabled", 32, 3) {
  Hibernation(wakes: Binding(get: { .october(30) }, set: { _ in }))
}
card("date-picker-card") {
  DatePicker(selection: .constant(.october(16))).today(.october(14))
    .datePickerStyle(.calendar)
}
await HarnessCLI.main(registry: pages)
