import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// A date field of a test screen.
struct DateField {
  var value: CalendarValue?
  var shape: @MainActor (DateControl) -> DateControl = \.self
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
  /// The keys no view took.
  var unhandled: [KeyCode] = []
  /// Whether the program disables the views around its fields.
  var isLocked = false

  var body: some View {
    VStack(spacing: .none) {
      ForEach(0..<row, id: \.self) { _ in Text(" ") }
      ForEach(fields.indices, id: \.self) { index in
        if index > 0 {
          Text(" ")
        }
        HStack(spacing: .none) {
          Text(String(repeating: " ", count: self.column))
          self.field(index)
        }
      }
    }
    .disabledAround(isLocked)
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

  private func field(_ index: Int) -> DateControl {
    let view = fields[index].shape(DateControl(fields[index].value))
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

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      unhandled.append(key.code)
    }
  }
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

/// The page's states of a field, a blank row between them: at rest, with the focus, with an
/// error, with an error and the focus, disabled and read-only.
@MainActor
private final class DateStatesApp: @MainActor Application {
  var body: some View {
    VStack(spacing: .none) {
      field(.day("2026-10-30"))
      Text(" ")
      field(.day("2026-10-30"))
      Text(" ")
      field(nil).environment(\.isFieldInvalid, true)
      Text(" ")
      field(.day("2026-10-30")).environment(\.isFieldInvalid, true)
      Text(" ")
      field(.day("2026-10-30")).disabled()
      Text(" ")
      DateControl(.day("2026-10-30"))
    }
  }

  private func field(_ value: CalendarValue?) -> DateControl {
    DateControl(value).today("2026-10-12").onChange { _ in }
  }

  func apply(_ event: InputEvent) {}
}

/// A date field on a page taller than the window.
@MainActor
private final class ScrolledDateApp: @MainActor Application {
  var log: [String] = []

