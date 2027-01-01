import Observation
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

private let presets = [
  CalendarPreset("today", label: "Today"),
  CalendarPreset("yesterday", label: "Yesterday"),
  CalendarPreset("7d", label: "Past week"),
  CalendarPreset("30d", label: "Past month"),
  CalendarPreset("custom", label: "Custom…"),
]

private let deployMarks = [
  CalendarMark("2026-10-08"), CalendarMark("2026-10-14", tone: .warning),
]

@Observable
private final class Form {
  var isWeek = false
  var picked: [CalendarValue] = []
}

/// One calendar whose program holds its value, its preset and its month, and takes every
/// event the calendar sends unless it is told to answer none.
@MainActor
private final class CalendarApp: @MainActor Application {
  var value: CalendarValue?
  var preset: String?
  var month: String?
  var cursor: String?
  var earliest: String?
  var latest: String?
  var today: String?
  var picked: [CalendarValue] = []
  var chosenPresets: [String] = []
  var months: [String] = []
  let answers: Bool
  let isReadOnly: Bool
  /// Whether another calendar stands above this one and so has the focus at first.
  let isSecond: Bool
  var keyed: (@MainActor (CalendarApp) -> Void)?
  private let shape: @MainActor (CalendarControl) -> CalendarControl

  var body: some View {
    VStack(spacing: .md) {
      if isSecond {
        CalendarControl(.day("2026-10-01")).week().onChange { _ in }
      }
      shape(calendar)
    }
  }

  private var calendar: CalendarControl {
    var calendar = CalendarControl(value).preset(preset)
    if let month {
      calendar = calendar.month(month)
    }
    if let cursor {
      calendar = calendar.cursor(cursor)
    }
    calendar = calendar.earliest(earliest).latest(latest)
    if let today {
      calendar = calendar.today(today)
    }
    guard !isReadOnly else {
      return calendar
    }
    return
      calendar
      .onChange {
        self.picked.append($0)
        if self.answers {
          self.value = $0
        }
      }
      .onSelect {
        self.chosenPresets.append($0)
        if self.answers {
          self.preset = $0
        }
      }
      .onMonth { self.months.append($0) }
  }

  init(
    _ value: CalendarValue? = .range("2026-10-12", "2026-10-16"),
    preset: String? = nil,
    month: String? = nil,
    answers: Bool = true,
    isReadOnly: Bool = false,
    isSecond: Bool = false,
    shape: @escaping @MainActor (CalendarControl) -> CalendarControl = {
      $0.today("2026-10-30")
    }
  ) {
    self.value = value
    self.preset = preset
    self.month = month
    self.answers = answers
    self.isReadOnly = isReadOnly
    self.isSecond = isSecond
    self.shape = shape
  }

  /// A key the calendar does not take reaches the program, which changes a prop.
  func apply(_ event: InputEvent) {
    keyed?(self)
  }
}

/// The page's two calendars side by side: a range, and a single day with limits, marks and a
/// note.
@MainActor
private final class PairApp: @MainActor Application {
  var first: CalendarValue = .range("2026-10-12", "2026-10-16")
  var firstMonth = "2026-10"
  var second: CalendarValue = .day("2026-10-21")
  private let isAtRest: Bool

  var body: some View {
    let range = CalendarControl(first).range().month(firstMonth).today("2026-10-30")
    let day = CalendarControl(second)
      .earliest("2026-10-06")
      .latest("2026-10-27")
      .weekStart(.sunday)
      .marks(deployMarks)
      .note("Builds run Mon–Wed · 3 queued")
    HStack(spacing: .lg) {
      if isAtRest {
        range
        day
      } else {
        range.onChange { self.first = $0 }
        day.onChange { self.second = $0 }
      }
    }
  }

  init(isAtRest: Bool = false) {
    self.isAtRest = isAtRest
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func weekCalendar(_ calendar: CalendarControl) -> CalendarControl {
  calendar.week().range().presets(presets).note("7 days · 1,052 jobs")
}

/// The page's week state: a range with only its start picked, a week with presets and a strip
/// alone.
@MainActor
private var weekState: some View {
  VStack(spacing: .md) {
    CalendarControl(.range("2026-10-12", nil))
      .range()
      .month("2026-10")
      .today("2026-10-12")
      .marks([CalendarMark("2026-10-19", tone: .success)])
    weekCalendar(CalendarControl(.range("2026-10-24", "2026-10-30")).preset("7d"))
    CalendarControl(.day("2026-10-27")).week().today("2026-10-30")
  }
}

/// The page's preview: a month with a range, one with limits and marks, and a week.
@MainActor
private var preview: some View {
  VStack(spacing: .md) {
    CalendarControl(.range("2026-10-12", "2026-10-16")).range().today("2026-10-30")
      .month("2026-10")
    CalendarControl(.day("2026-10-21"))
      .earliest("2026-10-06")
      .latest("2026-10-27")
      .weekStart(.sunday)
      .today("2026-10-30")
      .marks(deployMarks)
      .note("3 pickups booked, Tue to Thursday")
    CalendarControl(.range("2026-10-24", "2026-10-30"))
      .week()
      .range()
      .today("2026-10-30")
      .preset("7d")
      .presets([
        CalendarPreset("today", label: "Today"),
        CalendarPreset("7d", label: "Last 7 days"),
        CalendarPreset("30d", label: "Last 30 days"),
      ])
      .note("7 days · 1,284 jobs")
  }
}

/// A row of the page's sizing table: what a calendar is, what it is offered, and what it
/// takes.
struct SizeRow: Sendable {
  var isWeek = false
  var presets: [CalendarPreset] = []
  var note: String?
  var width: Int?
  let size: (Int, Int)
}

// MARK: - Wireframes

/// From the 16th, where the focus puts the cursor, five days on to the 21st.
private let toTheTwentyFirst: [KeyCode] = [.tab, .right, .right, .right, .right, .right]

/// The calendar of the ASCII and no colour frames: a range, limits and marks.
@MainActor
private var degradedApp: CalendarApp {
  CalendarApp {
    $0.range().today("2026-10-30").earliest("2026-10-06").marks(deployMarks)
  }
}

/// The difference between what `app` shows after `keys` and `wireframe`, or `nil` when they
/// are the same cell for cell.
@MainActor
private func difference(
  from wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  keys: [KeyCode] = [], app: @escaping @MainActor () -> CalendarApp
) async throws -> String? {
  let screen = try await listScreen(
    of: app, columns: columns, rows: wireframe.rowCount, profile: profile,
    keys: keys.map { listKey($0) })
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true)
    .map { "\($0)" }
}

// MARK: - Driving

/// A calendar app's graph, and the events it is given one at a time.
@MainActor
private struct Driven {
  let app: CalendarApp
  let graph: ViewGraph

