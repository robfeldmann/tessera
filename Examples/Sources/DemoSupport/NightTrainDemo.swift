import Foundation
import Tessera
import TesseraHarness

/// `night-train`: a booking desk for a sleeper train, in five languages.
///
/// The names of months and days, the order of a date, the day a week starts on and the marks
/// in a number come from `Wording().locale(_:)`. The words of the desk are its own, in
/// `NightTrainWords.swift`.
///
/// The calendar takes the night out and the night back, and the field under it the day to pay
/// by. Each night away lights a window of the train, which is drawn smaller in a low window.
/// `n` takes the next language, `=` puts everything back, and `q` quits.
final class NightTrainDemo: Demo {
  private enum Place { case language, journey, payment }

  /// What a person can change, all of which `=` puts back.
  private struct Setup {
    var language = DeskLanguage.english
    var journey = NightJourney()
    var focus: Place? = .journey
  }

  /// What the desk gains as the window gets taller, in this order.
  private enum Extra: CaseIterable {
    /// Both nights on the ticket.
    case nights
    /// The small train: first its windows, and later its wheels and its roof.
    case train
    case gapOverTicket, note, wheels, roof, gapUnderTrain
    /// The large train, with a blank row over it.
    case largeTrain
    /// The ticket in its frame.
    case wholeTicket
    /// The field under its label, apart from the calendar.
    case openField
    case gapOverLegend
  }

  static let name = "night-train"
  static let summary = "A night train in five languages"
  static let views = ["DatePicker"]
  static let sources = [
    "DemoSupport/NightTrain.swift", "DemoSupport/NightTrainDemo.swift",
    "DemoSupport/NightTrainWords.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<NightTrainDemo>] = []

  private static let marks = Dictionary(
    uniqueKeysWithValues: NightJourney.nearlyFull.map { ($0, Tone.warning) })

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  /// Another calendar for each reset, so the month it shows is put back too.
  private var resets = 0
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var words: DeskWords { setup.language.words }

  // MARK: Room

  /// Whether the ticket stands beside the calendar, with room for the longest date.
  private var isWide: Bool { size.columns >= 75 }

  /// The extras there is room for, up to the first that does not fit, and the rows of the
  /// train, which gets what is left.
  private var room: (extras: Set<Extra>, trainRows: Int) {
    // The head, the calendar, the field and the legend, and the price under them.
    var left = size.rows - (isWide ? 11 : 12)
    var extras: Set<Extra> = []
    for extra in Extra.allCases {
      guard rows(for: extra) <= left else { break }
      left -= rows(for: extra)
      extras.insert(extra)
    }
    let train =
      extras.contains(.largeTrain)
      ? 6 : extras.intersection([.train, .wheels, .roof]).count
    // In a tall window the desk does not sink to the bottom.
    return (extras, min(train + left, max(8, (train + left) * 2 / 3)))
  }

  /// The columns left of the desk, which stands in the middle of a wide window.
  private var margin: Int { isWide ? max(0, (size.columns - 79) / 2) : 0 }

  // MARK: Body

  var body: some View {
    let (extras, trainRows) = room
    let form: NightTicket.Form =
      extras.contains(.wholeTicket) ? .whole : extras.contains(.nights) ? .lines : .price
    let controlRows =
      9 + (extras.contains(.note) ? 1 : 0) + (extras.contains(.openField) ? 2 : 0)
    VStack(alignment: .leading, spacing: 0) {
      languages.padding(EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: 0))
      if extras.contains(.largeTrain) { Text("") }
      if trainRows > 0 {
        NightTrainPicture(
          nights: setup.journey.count, isLarge: extras.contains(.largeTrain),
          size: TerminalSize(columns: size.columns, rows: trainRows))
      }
      if extras.contains(.gapUnderTrain) { Text("") }
      // One tree for every size, so a night half picked stays when the window changes.
      ZStack(alignment: .topLeading) {
        controls(hasNote: extras.contains(.note), isOpen: extras.contains(.openField))
          .frame(width: isWide ? 35 : size.columns)
        NightTicket(
          journey: setup.journey, language: setup.language, form: isWide ? .whole : form,
          width: isWide ? min(43, size.columns - 36) : form == .whole ? 39 : 38
        )
        .padding(
          EdgeInsets(
            top: isWide ? 0 : controlRows + (extras.contains(.gapOverTicket) ? 1 : 0),
            leading: isWide ? 36 : form == .whole ? 0 : 1, bottom: 0, trailing: 0))
      }
      .padding(EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: 0))
      Spacer()
      KeyLegend()
    }
    .keyBinding("=", label: words.reset, priority: 505) { self.reset() }
    .keyBinding("q", label: words.quit, priority: 560) { self.quitRequested = true }
    .wording(setup.language.wording)
  }

  /// Every language by its own name, or a menu of them where there is no room for the row.
  @ViewBuilder private var languages: some View {
    if isWide {
      languageSetting
    } else {
      HStack(spacing: 1) {
        Text([TextSpan("n", style: Style(attributes: .bold))])
        Picker(selection: bind(\.language)) {
          for language in DeskLanguage.allCases {
            Text(language.name).tag(language)
          }
        }
        .pickerStyle(.menu)
        .focused(bind(\.focus), equals: .language)
        .tabStopName(words.language)
      }
    }
  }

  private var languageSetting: DemoSetting<DeskLanguage> {
    DemoSetting(
      words.language.capitalized, key: "n", choice: setup.language, title: \.name
    ) { self.setup.language = $0 }
  }

  private var nights: Binding<ClosedRange<CalendarDay>?> {
    Binding(
      get: { self.setup.journey.nights },
      set: { picked in
        if let picked { self.setup.journey.book(picked) }
      })
  }

  init() {}

  /// The head shows the key of the language, so it is read here: a key binding would list it
  /// in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key)
    where key.code == .character("n") && key.kind != .release && key.modifiers.isEmpty:
      setup.language = setup.language.next
    default: break
    }
  }

  /// The rows `extra` takes. The ticket beside the calendar takes none.
  private func rows(for extra: Extra) -> Int {
    switch extra {
    case .nights: isWide ? 0 : 2
    case .gapOverTicket: isWide ? 0 : 1
    case .wholeTicket: isWide ? 0 : 6
    case .largeTrain: 4
    case .openField: 2
    case .train, .note, .wheels, .roof, .gapUnderTrain, .gapOverLegend: 1
    }
  }

  private func controls(hasNote: Bool, isOpen: Bool) -> some View {
    VStack(alignment: .leading, spacing: isOpen ? 1 : 0) {
      DatePicker(selection: nights, in: NightJourney.today...NightJourney.last)
        .today(NightJourney.today)
        .marks(Self.marks)
        .note(hasNote ? words.nearlyFull : nil)
        .datePickerStyle(.calendar)
        .focused(bind(\.focus), equals: .journey)
        .tabStopName(words.journey)
      Field(words.payBy) {
        DatePicker(
          selection: bind(\.journey.payBy),
          in: NightJourney.today...setup.journey.nights.lowerBound
        )
        .today(NightJourney.today)
      }
      .labelWidth(.characters(11))
      .fieldStyle(isOpen ? .stacked : .grid)
      .focused(bind(\.focus), equals: .payment)
      .tabStopName(words.payment)
    }
    .id(resets)
  }

  private func reset() {
    resets += 1
    setup = Setup()
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }
}