  var body: some View {
    ScrollView {
      VStack(spacing: .none) {
        DateControl(.day("2026-10-30"))
          .onChange { _ in }
          .onToggle { self.log.append("toggle \($0)") }
        ForEach(0..<30, id: \.self) { _ in Text(" ") }
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// The rows of `app`'s screen after each of `steps`, taken in turn by one running app.
/// `change` changes the program before the step of its index is sent.
@MainActor
private func screens(
  of app: DateApp, after steps: [[InputEvent]],
  change: @escaping @MainActor (Int) -> Void = { _ in }
) async throws -> [[String]] {
  var registry = ApplicationRegistry()
  registry.register("date", viewports: [.desktop]) { app }
  let taken = Taken()
  try await registry.withHeadlessHost(
    "date", at: .custom(TerminalSize(columns: 40, rows: 14)),
    terminal: TerminalProfile(colors: .truecolor, theme: .probe)
  ) { host in
    for (index, step) in steps.enumerated() {
      change(index)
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

/// A terminal a disabled field draws on, and the row it shows there.
private struct DisabledDate: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(
      testDescription: "derived", profile: listProbe,
      inputs: ProbePalette.inputs, row: " Oct 30, 2026         ▾"),
    Self(
      testDescription: "ASCII", profile: listProbeASCII,
      inputs: ProbePalette.inputs, row: "[Oct 30, 2026         v]"),
    Self(
      testDescription: "monochrome", profile: listNoColour,
      inputs: TerminalColorInputs(depth: .noColor), row: "[Oct 30, 2026         ▾]"),
    Self(
      testDescription: "light slots", profile: listProbe,
      inputs: TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15"),
      row: "│Oct 30, 2026         ▾│"),
  ]

  var testDescription: String
  var profile: TerminalProfile
  var inputs: TerminalColorInputs
  var row: String

  var roles: StyleRoles { StyleRoles(inputs) }
}

/// The rows of `app`'s screen after `events`.
@MainActor
private func rows(
  of app: DateApp, after events: [InputEvent] = [], columns: Int = 40, rows: Int = 14
) async throws -> [String] {
  try await listScreen(of: { app }, columns: columns, rows: rows, keys: events).textRows
}

private func mouse(
  _ kind: MouseEventKind, column: Int, row: Int
) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// Where the digits of `day` stand first in `rows`.
private func cell(of day: String, in rows: [String]) throws -> (column: Int, row: Int) {
  for (row, text) in rows.enumerated() {
    if let range = text.range(of: day) {
      return (text.distance(from: text.startIndex, to: range.lowerBound), row)
    }
  }
  return try #require(nil)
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

/// Each fence is named where it is read, which is how `tessera conform` finds it pinned.
private func pageFence(_ id: String) throws -> Wireframe {
  switch id {
  case "states-80": try Wireframe.fence("docs/design/kinds/date.md", "states-80")
  case "states-40": try Wireframe.fence("docs/design/kinds/date.md", "states-40")
  case "open-80": try Wireframe.fence("docs/design/kinds/date.md", "open-80")
  case "open-40": try Wireframe.fence("docs/design/kinds/date.md", "open-40")
  case "open-range-80": try Wireframe.fence("docs/design/kinds/date.md", "open-range-80")
  case "open-range-40": try Wireframe.fence("docs/design/kinds/date.md", "open-range-40")
  case "open-step-1-80":
    try Wireframe.fence("docs/design/kinds/date.md", "open-step-1-80")
  case "open-step-1-40":
    try Wireframe.fence("docs/design/kinds/date.md", "open-step-1-40")
  case "preview-80": try Wireframe.fence("docs/design/kinds/date.md", "preview-80")
  case "preview-40": try Wireframe.fence("docs/design/kinds/date.md", "preview-40")
  case "form-80": try Wireframe.fence("docs/design/kinds/date.md", "form-80")
  case "form-40": try Wireframe.fence("docs/design/kinds/date.md", "form-40")
  case "form-34": try Wireframe.fence("docs/design/kinds/date.md", "form-34")
  case "above-80": try Wireframe.fence("docs/design/kinds/date.md", "above-80")
  case "above-40": try Wireframe.fence("docs/design/kinds/date.md", "above-40")
  case "short-40": try Wireframe.fence("docs/design/kinds/date.md", "short-40")
  case "ascii-40": try Wireframe.fence("docs/design/kinds/date.md", "ascii-40")
  default: try Wireframe.fence("docs/design/kinds/date.md", "no-colour-40")
  }
}

/// How `app`'s whole screen after `keys` differs from the page's wireframe `id`, `nil` when
/// they are the same cell for cell.
@MainActor
private func pageDifference(
  _ id: String, columns: Int, keys: [InputEvent], app: @escaping @MainActor () -> DateApp
) async throws -> String? {
  let wireframe = try pageFence(id)
  let screen = try await listScreen(
    of: app, columns: columns, rows: wireframe.rowCount, keys: keys)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true)
    .map { "\(id): \($0)" }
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
  let wireframe = try pageFence(id)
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
    let difference = try await pageDifference(
      id, columns: columns, keys: [enter]
    ) { DateApp([limited]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("open-range-80", 80), ("open-range-40", 40)])
  func `a range waiting for its last day is the page's wireframe`(
    id: String, columns: Int
  ) async throws {
    let difference = try await pageDifference(
      id, columns: columns, keys: [listKey(.tab), enter, enter]
    ) { DateApp([DateField(value: .day("2026-10-30")), ranged]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("open-step-1-80", 80), ("open-step-1-40", 40)])
  func `a picked range is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await pageDifference(
      id, columns: columns,
      keys: [listKey(.tab), enter, enter, listKey(.down), listKey(.right), enter]
    ) { DateApp([DateField(value: .day("2026-10-30")), ranged]) }

    #expect(difference == nil)
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let tab = listKey(.tab)
    let difference = try await pageDifference(
      id, columns: columns, keys: [tab, tab, tab, enter]
    ) {
      DateApp([
        DateField(value: .day("2026-10-30")), pageRange,
        DateField(value: nil) { $0.placeholder("Start date") }, dated,
      ])
    }

    #expect(difference == nil)
  }

  @Test(arguments: [("states-80", 80), ("states-40", 40)])
  func `the states of a field are the page's wireframe`(id: String, columns: Int)
    async throws
  {
    let wireframe = try pageFence(id)
    let tab = listKey(.tab)
    // Focus is on the second field, then on the fourth.
    var differences: [Wireframe.Difference] = []
    for (keys, rows) in [([tab], [0, 2, 4, 8, 10]), ([tab, tab, tab], [6])] {
      let screen = try await listScreen(
        of: { DateStatesApp() }, columns: columns, rows: wireframe.rowCount,
        keys: keys)
      differences += rows.compactMap { row in
        crop(wireframe, rows: row..<(row + 1), columns: 0..<columns)
          .difference(from: screen, column: 0, row: row, isWholeScreen: false)
      }
    }

    #expect(differences.isEmpty)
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

  // MARK: Disabled

  @Test(arguments: DisabledDate.all)
  fileprivate func `a disabled field keeps its fill and greys what stands on it`(
    terminal: DisabledDate
  ) async throws {
    let roles = terminal.roles
    // The second row is the look the field is held to: `disabled` on the fill.
    let style = roles[.surface].merging(roles[.disabled])
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(spacing: .none) {
            DateControl(.day("2026-10-30")).onChange { _ in }.disabled()
              .environment(\.styleRoles, roles)
            TextRows([TextSpan("x", style: style)])
          }
        }
      }, columns: 24, rows: 2, profile: terminal.profile)
    let expected = screen.rows[1][0].cell

    #expect(screen.textRows[0] == terminal.row)
    for cell in screen.rows[0].map(\.cell) {
      #expect(cell.background == expected.background)
      if cell.character != " " {
        #expect(cell.foreground == expected.foreground)
        #expect(cell.dim == expected.dim)
      }
    }
  }

  @Test
  func `a reason stands in italics under its field and moves nothing beside it`()
    async throws
  {
    func screen(_ field: DateControl) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            HStack(alignment: .top) {
              field.onChange { _ in }
              Text("[end]")
            }
          }
        }, columns: 40, rows: 4)
    }
    let field = DateControl(.day("2026-10-30"))
    let reason = "Locked while the release is being deployed"

    let bare = try await screen(field.disabled())
    let empty = try await screen(field.disabled(reason: ""))
    let reasoned = try await screen(field.disabled(reason: reason))

    #expect(empty.textRows == bare.textRows)
    #expect(reasoned.textRows[0] == bare.textRows[0])
    let lines = reasoned.textRows.dropFirst().map {
      $0.trimmingCharacters(in: .whitespaces)
    }
    #expect(lines == ["Locked while the release", "is being deployed", ""])
    #expect(reasoned.rows[1][0].cell.italic)
  }

