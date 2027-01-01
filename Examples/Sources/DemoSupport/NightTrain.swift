import Foundation
import Tessera
import TesseraLocales

extension CalendarDay {
  /// A day the demo names, which the calendar has.
  fileprivate static func of(_ month: Int, _ day: Int) -> Self {
    guard let day = Self(year: 2_026, month: month, day: day) else {
      fatalError("2026 has no such day.")
    }
    return day
  }

  fileprivate func adding(days: Int) -> Self {
    Self(Date(self, in: .gmt).addingTimeInterval(Double(days) * 86_400), in: .gmt)
  }
}

/// A cabin there and back on the sleeper from Vienna to Paris.
struct NightJourney {
  /// The day the desk is open, always the same.
  static let today = CalendarDay.of(10, 6)
  /// The last night of the timetable.
  static let last = CalendarDay.of(12, 12)
  /// The nights with few cabins left.
  static let nearlyFull: Set = [
    CalendarDay.of(10, 9), .of(10, 10), .of(10, 23), .of(10, 24), .of(10, 30), .of(11, 6),
    .of(11, 20), .of(11, 21), .of(12, 4), .of(12, 5), .of(12, 11),
  ]

  /// The night out and the night back.
  private(set) var nights = CalendarDay.of(10, 14)...CalendarDay.of(10, 19)
  /// The day the cabin has to be paid by, which is never after the night out.
  var payBy = CalendarDay.of(10, 9)

  var count: Int {
    Int(
      Date(nights.upperBound, in: .gmt).timeIntervalSince(
        Date(nights.lowerBound, in: .gmt)) / 86_400)
  }

  /// The cabin both ways, the luggage kept for each night between, and more for a night
  /// that is nearly full.
  var cents: Int {
    let dear = [nights.lowerBound, nights.upperBound].count(
      where: Self.nearlyFull.contains)
    return 111_200 + 2_450 * count + 8_500 * dear
  }

  /// Books other nights. No train is back in the night it leaves, so a night picked twice is
  /// followed by the next one, or the last of the timetable follows the one before.
  mutating func book(_ picked: ClosedRange<CalendarDay>) {
    nights = picked
    if picked.lowerBound == picked.upperBound {
      nights =
        picked.upperBound < Self.last
        ? picked.lowerBound...picked.upperBound.adding(days: 1)
        : picked.lowerBound.adding(days: -1)...picked.upperBound
    }
    payBy = min(payBy, nights.lowerBound)
  }
}

/// The train under the night sky. Each night away lights a window, from the front; when there
/// are more nights than windows, all are lit and the train runs on past the left edge.
struct NightTrainPicture: View {
  private enum Ink {
    case sky, star, moon, steel, wall, lit, dark, rail

    var style: Style {
      let night = Color.rgb(22, 26, 56)
      let wall = Color.rgb(38, 46, 92)
      return switch self {
      case .sky: Style(background: night)
      case .star: Style(foreground: .rgb(140, 152, 204), background: night)
      case .moon: Style(foreground: .rgb(250, 236, 196), background: night)
      case .steel: Style(foreground: .rgb(122, 138, 198), background: night)
      case .wall: Style(background: wall)
      case .lit: Style(foreground: .rgb(255, 205, 112), background: wall)
      case .dark: Style(foreground: .rgb(78, 90, 146), background: wall)
      case .rail: Style(foreground: .rgb(84, 96, 150), background: night)
      }
    }
  }

  /// A drawing of the train, whose `▒` are its windows.
  private struct Model {
    let engine: [String]
    let carriage: [String]
    let lit: Character
    let dark: Character
  }

  private static let large = Model(
    engine: [
      "╭─────────╮    ",
      "│      ▒▒ ╰╮   ",
      "╰─●●───●●──╯   ",
      "━━━━━━━━━━━━━━━",
    ],
    carriage: [
      "╭────────────────╮ ",
      "│ ▒▒ ▒▒ ▒▒ ▒▒ ▒▒ │═",
      "╰─●●──────────●●─╯ ",
      "━━━━━━━━━━━━━━━━━━━",
    ], lit: "█", dark: "▒")
  private static let small = Model(
    engine: [
      "╭──────╮     ",
      "│     ▒ ╲    ",
      "━●●━━━●●━━━━━",
    ],
    carriage: [
      "╭─────────╮ ",
      "│▒ ▒ ▒ ▒ ▒│═",
      "━●●━━━━━●●━━",
    ], lit: "■", dark: "□")
  private static let ascii: [Character: Character] = [
    "╭": ".", "╮": ".", "╰": "'", "╯": "'", "─": "-", "│": "|", "═": "=", "●": "o",
    "█": "#", "▒": ":", "■": "#", "□": ":", "╲": "\\", "·": ".", "✦": "*", "☾": "C",
    "━": "=",
  ]

  let nights: Int
  let isLarge: Bool
  let size: TerminalSize

