import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A date field of a test screen.
struct DateField {
  var value: CalendarValue?
  var shape: @MainActor (DateView) -> DateView = \.self
}

/// Date fields under one another from `row` down, `column` cells in, a blank row between
/// them. The program holds their values and takes every pick unless it is told to answer
/// none; it never sets `open`.
@MainActor
final class DateApp: @MainActor Application {
  var fields: [DateField]
  let column: Int
  let row: Int
  let answers: Bool
  let isReadOnly: Bool
  /// What the fields told the program, in order.
  var log: [String] = []

  var body: some View {
    Col(spacing: .none) {
      ForEach(0..<row, id: \.self) { _ in Text(" ") }
      ForEach(fields.indices, id: \.self) { index in
        if index > 0 {
          Text(" ")
        }
        Row(spacing: .none) {
          Text(String(repeating: " ", count: self.column))
          self.field(index)
        }
      }
    }
  }

  init(
    _ fields: [DateField] = [DateField(value: .day("2026-10-30"))], column: Int = 0,
    row: Int = 0,
    answers: Bool = true, isReadOnly: Bool = false
  ) {
    self.fields = fields
    self.column = column
    self.row = row
    self.answers = answers
    self.isReadOnly = isReadOnly
  }

  private func field(_ index: Int) -> DateView {
    let view = fields[index].shape(DateView(fields[index].value))
    guard !isReadOnly else {
      return view
    }
    return
      view
      .onChange {
        switch $0 {
        case .day(let day): self.log.append("change \(day)")
        case .range(let from, let to): self.log.append("change \(from) \(to ?? "-")")
        }
        if self.answers {
          self.fields[index].value = $0
        }
      }
      .onToggle { self.log.append("toggle \($0)") }
      .onMonth { self.log.append("month \($0)") }
  }

  func apply(_ event: InputEvent) {}
}

private let enter = listKey(.enter)
private let escape = listKey(.escape)

private func click(column: Int, row: Int) -> [InputEvent] {
  let position = TerminalPosition(column: column, row: row)
  return [
    listClick(column: column, row: row),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
  ]
}

/// The cell of the digits of a day of October 2026 in the calendar of a field on the first
/// row, at the screen's leading edge.
private func october(_ day: Int) -> (column: Int, row: Int) {
  ((day + 2) % 7 * 4 + 2, 4 + (day + 2) / 7)
}

/// The rows of `app`'s screen after each of `steps`, taken in turn by one running app.
@MainActor
private func screens(of app: DateApp, after steps: [[InputEvent]]) async throws
  -> [[String]]
{
  var registry = ApplicationRegistry()
  registry.register("date", viewports: [.desktop]) { app }
  let taken = Taken()
  try await registry.withHeadlessHost(
    "date", at: .custom(TerminalSize(columns: 40, rows: 14)),
    terminal: TerminalProfile(colors: .truecolor, theme: .probe)
  ) { host in
    for step in steps {
      for event in step {
        try await host.send(event, queued: [])
      }
      taken.screens.append(host.screen.textRows)
    }
  }
  return taken.screens
}

private final class Taken {
  var screens: [[String]] = []
}

/// The rows of `app`'s screen after `events`.
@MainActor
private func rows(
  of app: DateApp, after events: [InputEvent] = [], columns: Int = 40, rows: Int = 14
) async throws -> [String] {
  try await listScreen(of: { app }, columns: columns, rows: rows, keys: events).textRows
}

extension [String] {
  fileprivate var showsCalendar: Bool {
    contains { $0.contains("Mo  Tu  We") }
  }
}

/// A single day with limits, marks and a note, as the page's `open` state holds it.
private let limited = DateField(value: .day("2026-10-30")) {
  $0.latest("2026-10-31")
    .marks([CalendarMark("2026-10-08"), CalendarMark("2026-10-14", tone: .info)])
    .note("Due on Friday")
}