  @Test
  func `a press on a field's reason does nothing`() async throws {
    let field = DateField(value: .day("2026-10-30")) {
      $0.disabled(reason: "Locked")
    }
    let app = DateApp([field])

    let drawn = try await screens(of: app, after: [[], click(column: 2, row: 1)])

    #expect(drawn[0][1].hasPrefix("Locked"))
    #expect(drawn[1] == drawn[0])
    #expect(app.log.isEmpty)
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

  // MARK: A month to open on

  @Test(arguments: [
    DateField(value: nil),
    DateField(value: .day("2026-02-30")) { $0.today("tomorrow") },
    DateField(value: nil) { $0.range() },
    DateField(value: .range("2026-13-01", nil)) { $0.range().month("October") },
  ])
  func `a field with no month to show takes no key and a press opens nothing`(
    field: DateField
  )
    async throws
  {
    let app = DateApp([field])

    let shown = try await rows(
      of: app,
      after: [enter, listKey(" "), listKey(.down)] + click(column: 3, row: 0))

    #expect(!shown.showsCalendar)
    #expect(app.unhandled == [.enter, .character(" "), .down])
    #expect(app.log.isEmpty)
  }

  @Test
  func `a press focuses a field that cannot open`() async throws {
    let app = DateApp([DateField(value: .day("2026-10-30")), DateField(value: nil)])

    let shown = try await rows(of: app, after: click(column: 3, row: 2) + [enter])

    #expect(shown[2].hasPrefix("▌"))
    #expect(!shown.showsCalendar)
    #expect(app.log.isEmpty)
    #expect(app.unhandled == [.enter])
  }

  @Test
  func `the value's month shows before the cursor's, on the cursor's day`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-10-30")) { $0.cursor("2026-11-05") }
    ])

    let shown = try await rows(of: app, after: [enter])
    _ = try await rows(of: app, after: [enter, enter])