  /// The first row of the calendar under test.
  private var top: Int {
    node?.frame.origin.row ?? 0
  }

  private var node: NodeDiagnostics? {
    graph.diagnostics.nodes.last { $0.viewDescription?.role == "calendarView" }
  }

  var identity: NodeIdentity? { node?.identity }

  var month: String? { state("month") }
  var cursor: String? { state("cursor") }
  var firstEnd: String? { state("firstEnd") }
  var isFocused: Bool { node?.isFocused == true }

  init(_ app: CalendarApp, columns: Int = 40, rows: Int = 14) {
    self.app = app
    graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = Step.run(
      app, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
    return disposition
  }

  func send(_ codes: [KeyCode]) {
    for code in codes {
      send(listKey(code))
    }
  }

  /// Presses the left button on one of the calendar's own cells.
  @discardableResult
  func press(column: Int, row: Int) -> EventDisposition {
    send(listClick(column: column, row: top + row))
  }

  /// Presses and releases the left button on one cell.
  func click(column: Int, row: Int) {
    press(column: column, row: row)
    release(column: column, row: row)
  }

  func drag(column: Int, row: Int) {
    send(pointer(.drag(.left), column: column, row: row))
  }

  func move(column: Int, row: Int) {
    send(pointer(.move, column: column, row: row))
  }

  func release(column: Int, row: Int) {
    send(pointer(.release(.left), column: column, row: row))
  }

  private func pointer(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
    .mouse(
      MouseEvent(kind: kind, position: TerminalPosition(column: column, row: top + row)))
  }

  private func state(_ name: String) -> String? {
    guard case .string(let text)? = node?.viewState[name] else {
      return nil
    }
    return text
  }

  /// The `selection` prop the calendar was last drawn with.
  func value(_ prop: String) -> DescriptionValue? {
    node?.viewDescription?.props[prop]
  }

  /// The `selection` prop a calendar of `value` states.
  func value(_ prop: String, of value: CalendarValue) throws -> DescriptionValue? {
    try describedRoot(CalendarControl(value)).viewDescription?.props[prop]
  }
}

private func mouse(_ kind: MouseEventKind, _ cell: (column: Int, row: Int)) -> InputEvent
{
  .mouse(
    MouseEvent(
      kind: kind, position: TerminalPosition(column: cell.column, row: cell.row)))
}

private func hover(_ cell: (column: Int, row: Int)) -> InputEvent {
  mouse(.move, cell)
}

private final class HoverScreens {
  var taken: [String] = []
}

/// The styled cells of `app`, alone on the screen, at first and after each of `events`.
@MainActor
private func hoverScreens(
  _ app: @escaping @MainActor () -> CalendarApp, after events: [InputEvent]
) async throws -> [String] {
  var registry = ApplicationRegistry()
  registry.register("calendar", viewports: [.desktop]) { app() }
  let screens = HoverScreens()
  try await registry.withHeadlessHost(
    "calendar", at: .custom(TerminalSize(columns: 44, rows: 12)),
    terminal: TerminalProfile(colors: .truecolor, theme: .probe)
  ) { host in
    screens.taken.append(try host.screen.styledGridText())
    for event in events {
      try await host.send(event, queued: [])
      screens.taken.append(try host.screen.styledGridText())
    }
  }
  return screens.taken
}

/// The cell of the two digits of the `index`th cell of a month grid's weeks, counting blanks.
private func cell(_ index: Int) -> (column: Int, row: Int) {
  (index % 7 * 4 + 1, 2 + index / 7)
}

/// The cell of a day of October 2026 in a grid that starts on Monday.
private func october(_ day: Int) -> (column: Int, row: Int) {
  cell(day + 2)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Calendar kind` {
  // MARK: The page's wireframes

  @Test
  func `limits the wrong way round leave a day where it is`() throws {
    let day = try #require(CalendarDay("2026-10-15"))
    let clamped = day.clamped(
      earliest: CalendarDay("2026-10-20"), latest: CalendarDay("2026-10-10"))

    #expect(clamped == day)
  }

  // MARK: Hover

  @Test(arguments: [false, true])
  func `only a calendar that takes a press asks for the pointer's movements`(
    isReadOnly: Bool
  ) {
    let driven = Driven(CalendarApp(isReadOnly: isReadOnly))

    #expect((driven.graph.pointerTracking == .motion) != isReadOnly)
  }

  @Test
  func `a move from one day to the next evaluates the calendar's body and no other`() {
    let driven = Driven(CalendarApp())
    let first = october(20)

    driven.move(column: first.column, row: first.row)
    driven.move(column: october(21).column, row: october(21).row)
    #expect(driven.graph.statistics.bodyEvaluations == 1)

    driven.move(column: october(21).column + 1, row: october(21).row)
    #expect(driven.graph.statistics.bodyEvaluations == 0)
  }

