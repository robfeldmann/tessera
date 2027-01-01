// The sample on the TesseraLocales page: a keeper's calendar in the keeper's language.

import Foundation
import Tessera
import TesseraHarness
import TesseraLocales

// snippet.locale
#if canImport(Darwin)
  let locale = Locale.current
#else
  let locale = Locale(environment: ProcessInfo.processInfo.environment) ?? .current
#endif
// snippet.end

// snippet.words
var words = Wording().locale(locale)
words.dates.pickDate = "Day of the visit"
words.legend.back = "to the gate"
// snippet.end

// snippet.view
struct Zoo: View {
  let words: Wording

  var body: some View {
    Months().wording(words)
  }
}
// snippet.end

/// Lists the months by the names a calendar has.
struct Months: View {
  var body: some View {
    EnvironmentReader { environment in
      VStack {
        ForEach(environment.wording.dates.monthNames, id: \.self) { Text($0) }
      }
    }
  }
}

// snippet.day
struct Visit: View {
  let day: Binding<CalendarDay>

  var body: some View {
    DatePicker("Visit", selection: day)
      .today(CalendarDay(Date()))
  }

  /// When the gate opens: nine hours into the day.
  var gateOpens: Date {
    Date(day.wrappedValue).addingTimeInterval(9 * 60 * 60)
  }
}
// snippet.end

final class Page: Application {
  let body: Zoo

  init(words: Wording) {
    body = Zoo(words: words)
  }

  func apply(_ event: InputEvent) {}
}

var apps = ApplicationRegistry()
// The picture names its language, so it is the same on every machine.
let french = Wording().locale(Locale(identifier: "fr_FR"))
apps.register("months", viewports: [.custom(TerminalSize(columns: 20, rows: 12))]) {
  Page(words: french)
}
await HarnessCLI.main(registry: apps)