    #expect(shown.contains { $0.contains("October 2026") })
    #expect(app.log.contains("change 2026-10-05"))
  }

  @Test(arguments: [
    (DateField(value: nil) { $0.month("2027-01").today("2026-10-12") }, "January 2027"),
    (DateField(value: .day("2026-10-30")) { $0.today("2026-12-01") }, "October 2026"),
    (
      DateField(value: nil) { $0.today("2026-10-12").earliest("2026-11-01") },
      "November 2026"
    ),
    (
      DateField(value: nil) { $0.earliest("2026-09-06").latest("2026-12-27") },
      "September 2026"
    ),
    (DateField(value: nil) { $0.latest("2026-12-27") }, "December 2026"),
  ])
  func `any one of a month, a value, today and a limit gives a month to open on`(
    field: DateField, title: String
  ) async throws {
    let shown = try await rows(of: DateApp([field]), after: [enter])

    #expect(shown.contains { $0.contains(title) })
  }

  @Test
  func `a calendar the program opens waits for a month to show`() async throws {
    let app = DateApp([DateField(value: nil) { $0.open() }])

    let shown = try await screens(of: app, after: [[], [listKey("x")]]) { step in
      if step == 1 {
        app.fields[0].shape = { $0.open().today("2026-10-12") }
      }
    }

    #expect(shown.map(\.showsCalendar) == [false, true])
    #expect(app.log.isEmpty)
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
  func `t in the open calendar goes to today, which Enter then picks`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-07-15")) { $0.today("2026-10-12") }
    ])

    let shown = try await rows(of: app, after: [enter, listKey("t"), enter])

    #expect(
      app.log == ["toggle false", "month 2026-10", "change 2026-10-12", "toggle true"])
    #expect(shown[0].contains("Oct 12, 2026"))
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
  func `a range that holds only its first day is completed by one pick`() async throws {
    let app = DateApp([DateField(value: .range("2026-10-19", nil)) { $0.range() }])

    _ = try await rows(of: app, after: [enter, listKey(.down), enter])

    #expect(
      app.log == ["toggle false", "change 2026-10-19 2026-10-26", "toggle true"])
  }

  @Test
  func `a range whose ends are the wrong way round shows the earlier first`()
    async throws
  {
    let app = DateApp([
      DateField(value: .range("2026-10-30", "2026-10-19")) { $0.range() }
    ])

    let shown = try await rows(of: app)

    #expect(shown[0].contains("Oct 19 – 30, 2026"))
  }

  @Test
  func `a late answer to a range keeps the first day picked since`() async throws {
    let app = DateApp(
      [DateField(value: nil) { $0.range().month("2026-10") }], answers: false)
    func press(_ day: Int) -> [InputEvent] {
      click(column: october(day).column, row: october(day).row)
    }

    _ = try await screens(
      of: app,
      after: [
        [enter] + press(28) + press(29),
        [enter] + press(23),
        [listKey("x")],
        press(20),
      ]
    ) { step in
      if step == 2 {
        app.fields[0].value = .range("2026-10-28", "2026-10-29")
      }
    }

    #expect(
      app.log.dropFirst(3) == [
        "toggle false", "change 2026-10-20 2026-10-23", "toggle true",
      ])
  }

  @Test
  func `a late answer to a day leaves the cursor where it has gone since`() async throws {
    let app = DateApp(answers: false)

    _ = try await screens(
      of: app,
      after: [
        [enter, listKey(.left), enter],
        [enter, listKey(.left), listKey(.left)],
        [listKey("x")],
        [enter],
      ]
    ) { step in
      if step == 2 {
        app.fields[0].value = .day("2026-10-29")
      }
    }

    #expect(
      app.log.dropFirst(3) == [
        "toggle false", "change 2026-10-28", "toggle true",
      ])
  }

  @Test
  func `an answer that arrives while the calendar is closed is taken`() async throws {
    let app = DateApp(answers: false)
    let left = listKey(.left)

    // Two picks, the 29th and then the 28th, and the program answers with the later one
    // while the calendar is closed. The 29th, set afterwards, is then its own.
    _ = try await screens(
      of: app,
      after: [
        [enter, left, enter], [enter, left, left, enter], [listKey("x")], [enter],
        [listKey("x")], [enter],
      ]
    ) { step in
      if step == 2 { app.fields[0].value = .day("2026-10-28") }
      if step == 4 { app.fields[0].value = .day("2026-10-29") }
    }

    #expect(app.log.suffix(2) == ["change 2026-10-29", "toggle true"])
  }

  @Test
  func `the field is as wide with a first day picked as without`() async throws {
    let app = DateApp([
      DateField(value: .range("2026-12-28", "2027-01-03")) {
        $0.range().month("2026-12")
      }
    ])

    let shown = try await screens(of: app, after: [[], [enter, enter]])

    #expect(shown[0][0].contains("Dec 28, 2026 – Jan 3, 2027"))
    #expect(shown[1][0].contains("Dec 3, 2026 – …"))
    #expect(
      Array(shown[1][0]).firstIndex(of: "▾") == Array(shown[0][0]).firstIndex(of: "▾"))
  }

  @Test
  func `a field with little room still shows a whole day`() async throws {
    let shown = try await rows(of: DateApp(), columns: 14)

    #expect(shown[0].contains("Oct 30, 2026"))
  }

  // MARK: The calendar

  @Test
  func `the program closes the calendar it opened`() async throws {
    let app = DateApp([DateField(value: .day("2026-10-30")) { $0.open() }])

    let shown = try await screens(of: app, after: [[], [listKey("x")]]) { step in
      if step == 1 {
        app.fields[0].shape = { $0.open(false) }
      }
    }

    #expect(shown.map(\.showsCalendar) == [true, false])
    #expect(app.log.isEmpty)
  }

  @Test(arguments: [false, true])
  func `a field disabled with its calendar up closes it for good`(around: Bool)
    async throws
  {
    let app = DateApp()

    let shown = try await screens(
      of: app, after: [[enter], [listKey("x")], [listKey("x")]]
    ) { step in
      guard step > 0 else {
        return
      }
      if around {
        app.isLocked = step == 1
      } else {
        app.fields[0].shape = { $0.disabled(step == 1) }
      }
    }

    #expect(shown.map(\.showsCalendar) == [true, false, false])
    #expect(app.log == ["toggle false"])
  }

  @Test(arguments: [false, true])
  func `a disabled field shows no calendar the program opens`(around: Bool)
    async throws
  {
    let app = DateApp([
      DateField(value: .day("2026-10-30")) {
        around ? $0.open() : $0.open().disabled()
      }
    ])
    app.isLocked = around

    let shown = try await rows(of: app, after: [enter])

    #expect(!shown.showsCalendar)
    #expect(shown[0].hasPrefix(" Oct 30, 2026"))
    #expect(app.log.isEmpty)
  }

  @Test
  func `Enter on a field the wheel scrolled away opens a calendar that closes unseen`()
    async throws
  {
    let app = ScrolledDateApp()
    let down = InputEvent.mouse(
      MouseEvent(
        kind: .scroll(.down), position: TerminalPosition(column: 0, row: 1)))

    let shown = try await listScreen(
      of: { app }, columns: 40, rows: 14, keys: [listKey(.tab), down, down, enter])

    #expect(!shown.textRows.showsCalendar)
    #expect(app.log == ["toggle false", "toggle true"])
  }

  @Test(arguments: [
    [listClick(column: 3, row: 0), mouse(.release(.left), column: 35, row: 0)],
    [
      listClick(.right, column: 3, row: 0),
      mouse(.release(.right), column: 3, row: 0),
    ],
  ])
  func `a press that slides off the field, or another button's, opens nothing`(
    events: [InputEvent]
  ) async throws {
    let app = DateApp()

    let shown = try await rows(of: app, after: events)

    #expect(!shown.showsCalendar)
    #expect(app.log.isEmpty)
  }

  @Test
  func `another button's press opens nothing when the release names no button`()
    async throws
  {
    let app = DateApp()

    let shown = try await rows(
      of: app,
      after: [
        listClick(.right, column: 3, row: 0), mouse(.release(nil), column: 3, row: 0),
      ])

    #expect(!shown.showsCalendar)
    #expect(app.log.isEmpty)
  }

  @Test
  func `the weeks start on the day the program names`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-10-30")) { $0.weekStart(.sunday) }
    ])

    let shown = try await rows(of: app, after: [enter])

    #expect(shown.contains { $0.contains("Su  Mo  Tu") })
  }

  @Test
  func `in a shrinking window the note goes first, then the ring`() async throws {
    var parts: [[Bool]] = []
    for height in [11, 10, 9] {
      let shown = try await rows(of: DateApp([limited]), after: [enter], rows: height)
      parts.append([
        shown.contains { $0.contains("Due on Friday") },
        shown.contains { $0.contains("╭") },
        shown.contains { $0.contains("╰") },
      ])
    }

    #expect(
      parts == [[true, true, true], [false, true, true], [false, false, false]])
  }

  @Test
  func `under eight rows the weeks scroll with the cursor`() async throws {
    let app = DateApp()
    let up = listKey(.up)

    let shown = try await screens(of: app, after: [[enter], [up, up, up, up]])
    let short = try await screens(
      of: DateApp(), after: [[.resize(TerminalSize(columns: 40, rows: 6)), enter]])
    let scrolled = try await screens(
      of: DateApp(),
      after: [[.resize(TerminalSize(columns: 40, rows: 6)), enter, up, up, up, up]])

    // Every week shows in a tall window.
    #expect(shown[0].contains { $0.contains("3   4") })
    #expect(short[0].contains { $0.contains("26  27  28  29") })
    #expect(!short[0].contains { $0.contains("3   4") })
    #expect(scrolled[0].contains { $0.contains("3   4") })
    #expect(!scrolled[0].contains { $0.contains("26  27  28  29") })
  }

  @Test
  func `a drag held on the last week in sight brings up the next`() async throws {
    let app = DateApp([DateField(value: .day("2026-10-05"))])
    let open: [InputEvent] = [.resize(TerminalSize(columns: 40, rows: 6)), enter]
    let before = try await screens(of: app, after: [open])
    let start = try cell(of: "12", in: before[0])
    let last = try cell(of: "19", in: before[0])
    #expect(!before[0].contains { $0.contains("26") && $0.contains("27") })

    let after = try await screens(
      of: DateApp([DateField(value: .day("2026-10-05"))]),
      after: [
        open
          + [
            listClick(column: start.column, row: start.row),
            mouse(.drag(.left), column: last.column, row: last.row),
          ]
      ])

    #expect(after[0].contains { $0.contains("26") && $0.contains("27") })
  }

  @Test
  func `a drag held on the first week in sight brings up the one before`() async throws {
    let open: [InputEvent] = [.resize(TerminalSize(columns: 40, rows: 4)), enter]
    let before = try await screens(of: DateApp(), after: [open])
    let start = try cell(of: "27", in: before[0])
    let first = try cell(of: "21", in: before[0])
    #expect(!before[0].contains { $0.contains("12  13") })

    let after = try await screens(
      of: DateApp(),
      after: [
        open
          + [
            listClick(column: start.column, row: start.row),
            mouse(.drag(.left), column: first.column, row: first.row),
          ]
      ])

    #expect(after[0].contains { $0.contains("12  13") })
  }

  @Test
  func `a day lights under the pointer`() async throws {
    var registry = ApplicationRegistry()
    registry.register("date", viewports: [.desktop]) { DateApp() }
    let taken = Taken()
    let day = october(14)
    try await registry.withHeadlessHost(
      "date", at: .custom(TerminalSize(columns: 40, rows: 14)),
      terminal: TerminalProfile(colors: .truecolor, theme: .probe)
    ) { host in
      try await host.send(enter, queued: [])
      taken.screens.append([try host.screen.styledGridText()])
      try await host.send(
        mouse(.move, column: day.column, row: day.row), queued: [])
      taken.screens.append([try host.screen.styledGridText()])
    }

    #expect(taken.screens[0] != taken.screens[1])
  }

  @Test
  func `a day's part lies over its digits`() async throws {
    var registry = ApplicationRegistry()
    registry.register("date", viewports: [.desktop]) { DateApp() }
    let taken = Taken()
    try await registry.withHeadlessHost(
      "date", at: .custom(TerminalSize(columns: 40, rows: 14))
    ) { host in
      try await host.send(enter, queued: [])
      let part = try #require(
        host.projection.parts.first {
          $0.role == "calendarDay" && $0.label == "2026-10-14"
        })
      let frame = part.frame
      taken.screens.append([
        String(
          host.screen.textRows[frame.row].dropFirst(frame.column).prefix(frame.columns))
      ])
    }

    #expect(taken.screens[0][0] == " 14 ")
  }

  @Test(arguments: [false, true])
  func `a field that leaves the window closes its calendar for good`(programs: Bool)
    async throws
  {
    let app = DateApp(
      [DateField(value: .day("2026-10-30")) { programs ? $0.open() : $0 }], row: 6)
    let size = { (rows: Int) in
      InputEvent.resize(TerminalSize(columns: 40, rows: rows))
    }

    let shown = try await screens(
      of: app, after: [programs ? [] : [enter], [size(4)], [size(14)]])

    #expect(shown.map(\.showsCalendar) == [true, false, false])
    #expect(app.log == (programs ? [] : ["toggle false"]) + ["toggle true"])
  }

  @Test
  func `of two calendars the program opens, the later has the keys first`() async throws {
    let app = DateApp([
      DateField(value: .day("2026-10-30")) { $0.open() },
      DateField(value: .day("2026-10-06")) { $0.open() },
    ])

    _ = try await rows(
      of: app, after: [listKey(.left), enter, listKey(.left), enter])

    #expect(
      app.log == [
        "change 2026-10-05", "toggle true", "change 2026-10-29", "toggle true",
      ])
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