  @Test
  func `a day outside the limits, a blank cell and a step light nothing`() async throws {
    let taken = try await hoverScreens(
      { CalendarApp(month: "2026-10") { $0.earliest("2026-10-06") } },
      after: [
        hover(october(5)), hover(cell(0)), hover((22, 0)), hover((26, 0)), hover((3, 1)),
        hover(october(20)),
      ])

    #expect(taken.dropFirst().dropLast().allSatisfy { $0 == taken[0] })
    #expect(taken.last != taken[0])
  }

  @Test
  func `a chosen day, a day inside the range and the active preset draw no hover`()
    async throws
  {
    let month = try await hoverScreens(
      { CalendarApp() }, after: [hover(october(12)), hover(october(14))])
    let week = try await hoverScreens(
      { CalendarApp(preset: "7d", shape: weekCalendar) },
      after: [hover((3, 2)), hover((3, 0))])

    #expect(month.allSatisfy { $0 == month[0] })
    #expect(week[1] == week[0])
    #expect(week[2] != week[0])
  }

  @Test
  func `a read-only calendar lights nothing under the pointer`() async throws {
    let taken = try await hoverScreens(
      { CalendarApp(isReadOnly: true) }, after: [hover(october(20))])

    #expect(taken[1] == taken[0])
  }