private let ranged = DateField(value: nil) {
  $0.range().month("2026-10").cursor("2026-10-19")
    .earliest("2026-10-06").latest("2026-10-27")
}

private let dated = DateField(value: .day("2026-10-30")) { $0.today("2026-10-12") }

/// The third field of the page's form, which refuses days before the 6th.
private let formDate = DateField(value: .day("2026-10-30")) {
  $0.today("2026-10-12").earliest("2026-10-06")
}

private let pageRange = DateField(value: .range("2026-10-19", "2026-10-30")) {
  $0.range()
}

/// The cells of `wireframe` inside `rows` and `columns`.
private func crop(_ wireframe: Wireframe, rows: Range<Int>, columns: Range<Int>)
  -> Wireframe
{
  func cut(_ lines: [String]) -> [String] {
    rows.map { row in
      lines.indices.contains(row)
        ? String(lines[row].dropFirst(columns.lowerBound).prefix(columns.count)) : ""
    }
  }
  var cropped = wireframe
  cropped.columns = columns.count
  cropped.rows = cut(wireframe.rows)
  cropped.styled?.rows = cut(wireframe.styled?.rows ?? [])
  cropped.monochrome?.rows = cut(wireframe.monochrome?.rows ?? [])
  return cropped
}

/// The parts of the page's wireframe `id` that differ from what `app` shows after `events`:
/// the field's cells and the layer's, the rest of those pages being other kinds' work.
@MainActor
private func differences(
  _ id: String, columns: Int, app: DateApp, events: [InputEvent] = [enter],
  field: (row: Int, columns: Range<Int>)? = nil,
  layer: (rows: Range<Int>, columns: Range<Int>),
  profile: TerminalProfile = listProbe
) async throws -> [String] {
  let wireframe = try Wireframe.fence("docs/design/kinds/date.md", id)
  let screen = try await listScreen(
    of: { app }, columns: columns, rows: wireframe.rowCount, profile: profile,
    keys: events)
  var parts = [(layer.rows, layer.columns)]
  if let field, !layer.rows.contains(field.row) {
    parts.append((field.row..<(field.row + 1), field.columns))
  }
  return parts.compactMap { rows, columns in
    crop(wireframe, rows: rows, columns: columns)
      .difference(
        from: screen, column: columns.lowerBound, row: rows.lowerBound,
        isWholeScreen: false
      )
      .map { "\(id) rows \(rows) columns \(columns): \($0)" }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Date kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("open-80", 80), ("open-40", 40)])
  func `the open field is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "date", id: id, columns: columns, keys: [enter]
    ) { DateApp([limited]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("open-range-80", 80), ("open-range-40", 40)])
  func `a range waiting for its last day is the page's wireframe`(
    id: String, columns: Int
  ) async throws {
    let difference = try await listDifference(
      kind: "date", id: id, columns: columns, keys: [listKey(.tab), enter, enter]
    ) { DateApp([DateField(value: .day("2026-10-30")), ranged]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("open-step-1-80", 80), ("open-step-1-40", 40)])
  func `a picked range is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "date", id: id, columns: columns,
      keys: [listKey(.tab), enter, enter, listKey(.down), listKey(.right), enter]
    ) { DateApp([DateField(value: .day("2026-10-30")), ranged]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let tab = listKey(.tab)
    let difference = try await listDifference(
      kind: "date", id: id, columns: columns, keys: [tab, tab, tab, enter]
    ) {
      DateApp([
        DateField(value: .day("2026-10-30")), pageRange,
        DateField(value: nil) { $0.placeholder("Start date") }, dated,
      ])
    }

    #expect(difference == nil)
  }

  @Test
  func `sixteen columns hold a day and cut a range`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/date.md", "narrow-16")
    // Focus is on a third field, under the two the page draws.
    let app = DateApp([
      DateField(value: .day("2026-10-30")), pageRange, DateField(value: nil),
    ])
    let screen = try await listScreen(
      of: { app }, columns: 16, rows: 5, keys: [listKey(.tab), listKey(.tab)])

    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: false)

    #expect(difference == nil)
  }

  @Test(arguments: [("form-80", 80, 14..<44), ("form-40", 40, 10..<40)])
  func `over a form the calendar stays under its field and in the window`(
    id: String, columns: Int, layer: Range<Int>
  ) async throws {
    let found = try await differences(
      id, columns: columns, app: DateApp([formDate], column: 14, row: 6),
      field: (6, 14..<38), layer: (7..<17, layer))

    #expect(found.isEmpty)
  }

  // The page's field is narrower here than a field with the row to itself, so only the
  // layer is compared, from a field that starts past the layer's first column.
  @Test
  func `a calendar that would leave the window moves left until it fits`() async throws {
    let found = try await differences(
      "form-34", columns: 34, app: DateApp([formDate], column: 10, row: 6),
      layer: (7..<17, 4..<34))

    #expect(found.isEmpty)
  }

  @Test(arguments: [("above-80", 80, 14..<44), ("above-40", 40, 10..<40)])
  func `with no room below, the calendar stands above its field`(
    id: String, columns: Int, layer: Range<Int>
  ) async throws {
    let found = try await differences(
      id, columns: columns, app: DateApp([formDate], column: 14, row: 14),
      field: (14, 14..<38), layer: (4..<14, layer))

    #expect(found.isEmpty)
  }

  @Test
  func `a short window's calendar lies whole over its field`() async throws {
    let found = try await differences(
      "short-40", columns: 40, app: DateApp([formDate], column: 14, row: 6),
      field: (6, 14..<38), layer: (4..<14, 10..<40))

    #expect(found.isEmpty)
  }

  @Test(arguments: [("ascii-40", listProbeASCII), ("no-colour-40", listNoColour)])
  func `the degraded terminals show the page's wireframe`(
    id: String, profile: TerminalProfile
  ) async throws {
    let found = try await differences(
      id, columns: 40, app: DateApp([formDate], column: 14, row: 6),
      field: (6, 14..<38), layer: (7..<17, 10..<40), profile: profile)

    #expect(found.isEmpty)
  }

  @Test
  func `with no colour a closed field shows its edges`() async throws {
    let app = DateApp([DateField(value: nil), DateField(value: .day("2026-10-30"))])
    let screen = try await listScreen(
      of: { app }, columns: 24, rows: 3, profile: listNoColour)

    #expect(screen.textRows[2] == "│Oct 30, 2026         ▾│")
  }

  // MARK: Opening and closing

  @Test(arguments: [
    [enter], [listKey(" ")], [listKey(.down)], click(column: 3, row: 0),
  ])
  func `a key or a click opens the calendar and says so`(events: [InputEvent])
    async throws
  {
    let app = DateApp()

    let shown = try await rows(of: app, after: events)

    #expect(shown.showsCalendar)
    #expect(app.log == ["toggle false"])
  }

  @Test(arguments: [
    [escape], click(column: 35, row: 0), click(column: 3, row: 0),
  ])
  func `Escape and a press outside, on the field too, close the calendar`(
    events: [InputEvent]
  ) async throws {
    let app = DateApp()

    let shown = try await rows(of: app, after: [enter] + events)

    #expect(!shown.showsCalendar)
    #expect(app.log == ["toggle false", "toggle true"])
  }

  @Test
  func `a calendar the program opened stays closed once a person closes it`()
    async throws
  {
    let app = DateApp([DateField(value: .day("2026-10-30")) { $0.open() }])

    let shown = try await screens(of: app, after: [[], [escape], [listKey("x")]])

    #expect(shown.map(\.showsCalendar) == [true, false, false])
  }

  @Test
  func `Tab does not leave an open calendar`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-10-30")), DateField(value: .day("2026-10-06")),
    ])

    _ = try await rows(of: app, after: [enter, listKey(.tab), listKey(.left), enter])

    #expect(app.log == ["toggle false", "change 2026-10-29", "toggle true"])
  }

  @Test
  func `a field with no change action is read-only`() async throws {
    let app = DateApp(
      [DateField(value: .day("2026-10-30")) { $0.open() }], isReadOnly: true)

    let shown = try await rows(of: app, after: [enter] + click(column: 3, row: 0))

    #expect(!shown.showsCalendar)
    #expect(shown[0].trimmingCharacters(in: .whitespaces) == "Oct 30, 2026")
  }

  // MARK: Picking

  @Test
  func `a day picked by keys is reported before the calendar closes`() async throws {
    let app = DateApp()

    let shown = try await rows(of: app, after: [enter, listKey(.left), enter])

    #expect(app.log == ["toggle false", "change 2026-10-29", "toggle true"])
    #expect(!shown.showsCalendar)
    #expect(shown[0].contains("Oct 29, 2026"))
  }

  @Test
  func `a day picked by a press is reported and closes`() async throws {
    let app = DateApp()
    let day = october(14)

    let shown = try await rows(
      of: app,
      after: click(column: 3, row: 0) + click(column: day.column, row: day.row))

    #expect(app.log == ["toggle false", "change 2026-10-14", "toggle true"])
    #expect(!shown.showsCalendar)
    #expect(shown[0].contains("Oct 14, 2026"))
  }

  @Test
  func `a pick the program refuses leaves the old day shown`() async throws {
    let app = DateApp(answers: false)

    let shown = try await rows(of: app, after: [enter, listKey(.left), enter])

    #expect(app.log == ["toggle false", "change 2026-10-29", "toggle true"])
    #expect(shown[0].contains("Oct 30, 2026"))
  }

  @Test
  func `a range's first day keeps the calendar up and its second closes it`()
    async throws
  {
    let app = DateApp([DateField(value: nil) { $0.range().month("2026-10") }])
    let first = october(21)
    let second = october(14)
    let open = click(column: 3, row: 0) + click(column: first.column, row: first.row)

    let shown = try await screens(
      of: app, after: [open, click(column: second.column, row: second.row)])

    #expect(shown[0].showsCalendar)
    #expect(shown[0][0].contains("Oct 21, 2026 – …"))
    #expect(!shown[1].showsCalendar)
    #expect(shown[1][0].contains("Oct 14 – 21, 2026"))
    #expect(
      app.log == ["toggle false", "change 2026-10-14 2026-10-21", "toggle true"])
  }

  @Test
  func `Escape forgets half a range`() async throws {
    let app = DateApp([pageRange])

    // The second time round, the pick is a first day again.
    let shown = try await screens(
      of: app, after: [[enter, listKey(.left), enter, escape], [enter, enter]])

    #expect(shown[0][0].contains("Oct 19 – 30, 2026"))
    #expect(shown[1].showsCalendar)
    #expect(app.log == ["toggle false", "toggle true", "toggle false"])
  }

  @Test
  func `a day outside the limits is not picked`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-10-21")) {
        $0.earliest("2026-10-20").latest("2026-10-21")
      }
    ])
    let day = october(14)

    // The keys stop at the last day, so the Enter after them picks it.
    let shown = try await screens(
      of: app,
      after: [
        [enter] + click(column: day.column, row: day.row),
        [listKey(.right), enter],
      ])

    #expect(shown[0].showsCalendar)
    #expect(app.log == ["toggle false", "change 2026-10-21", "toggle true"])
  }

  @Test
  func `the keys and the steps turn the month`() async throws {
    let app = DateApp()

    let shown = try await screens(
      of: app, after: [[enter, listKey(.pageDown)], click(column: 23, row: 2)])

    #expect(shown[0].contains { $0.contains("November 2026") })
    #expect(shown[1].contains { $0.contains("October 2026") })
    #expect(app.log == ["toggle false", "month 2026-11", "month 2026-10"])
  }
}