  private var model: Model { isLarge ? Self.large : Self.small }
  /// The rows of the model there is room for: the windows first, then the wheels, then the
  /// roof.
  private var modelRows: Range<Int> {
    size.rows < 3 ? 1..<size.rows + 1 : model.engine.indices
  }
  private var skyRows: Int { size.rows - modelRows.count }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<size.rows), id: \.self) { row in
        Text(
          Self.spans(
            row < skyRows ? sky(row) : train(modelRows.lowerBound + row - skyRows)))
      }
    }
  }

  /// `cells` with the blanks between two walls in the color of the coach.
  private static func walled(_ cells: [(Character, Ink)]) -> [(Character, Ink)] {
    guard let first = cells.firstIndex(where: { $0.0 != " " }),
      let last = cells.lastIndex(where: { $0.0 != " " }),
      cells.contains(where: { $0.0 == "│" })
    else {
      return cells
    }
    return cells.enumerated().map { index, cell in
      cell.0 == " " && (first...last).contains(index) ? (" ", .wall) : cell
    }
  }

  /// Cells of one ink are one span.
  private static func spans(_ cells: [(Character, Ink)]) -> [TextSpan] {
    var spans: [TextSpan] = []
    var rest = cells[...]
    while let ink = rest.first?.1 {
      let run = rest.prefix { $0.1 == ink }
      var span = TextSpan(
        String(run.map(\.0)), ascii: String(run.map { ascii[$0.0] ?? $0.0 }))
      span.style = ink.style
      spans.append(span)
      rest = rest.dropFirst(run.count)
    }
    return spans
  }

  /// A row of the engine at the right and as many carriages as there is room for, the last
  /// one cut.
  private func train(_ row: Int) -> [(Character, Ink)] {
    let engine = model.engine[row]
    let carriage = model.carriage[row]
    let front = size.columns - engine.count
    let coaches = String(repeating: carriage, count: front / carriage.count + 1)
    var window = 0
    var isGlass = false
    let marks = (coaches.suffix(front) + engine).reversed()
    var cells = Self.walled(
      marks.map { mark -> (Character, Ink) in
        // The driver has no lamp on, and the windows count from the front.
        if mark == "▒", !isGlass { window += 1 }
        isGlass = mark == "▒"
        switch mark {
        case "▒":
          let isLit = window > 1 && window <= nights + 1
          return (isLit ? model.lit : model.dark, isLit ? .lit : .dark)
        case " ": return (" ", .sky)
        case "━": return (mark, .rail)
        default: return (mark, .steel)
        }
      }.reversed())
    // With no sky over the train, the moon stands ahead of it.
    if skyRows == 0, row == modelRows.lowerBound {
      cells[size.columns - 2] = ("☾", .moon)
    }
    return cells
  }

  private func sky(_ row: Int) -> [(Character, Ink)] {
    let moon = size.columns * 4 / 5
    return (0..<size.columns).map { column in
      if row == skyRows / 3, column == moon {
        return ("☾", .moon)
      }
      // Stars that look strewn, and never near the moon.
      let place = (column * 37 + row * 53 + column * column * 11 + row * column * 7) % 97
      guard abs(column - moon) > 3, place < 4 else {
        return (" ", .sky)
      }
      return (place == 0 ? "✦" : "·", .star)
    }
  }
}

/// What the desk prints: the route, both nights written out, and the price under a
/// perforation.
struct NightTicket: View {
  enum Form { case whole, lines, price }

  let journey: NightJourney
  let language: DeskLanguage
  let form: Form
  let width: Int

  private var words: DeskWords { language.words }

  var body: some View {
    EnvironmentReader { environment in
      let wording = environment.wording
      VStack(alignment: .leading, spacing: 0) {
        switch form {
        case .whole:
          edge("╭", "─", "╮", ascii: ".", "-", ".")
          row { route }
          row { Text("") }
          row { line(words.out, language.written(journey.nights.lowerBound)) }
          row { line(words.back, language.written(journey.nights.upperBound)) }
          edge("╰", " ╌", "╯", ascii: "'", " -", "'")
          edge("╭", " ", "╮", ascii: ".", " ", ".")
          row { price(wording) }
          edge("╰", "─", "╯", ascii: "'", "-", "'")
        case .lines:
          line(words.out, language.written(journey.nights.lowerBound))
          line(words.back, language.written(journey.nights.upperBound))
          price(wording)
        case .price:
          price(wording)
        }
      }
      .frame(width: width)
    }
  }

  private var route: some View {
    HStack(spacing: 0) {
      Text([TextSpan(words.train, tokens: [.strong])])
      Spacer()
      Text([TextSpan(words.from), TextSpan(" → ", ascii: " > "), TextSpan(words.to)])
    }
  }

  private var side: some View { Text([TextSpan("│", ascii: "|", tokens: [.muted])]) }

  private func line(_ name: String, _ day: String) -> some View {
    HStack(spacing: 0) {
      Text([TextSpan(name, tokens: [.muted])]).frame(width: 11)
      Text(day)
      Spacer()
    }
  }

  private func price(_ wording: Wording) -> some View {
    HStack(spacing: 0) {
      Text(words.nights(journey.count))
      Spacer()
      Text([TextSpan(words.euro(wording.amount(journey.cents)), tokens: [.strong])])
    }
  }

  private func row(@ViewBuilder _ content: () -> some View) -> some View {
    HStack(spacing: 1) {
      side
      content().frame(width: width - 4)
      side
    }
  }

  private func edge(
    _ first: String, _ middle: String, _ last: String, ascii asciiFirst: String,
    _ asciiMiddle: String, _ asciiLast: String
  ) -> some View {
    func filled(_ mark: String) -> String {
      String(String(repeating: mark, count: width).prefix(width - 2))
    }
    return Text([
      TextSpan(
        first + filled(middle) + last,
        ascii: asciiFirst + filled(asciiMiddle) + asciiLast,
        tokens: [.muted])
    ])
  }
}