  @Test(arguments: [("default-80", 80), ("default-40", 40)])
  func `the default state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(
      kind: "calendar", id: id, columns: columns, keys: [listKey(.tab)]
    ) { PairApp() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("default-step-1-80", 80), ("default-step-1-40", 40)])
  func `a month and a day the program moved are drawn at rest`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "calendar", id: id, columns: columns
    ) {
      let app = PairApp(isAtRest: true)
      app.first = .range("2026-11-02", "2026-11-06")
      app.firstMonth = "2026-11"
      app.second = .day("2026-10-22")
      return app
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("week-80", 80), ("week-40", 40)])
  func `the week state is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "calendar", id: id, columns: columns
    ) { weekState }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "calendar", id: id, columns: columns
    ) { preview }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the cursor moved off a range leaves the range drawn`() async throws {
    let difference = try await listDifference(
      kind: "calendar", id: "focused-28", columns: 28,
      keys: [listKey(.tab), listKey(.down), listKey(.left), listKey(.left)]
    ) { CalendarApp { $0.range().today("2026-10-30") } }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the focused week is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/kinds/calendar.md", "focused-week-80")

    let difference = try await difference(
      from: wireframe, columns: 80, keys: [.tab]
    ) {
      CalendarApp(.range("2026-10-24", "2026-10-30"), preset: "7d", shape: weekCalendar)
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `a range being picked runs from its first end to the cursor`() async throws {
    // From the 16th: four days on to the 20th, pick it, then nine days on to the 29th.
    let keys: [KeyCode] = [
      .tab, .right, .right, .right, .right, .enter, .down, .right, .right,
    ]
    let difference = try await listDifference(
      kind: "calendar", id: "picking-28", columns: 28, keys: keys.map { listKey($0) }
    ) { CalendarApp { $0.range().today("2026-10-30") } }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `a month in 28 columns is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/calendar.md", "narrow-28")

    let difference = try await difference(from: wireframe, columns: 28) {
      CalendarApp(.day("2026-10-21"), isReadOnly: true)
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the calendar in ASCII is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/calendar.md", "ascii-28")

    let difference = try await difference(
      from: wireframe, columns: 28, profile: listProbeASCII, keys: toTheTwentyFirst
    ) { degradedApp }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [listProbe, listProbeASCII, listNoColour])
  func `today's parens draw as a pair or not at all`(
    profile: TerminalProfile
  ) async throws {
    let isASCII = profile == listProbeASCII
    func screen(today: String, keys: [KeyCode] = []) async throws -> String {
      try await listScreen(
        of: {
          CalendarApp { $0.range().today(today).marks(deployMarks) }
        }, columns: 28, rows: 8, profile: profile, keys: keys.map { listKey($0) }
      ).textRows.dropFirst(2).joined(separator: "\n")
    }

    let plain = try await screen(today: "2026-10-21")
    #expect(plain.contains("(21)"))

    // The cursor takes the left side, a mark the right, and the cap of an end its own.
    for (today, keys, cell) in [
      ("2026-10-21", toTheTwentyFirst, isASCII ? ">21 " : "❯21 "),
      ("2026-10-08", [], isASCII ? " 8* " : " 8• "),
      ("2026-10-16", [], isASCII ? "16]" : "16▌"),
    ] {
      let drawn = try await screen(today: today, keys: keys)

      #expect(drawn.contains(cell))
      #expect(!drawn.contains("(") && !drawn.contains(")"), "\(drawn)")
    }
  }

  @Test
  func `the calendar without colour is the page's wireframe`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/calendar.md", "no-colour-28")

    let difference = try await difference(
      from: wireframe, columns: 28, profile: listNoColour, keys: toTheTwentyFirst
    ) { degradedApp }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: [
      SizeRow(width: nil, size: (28, 8)),
      SizeRow(width: 80, size: (28, 8)),
      SizeRow(width: 20, size: (28, 8)),
      SizeRow(note: "A short note", size: (28, 9)),
      SizeRow(note: "Builds run Mon–Wed · 3 queued", size: (30, 9)),
      SizeRow(note: "Builds run Mon–Wed · 3 queued", width: 28, size: (28, 10)),
      SizeRow(note: "Builds run Mon–Wed · 3 queued", width: 20, size: (30, 9)),
      SizeRow(isWeek: true, size: (28, 3)),
      SizeRow(isWeek: true, note: "7 days · 1,052 jobs", size: (28, 4)),
      SizeRow(isWeek: true, presets: presets, size: (43, 5)),
      SizeRow(isWeek: true, presets: presets, width: 40, size: (28, 9)),
      SizeRow(
        isWeek: true, presets: presets, note: "7 days · 1,052 jobs", width: 40,
        size: (28, 10)),
    ])
  func `a calendar takes the size the page's sizing table gives`(row: SizeRow) {
    let layout = CalendarLayout(
      isWeek: row.isWeek, presets: row.presets, note: row.note,
      width: row.width)

    #expect(layout.size == TerminalSize(columns: row.size.0, rows: row.size.1))
  }

  // MARK: Keys

  @Test(arguments: [(false, nil), (true, "week")])
  func `a calendar is drawn as the week or the month it is sent as`(
    week: Bool, sent: String?
  ) {
    let view = CalendarControl(.day("2026-10-21")).week(week)

    #expect(sentLooks(of: "calendarView", in: view) == [sent.map { .name($0) }])
    // Only a month shows the 28th beside the 21st.
    #expect(drawnText(view, columns: 40, rows: 12).contains("28") == !week)
  }

  @Test(arguments: [80, 40])
  func `turning a calendar to a week keeps its focus and cursor, and takes a press`(
    columns: Int
  ) throws {
    let form = Form()
    let graph = ViewGraph(
      root: {
        CalendarControl(.day("2026-10-21"))
          .week(form.isWeek)
          .presets(presets)
          .onChange { form.picked.append($0) }
      }, size: TerminalSize(columns: columns, rows: 16))
    func send(_ event: InputEvent) {
      graph.layoutIfNeeded()
      _ = graph.dispatch(event)
      graph.update()
    }
    graph.layoutIfNeeded()
    send(.key(Key(code: .tab)))
    send(.key(Key(code: .left)))
    let focused = graph.focusedIdentity

    form.isWeek = true
    graph.update()

    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    send(.key(Key(code: .enter)))

    let lines = drawnText(of: graph, columns: columns, rows: 16)
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map(String.init)
    let row = try #require(lines.firstIndex { $0.contains("19") && $0.contains("18") })
    let column = try #require(lines[row].range(of: "19"))
    let position = TerminalPosition(
      column: lines[row].distance(from: lines[row].startIndex, to: column.lowerBound),
      row: row)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      send(.mouse(MouseEvent(kind: kind, position: position)))
    }

    #expect(form.picked == [.day("2026-10-20"), .day("2026-10-19")])
  }

  @Test
  func `the cursor starts on the value's last day and moves a day and a week`() {
    let driven = Driven(CalendarApp())
    #expect(driven.cursor == "2026-10-16")

    driven.send([.right, .right, .left])
    #expect(driven.cursor == "2026-10-17")
    driven.send([.down, .down, .up])
    #expect(driven.cursor == "2026-10-24")
    #expect(driven.app.picked.isEmpty)
  }

  @Test
  func `a key past the end of a month turns the page and reports the month`() {
    let driven = Driven(CalendarApp(.day("2026-10-31")))

    driven.send([.right])
    #expect(driven.cursor == "2026-11-01")
    #expect(driven.month == "2026-11")
    driven.send([.up])
    #expect(driven.cursor == "2026-10-25")
    #expect(driven.month == "2026-10")
    #expect(driven.app.months == ["2026-11", "2026-10"])
  }

  @Test
  func `page keys keep the day of the month, or its last day`() {
    let driven = Driven(CalendarApp(.day("2026-10-31")))

    driven.send([.pageDown])
    #expect(driven.cursor == "2026-11-30")
    #expect(driven.month == "2026-11")
    driven.send([.pageDown])
    #expect(driven.cursor == "2026-12-30")
    driven.send([.pageDown, .pageDown])
    #expect(driven.cursor == "2027-02-28")
    driven.send([.pageUp])
    #expect(driven.cursor == "2027-01-28")
    #expect(driven.app.months.last == "2027-01")
  }

  @Test
  func `keys stop at the limits and are still consumed`() {
    let driven = Driven(
      CalendarApp(.day("2026-10-07")) {
        $0.earliest("2026-10-06").latest("2026-10-27")
      })

    driven.send([.left])
    #expect(driven.cursor == "2026-10-06")
    #expect(driven.send(listKey(.left)) == .handled)
    #expect(driven.send(listKey(.pageUp)) == .handled)
    #expect(driven.send(listKey(.pageDown)) == .handled)
    #expect(driven.cursor == "2026-10-06")
    #expect(driven.month == "2026-10")
    // A week from the 27th would be past the limit, so it stops on the 27th.
    driven.send([.down, .down, .down, .down])
    #expect(driven.cursor == "2026-10-27")
    #expect(driven.app.months.isEmpty)
  }

  @Test
  func `a page turn into a month the limit cuts clamps the cursor`() {
    let driven = Driven(
      CalendarApp(.day("2026-10-31")) {
        $0.latest("2026-11-10")
      })

    driven.send([.pageDown])
    #expect(driven.cursor == "2026-11-10")
    #expect(driven.month == "2026-11")
  }

  @Test(
    arguments: [
      (Wording.Weekday.monday, "2026-10-12", "2026-10-18"),
      (.tuesday, "2026-10-13", "2026-10-19"),
      (.wednesday, "2026-10-14", "2026-10-20"),
      (.thursday, "2026-10-08", "2026-10-14"),
      (.friday, "2026-10-09", "2026-10-15"),
      (.saturday, "2026-10-10", "2026-10-16"),
      (.sunday, "2026-10-11", "2026-10-17"),
    ])
  func `Home and End go to the ends of the cursor's week`(
    start: Wording.Weekday, first: String, last: String
  ) {
    let driven = Driven(CalendarApp(.day("2026-10-14")) { $0.weekStart(start) })

    driven.send([.home])
    #expect(driven.cursor == first)
    driven.send([.end])
    #expect(driven.cursor == last)
  }

  @Test
  func `Home and End stay in the month`() {
    let driven = Driven(CalendarApp(.day("2026-10-01")))

    driven.send([.home])
    #expect(driven.cursor == "2026-10-01")
    #expect(driven.month == "2026-10")
  }

  @Test(arguments: [String?.none, "2026-07"])
  func `t goes to today from another month and reports the month`(month: String?) {
    let app = CalendarApp(.day("2026-07-15"), month: month)
    let driven = Driven(app)

    #expect(driven.send(listKey("t")) == .handled)
    #expect(driven.cursor == "2026-10-30")
    #expect(driven.month == "2026-10")
    #expect(app.months == ["2026-10"])
    #expect(app.picked.isEmpty)

    // On today already, the key is still the calendar's and has nothing to tell.
    #expect(driven.send(listKey("t")) == .handled)
    #expect(app.months == ["2026-10"])
  }

  @Test
  func `t goes to a today that the week strip holds`() {
    let app = CalendarApp(.range("2026-10-24", "2026-10-30")) {
      weekCalendar($0).today("2026-10-26")
    }
    let driven = Driven(app, columns: 80)

    driven.send([.character("t")])
    #expect(driven.cursor == "2026-10-26")
  }

  @Test
  func `t passes on where there is no today to go to`() {
    let apps = [
      CalendarApp { $0 },
      CalendarApp { $0.today("2026-10-30").latest("2026-10-20") },
      CalendarApp { $0.today("2026-10-01").earliest("2026-10-06") },
      CalendarApp(.range("2026-10-24", "2026-10-30")) {
        weekCalendar($0).today("2026-10-01")
      },
      CalendarApp(isReadOnly: true),
    ]
    for app in apps {
      let driven = Driven(app, columns: 80)
      let cursor = driven.cursor

      #expect(driven.send(listKey("t")) == .ignored)
      #expect(driven.cursor == cursor)
      #expect(app.months.isEmpty)
    }
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `Enter and Space pick the day under the cursor`(code: KeyCode) {
    let driven = Driven(CalendarApp(.day("2026-10-12")))

    driven.send([.right, code])
    #expect(driven.app.picked == [.day("2026-10-13")])
  }

  @Test
  func `the value drawn moves only when the program sets it`() throws {
    let driven = Driven(CalendarApp(.day("2026-10-12"), answers: false))
    driven.send([.right, .enter])

    #expect(driven.app.picked == [.day("2026-10-13")])
    let held = try driven.value("selection", of: .day("2026-10-12"))
    #expect(driven.value("selection") == held)
  }

  @Test
  func `a range waits for its second end and sends both, earlier first`() {
    let driven = Driven(CalendarApp { $0.range() })

    driven.send([.down, .enter])
    #expect(driven.firstEnd == "2026-10-23")
    #expect(driven.app.picked.isEmpty)

    driven.send([.up, .up, .enter])
    #expect(driven.firstEnd == nil)
    #expect(driven.app.picked == [.range("2026-10-09", "2026-10-23")])
  }

  @Test
  func `a range with one end from the program takes the next pick as its other`() {
    let driven = Driven(CalendarApp(.range("2026-10-12", nil)) { $0.range() })

    driven.send([.right, .right, .enter])
    #expect(driven.app.picked == [.range("2026-10-12", "2026-10-14")])
  }

  @Test
  func `Escape forgets a first end, and is the program's without one`() {
    let driven = Driven(CalendarApp { $0.range() })
    driven.send([.enter])
    #expect(driven.firstEnd != nil)

    #expect(driven.send(listKey(.escape)) == .handled)
    #expect(driven.firstEnd == nil)
    #expect(driven.app.picked.isEmpty)
    #expect(driven.send(listKey(.escape)) == .ignored)
  }

  @Test
  func `a first end is forgotten when the focus leaves`() {
    let driven = Driven(CalendarApp(isSecond: true) { $0.range() })
    driven.send([.tab, .enter])
    #expect(driven.firstEnd != nil)

    driven.send([.tab])
    #expect(!driven.isFocused)
    #expect(driven.firstEnd == nil)
  }

  @Test
  func `a week's arrows stay on the strip and choose presets`() {
    let driven = Driven(
      CalendarApp(.range("2026-10-24", "2026-10-30"), preset: "7d", shape: weekCalendar),
      columns: 80)
    #expect(driven.cursor == "2026-10-30")

    driven.send([.right])
    #expect(driven.cursor == "2026-10-30")
    driven.send(Array(repeating: KeyCode.left, count: 9))
    #expect(driven.cursor == "2026-10-24")
    driven.send([.end])
    #expect(driven.cursor == "2026-10-30")

    driven.send([.down, .down, .down])
    #expect(driven.app.chosenPresets == ["30d", "custom"])
    #expect(driven.app.preset == "custom")
    driven.send([.up])
    #expect(driven.app.chosenPresets.last == "30d")
    #expect(driven.app.months.isEmpty)
  }

  @Test(arguments: [(KeyCode.down, "today"), (KeyCode.up, "custom")])
  func `with no preset active an arrow chooses from that end`(code: KeyCode, id: String) {
    let driven = Driven(
      CalendarApp(.range("2026-10-24", "2026-10-30"), shape: weekCalendar), columns: 80)

    driven.send([code])
    #expect(driven.app.chosenPresets == [id])
  }

  @Test
  func `a month the program sets turns the page and keeps the day`() {
    let app = CalendarApp(.day("2026-10-21"), month: "2026-10")
    app.keyed = { $0.month = "2026-12" }
    let driven = Driven(app)

    driven.send(listKey("x"))
    #expect(driven.month == "2026-12")
    #expect(driven.cursor == "2026-12-21")
  }

  @Test
  func `a value the program moves out of the month turns the page to it`() {
    let app = CalendarApp(.day("2026-10-21"))
    app.keyed = { $0.value = .day("2027-03-05") }
    let driven = Driven(app)

    driven.send(listKey("x"))
    #expect(driven.month == "2027-03")
    #expect(driven.cursor == "2027-03-05")
  }

  @Test
  func `a calendar with no change handler takes no focus, key or press`() {
    let driven = Driven(CalendarApp(isReadOnly: true))

    #expect(!driven.isFocused)
    #expect(driven.send(listKey(.right)) == .ignored)
    #expect(driven.press(column: 1, row: 4) == .ignored)
    #expect(driven.cursor == "2026-10-16")
    let calendar = CalendarControl(.day("2026-10-16"))
    #expect(!calendar.takesFocus)
    #expect(calendar.keyBindings.isEmpty)
  }

  // MARK: Limits and what the program changes

  @Test(
    arguments: [
      (CalendarValue?.none, "2026-06", "2026-06-30"),
      (.day("2026-10-21"), "2026-10", "2026-10-21"),
    ])
  func `the calendar opens on its value, and without one inside the limits`(
    value: CalendarValue?, month: String, cursor: String
  ) {
    let app = CalendarApp(value) { $0.today("2026-12-22") }
    app.latest = "2026-06-30"
    let driven = Driven(app)

    #expect(driven.month == month)
    #expect(driven.cursor == cursor)
  }

  @Test
  func `a step stays open while an allowed day lies anywhere that way`() {
    let app = CalendarApp(nil, month: "2026-12")
    app.latest = "2026-06-30"
    let driven = Driven(app)

    #expect(driven.send(listKey(.pageDown)) == .handled)
    #expect(driven.month == "2026-12")

    driven.press(column: 20, row: 0)

    #expect(driven.month == "2026-11")

    driven.send([.pageUp])

    #expect(driven.month == "2026-10")
  }

  @Test
  func `a step towards an earliest day ahead stays open`() {
    let app = CalendarApp(nil, month: "2026-10")
    app.earliest = "2027-03-01"
    let driven = Driven(app)

    driven.send([.pageUp])

    #expect(driven.month == "2026-10")

    driven.press(column: 24, row: 0)

    #expect(driven.month == "2026-11")
  }

  @Test
  func `a first end is forgotten when the program changes the value`() {
    let app = CalendarApp { $0.range() }
    app.keyed = { $0.value = .range("2026-09-10", "2026-09-11") }
    let driven = Driven(app)
    driven.send([.enter])

    driven.send(listKey("x"))

    #expect(driven.firstEnd == nil)

    driven.send([.enter])

    #expect(driven.firstEnd == "2026-09-11")
    #expect(app.picked.isEmpty)
  }

  @Test
  func `an answer that comes late keeps a first end begun since`() {
    let app = CalendarApp(nil, month: "2026-10", answers: false) { $0.range() }
    app.keyed = { $0.value = $0.picked.first }
    let driven = Driven(app)
    driven.send([.enter, .right, .enter, .down, .enter])

    driven.send(listKey("x"))

    #expect(driven.firstEnd == "2026-10-09")
    #expect(driven.cursor == "2026-10-09")
  }

  @Test
  func `an answer that comes late leaves the cursor and the page`() {
    let app = CalendarApp(.day("2026-10-13"), answers: false)
    app.keyed = { $0.value = $0.picked.last }
    let driven = Driven(app)
    driven.send([.right, .enter, .pageDown])

    driven.send(listKey("x"))

    #expect(driven.month == "2026-11")
    #expect(driven.cursor == "2026-11-14")
  }

  @Test
  func `repeats of one pick keep the older answers expected`() {
    let app = CalendarApp(.day("2026-10-13"), answers: false)
    app.keyed = { $0.value = $0.picked.first }
    let driven = Driven(app)
    driven.send([.right, .enter, .right])
    for _ in 0..<8 {
      driven.send([.enter])
    }
    driven.send([.pageDown])

    driven.send(listKey("x"))

    #expect(driven.month == "2026-11")
    #expect(driven.cursor == "2026-11-15")
  }

  @Test
  func `answers that come in turn move neither the cursor nor the page`() {
    let app = CalendarApp(.day("2026-10-13"), answers: false)
    app.keyed = { $0.value = $0.picked.removeFirst() }
    let driven = Driven(app)
    // The second pick is the value the program still holds.
    driven.send([.right, .enter, .left, .enter, .down])

    driven.send(listKey("x"))
    #expect(driven.cursor == "2026-10-20")

    driven.send(listKey("x"))
    #expect(driven.cursor == "2026-10-20")
    #expect(app.value == .day("2026-10-13"))
  }

  @Test(arguments: [false, true])
  func `a value the program sets on its own account is followed, one picked before too`(
    answered: Bool
  ) {
    let app = CalendarApp(.day("2026-10-13"), answers: answered)
    let driven = Driven(app)
    driven.send([.right, .enter])

    app.keyed = { $0.value = .day("2026-10-27") }
    driven.send(listKey("x"))
    #expect(driven.cursor == "2026-10-27")

    app.keyed = { $0.value = .day("2026-10-14") }
    driven.send(listKey("x"))
    #expect(driven.cursor == "2026-10-14")
  }

  @Test
  func `a value answered once is the program's own the next time`() {
    let app = CalendarApp(.day("2026-10-13"))
    app.keyed = { $0.value = .day("2026-10-14") }
    let driven = Driven(app)
    driven.send([.right, .enter, .down, .enter])

    driven.send(listKey("x"))

    #expect(driven.cursor == "2026-10-14")
  }

  @Test
  func `a program that never answers is not owed every pick`() {
    let app = CalendarApp(nil, answers: false)
    app.keyed = { $0.value = $0.picked.first }
    let driven = Driven(app)
    for _ in 1...20 {
      driven.send([.enter, .right])
    }

    driven.send(listKey("x"))

    // The first pick is long gone, so its value coming back is the program's own.
    #expect(driven.cursor == "2026-10-30")
  }

  @Test(arguments: [
    (String?("2026-06-10"), String?.none, "2026-06-10"),
    (String?.none, String?("2026-06-30"), "2026-06-01"),
  ])
  func `a calendar with nothing to show opens when today or a limit arrives`(
    today: String?, latest: String?, cursor: String
  ) {
    let app = CalendarApp(nil) { $0 }
    app.keyed = {
      $0.today = today
      $0.latest = latest
    }
    let driven = Driven(app)
    #expect(driven.month == nil)

    driven.send(listKey("x"))

    #expect(driven.month == "2026-06")
    #expect(driven.cursor == cursor)
  }

  @Test
  func `a read-only calendar rings the day the program passes as its cursor`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          CalendarControl(.day("2026-10-21")).cursor("2026-10-14")
        }
      }, columns: 28, rows: 8)

    #expect(screen.textRows.contains { $0.contains("❯14") })
  }

  @Test
  func `a read-only calendar given no cursor draws no ring`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          CalendarControl(.day("2026-10-21")).today("2026-10-14")
        }
      }, columns: 28, rows: 8)

    #expect(screen.textRows.allSatisfy { !$0.contains("❯") })
  }

  @Test
  func `a first end the limits come to exclude is forgotten`() {
    let app = CalendarApp(.day("2026-10-08")) { $0.range() }
    app.keyed = { $0.earliest = "2026-10-10" }
    let driven = Driven(app)
    driven.send([.enter])

    driven.send(listKey("x"))

    #expect(driven.firstEnd == nil)

    driven.send([.down, .enter])

    #expect(driven.firstEnd == "2026-10-17")
    #expect(app.picked.isEmpty)
  }

  @Test
  func `a range end from the program outside the limits is not completed`() {
    let app = CalendarApp(.range("2026-10-05", nil)) { $0.range() }
    app.earliest = "2026-10-10"
    let driven = Driven(app)

    driven.send([.enter])

    #expect(driven.firstEnd == "2026-10-10")
    #expect(app.picked.isEmpty)
  }

  @Test
  func `the cursor of a week stays inside the limits`() {
    let app = CalendarApp(.range("2026-10-24", "2026-10-30"), shape: weekCalendar)
    app.latest = "2026-10-28"
    app.keyed = { $0.latest = "2026-10-26" }
    let driven = Driven(app, columns: 80)

    #expect(driven.cursor == "2026-10-28")

    driven.send(listKey("x"))

    #expect(driven.cursor == "2026-10-26")

    driven.send([.enter])

    #expect(driven.firstEnd == "2026-10-26")
  }

  @Test
  func `limits the program moves take the cursor with them`() {
    let app = CalendarApp(.day("2026-10-21"))
    app.keyed = { $0.latest = "2026-10-15" }
    let driven = Driven(app)

    driven.send(listKey("x"))

    #expect(driven.cursor == "2026-10-15")
  }

  @Test
  func `a cursor the program changes moves the cursor and turns the page`() {
    let app = CalendarApp(.day("2026-10-21"))
    app.keyed = { $0.cursor = "2026-11-03" }
    let driven = Driven(app)

    driven.send(listKey("x"))

    #expect(driven.cursor == "2026-11-03")
    #expect(driven.month == "2026-11")
  }

  @Test
  func `a value the program changes leaves a month the program sets`() {
    let app = CalendarApp(.day("2026-10-21"), month: "2026-10")
    app.keyed = { $0.value = .day("2027-03-05") }
    let driven = Driven(app)

    driven.send(listKey("x"))

    #expect(driven.month == "2026-10")
    #expect(driven.cursor == "2026-10-21")
  }

  @Test
  func `a new value with an end on the page keeps the page`() {
    let app = CalendarApp(.day("2026-10-12"))
    app.keyed = { $0.value = .range("2026-10-28", "2026-11-03") }
    let driven = Driven(app)

    driven.send(listKey("x"))

    #expect(driven.month == "2026-10")
    #expect(driven.cursor == "2026-10-28")
  }

  @Test
  func `the cursor goes to a new value in the month shown`() {
    let app = CalendarApp(.day("2026-10-12"))
    app.keyed = { $0.value = .day("2026-10-20") }
    let driven = Driven(app)

    driven.send(listKey("x"))

    #expect(driven.cursor == "2026-10-20")
  }

  @Test
  func `the cursor stays on an end of the new value`() {
    let driven = Driven(CalendarApp(.day("2026-10-12")) { $0.range() })

    driven.send([.down, .right, .enter, .up, .enter])

    #expect(driven.app.picked == [.range("2026-10-13", "2026-10-20")])
    #expect(driven.cursor == "2026-10-13")
  }

  @Test
  func `End stops at the last day of the month`() {
    let driven = Driven(CalendarApp(.day("2026-10-28")))

    driven.send([.end])

    #expect(driven.cursor == "2026-10-31")
    #expect(driven.month == "2026-10")
  }

  @Test
  func `a range the program gives backwards is the range forwards`() async throws {
    let backwards = try await listDifference(
      kind: "calendar", id: "default-step-1-40", columns: 40
    ) {
      let app = PairApp(isAtRest: true)
      app.first = .range("2026-11-06", "2026-11-02")
      app.firstMonth = "2026-11"
      app.second = .day("2026-10-22")
      return app
    }
    let driven = Driven(CalendarApp(.range("2026-10-16", "2026-10-12")))

    #expect(backwards == nil, "\(backwards ?? "")")
    #expect(driven.cursor == "2026-10-16")
  }

  // MARK: Pointer

  @Test
  func `a press moves the cursor and the release picks`() {
    let driven = Driven(CalendarApp(.day("2026-10-16"), isSecond: true))
    let day = october(8)
    #expect(!driven.isFocused)

    driven.press(column: day.column, row: day.row)
    #expect(driven.isFocused)
    #expect(driven.cursor == "2026-10-08")
    #expect(driven.app.picked.isEmpty)

    driven.release(column: day.column, row: day.row)
    #expect(driven.app.picked == [.day("2026-10-08")])
  }

  @Test
  func `a drag carries the cursor and the release picks where it ends`() {
    let driven = Driven(CalendarApp(.day("2026-10-16")))
    let start = october(8)
    let end = october(22)

    driven.press(column: start.column, row: start.row)
    driven.drag(column: end.column, row: end.row)
    #expect(driven.cursor == "2026-10-22")
    driven.release(column: end.column, row: end.row)
    #expect(driven.app.picked == [.day("2026-10-22")])
  }

  @Test
  func `a release off the weeks picks nothing and leaves the cursor`() {
    let driven = Driven(CalendarApp(.day("2026-10-16")))
    let day = october(8)

    driven.press(column: day.column, row: day.row)
    driven.drag(column: day.column, row: 1)
    driven.release(column: day.column, row: 1)
    #expect(driven.app.picked.isEmpty)
    #expect(driven.cursor == "2026-10-08")
  }

  @Test
  func `a press that starts off the days picks nothing when it ends on one`() {
    let driven = Driven(CalendarApp(.day("2026-10-16")))
    let day = october(8)

    driven.press(column: 1, row: 0)
    driven.drag(column: day.column, row: day.row)
    driven.release(column: day.column, row: day.row)
    #expect(driven.cursor == "2026-10-16")
    #expect(driven.app.picked.isEmpty)
  }

  @Test
  func `a day outside the limits takes the focus and nothing else`() {
    let driven = Driven(
      CalendarApp(.day("2026-10-16"), isSecond: true) { $0.earliest("2026-10-06") })
    let day = october(5)
    #expect(!driven.isFocused)

    driven.click(column: day.column, row: day.row)
    #expect(driven.isFocused)
    #expect(driven.cursor == "2026-10-16")
    #expect(driven.app.picked.isEmpty)
  }

  @Test
  func `two clicks pick a range, the later day first or last`() {
    let driven = Driven(CalendarApp { $0.range() })

    for day in [23, 9] {
      let target = october(day)
      driven.click(column: target.column, row: target.row)
    }
    #expect(driven.app.picked == [.range("2026-10-09", "2026-10-23")])
  }

  @Test
  func `a press on a step turns the page at once, unless no day is open there`() {
    let driven = Driven(
      CalendarApp(.day("2026-10-31")) { $0.earliest("2026-10-06") })

    // The steps take four cells each at the end of the title's row.
    driven.press(column: 20, row: 0)
    #expect(driven.month == "2026-10")
    driven.press(column: 24, row: 0)
    #expect(driven.month == "2026-11")
    #expect(driven.cursor == "2026-11-30")
    driven.release(column: 24, row: 0)
    driven.press(column: 23, row: 0)
    #expect(driven.month == "2026-10")
    #expect(driven.app.months == ["2026-11", "2026-10"])
    #expect(driven.app.picked.isEmpty)
  }

  @Test
  func `a press on a preset's row chooses it`() {
    let driven = Driven(
      CalendarApp(
        .range("2026-10-24", "2026-10-30"), preset: "7d", isSecond: true,
        shape: weekCalendar),
      columns: 80, rows: 20)
    #expect(!driven.isFocused)

    driven.click(column: 3, row: 1)
    #expect(driven.isFocused)
    #expect(driven.app.chosenPresets == ["yesterday"])
    // The active preset sends nothing again.
    driven.click(column: 3, row: 1)
    #expect(driven.app.chosenPresets == ["yesterday"])
  }

  @Test
  func `the title, the weekdays and the note take a press and do nothing`() {
    let driven = Driven(CalendarApp(.day("2026-10-16")) { $0.note("A note") })

    for (column, row) in [(1, 0), (1, 1), (1, 8)] {
      driven.click(column: column, row: row)
    }
    #expect(driven.isFocused)
    #expect(driven.cursor == "2026-10-16")
    #expect(driven.app.picked.isEmpty)
    #expect(driven.app.months.isEmpty)
  }

  // MARK: Keys and described events

  @Test
  func `keys and the described events they send end in the same model`() throws {
    let keyed = Driven(CalendarApp { $0.range() })
    keyed.send([.pageDown, .enter, .right, .enter])

    let described = Driven(CalendarApp { $0.range() })
    let identity = try #require(described.identity)
    for event in [
      DescribedEvent(
        name: "action",
        value: .record(["act": .name("month"), "value": .string("2026-11")])),
      DescribedEvent(name: "pick", value: .string("2026-11-16")),
      DescribedEvent(name: "pick", value: .string("2026-11-17")),
    ] {
      try Step.deliver(
        event, to: identity, graph: described.graph, isolation: MainActor.shared)
      described.graph.layoutIfNeeded()
    }

    #expect(keyed.app.picked == [.range("2026-11-16", "2026-11-17")])
    #expect(described.app.picked == keyed.app.picked)
    #expect(described.app.months == keyed.app.months)
    #expect(described.cursor == keyed.cursor)
    #expect(described.month == keyed.month)
  }
}
