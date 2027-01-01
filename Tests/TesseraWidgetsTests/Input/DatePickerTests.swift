import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// What the program of a test screen holds, and what was written to it.
@MainActor
@Observable
private final class Plan {
  var day: CalendarDay
  var due: CalendarDay?
  var stay: ClosedRange<CalendarDay>?
  var month: CalendarMonth
  var isOpen = false
  /// How often a binding of ``binding(_:)`` was written.
  @ObservationIgnored var writes = 0

  init() throws {
    day = try october(14)
    month = try #require(CalendarMonth(year: 2_026, month: 10))
  }

  /// A binding to the property at `path`, as a program writes one.
  func binding<Value>(_ path: ReferenceWritableKeyPath<Plan, Value>) -> Binding<Value> {
    Binding(
      get: { self[keyPath: path] },
      set: {
        self.writes += 1
        self[keyPath: path] = $0
      })
  }
}

private func october(_ day: Int) throws -> CalendarDay {
  try #require(CalendarDay(year: 2_026, month: 10, day: day))
}

/// What a date picker chooses, by the type of its binding.
enum Chosen: CaseIterable, Sendable {
  case day
  case optional
  case range
}

/// The form of a date picker's limits.
enum Bounds: CaseIterable, Sendable {
  case both
  case from
  case through
}

/// The date picker of `plan` made by the initializer for `chosen` and `bounds`.
@MainActor
private func picker(
  _ chosen: Chosen, of plan: Plan, in bounds: Bounds,
  _ limits: (first: CalendarDay, last: CalendarDay)
) -> DatePicker {
  let (first, last) = limits
  let (day, due, stay) = (plan.binding(\.day), plan.binding(\.due), plan.binding(\.stay))
  return switch (chosen, bounds) {
  case (.day, .both): DatePicker(selection: day, in: first...last)
  case (.day, .from): DatePicker(selection: day, in: first...)
  case (.day, .through): DatePicker(selection: day, in: ...last)
  case (.optional, .both): DatePicker(selection: due, in: first...last)
  case (.optional, .from): DatePicker(selection: due, in: first...)
  case (.optional, .through): DatePicker(selection: due, in: ...last)
  case (.range, .both): DatePicker(selection: stay, in: first...last)
  case (.range, .from): DatePicker(selection: stay, in: first...)
  case (.range, .through): DatePicker(selection: stay, in: ...last)
  }
}

/// A running screen of `root`.
@MainActor
private struct Screen {
  let graph: ViewGraph

  var lines: [String] {
    drawnText(of: graph, columns: 44, rows: 16)
      .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
  }

  var showsMonth: Bool {
    lines.contains { $0.contains("Mo Tu We") || $0.contains("Mo  Tu") }
  }

  init(_ root: @escaping @MainActor () -> some View) {
    graph = ViewGraph(
      root: { VStack(alignment: .leading, spacing: .none) { root() } },
      size: TerminalSize(columns: 44, rows: 16))
    graph.layoutIfNeeded()
  }

  func press(_ codes: KeyCode...) {
    for code in codes {
      _ = graph.dispatch(.key(Key(code: code)))
      update()
    }
  }

  /// Presses and releases the button on `text`, in the last row that shows it: a day of an
  /// open month, not the same number in the field's row above it.
  func click(_ text: String) throws {
    let lines = lines
    let row = try #require(
      lines.lastIndex { $0.contains(text) }, "no \(text) in \(lines)")
    let start = try #require(lines[row].range(of: text)?.lowerBound)
    let position = TerminalPosition(
      column: lines[row].distance(from: lines[row].startIndex, to: start), row: row)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      update()
    }
  }

  func update() {
    graph.update()
    graph.layoutIfNeeded()
  }
}

@MainActor
@Suite
struct `Date pickers` {
  // MARK: What a person chooses

  @Test(arguments: [DatePickerStyle.automatic, .field, .calendar])
  func `a day is picked with the keys and the pointer`(style: DatePickerStyle) throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day)).datePickerStyle(style)
    }

    screen.press(.tab)
    if style != .calendar {
      #expect(!screen.showsMonth)
      screen.press(.enter)
    }
    #expect(screen.showsMonth)
    screen.press(.right, .down, .enter)
    #expect(try plan.day == october(22))

    if style != .calendar {
      #expect(!screen.showsMonth)
      try screen.click("Oct 22")
    }
    try screen.click("27")
    #expect(try plan.day == october(27))
  }

  @Test
  func `an optional day starts empty and takes the day picked`() throws {
    let plan = try Plan()
    let today = try october(14)
    let screen = Screen {
      DatePicker("Due", selection: plan.binding(\.due)).today(today).placeholder(
        "No day yet")
    }

    #expect(screen.lines.contains { $0.contains("No day yet") })
    screen.press(.tab, .enter, .right, .enter)

    #expect(try plan.due == october(15))
    #expect(!screen.lines.contains { $0.contains("No day yet") })
  }

  @Test(arguments: [DatePickerStyle.field, .calendar])
  func `a range picked backwards is written once, the earlier day first`(
    style: DatePickerStyle
  ) throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Stay", selection: plan.binding(\.stay))
        .month(plan.binding(\.month)).datePickerStyle(style)
    }
    screen.press(.tab)
    if style == .field {
      screen.press(.enter)
    }

    try screen.click("21")
    #expect(plan.writes == 0)
    try screen.click("13")

    #expect(try plan.stay == october(13)...october(21))
    #expect(plan.writes == 1)
  }

  @Test(arguments: Chosen.allCases, [DatePickerStyle.field, .calendar])
  func `a pick of what is chosen already writes nothing, and closes the field`(
    chosen: Chosen, style: DatePickerStyle
  ) throws {
    let plan = try Plan()
    plan.due = plan.day
    plan.stay = try october(14)...october(16)
    let limits = try (first: october(1), last: october(31))
    let screen = Screen {
      picker(chosen, of: plan, in: .both, limits).datePickerStyle(style)
    }
    screen.press(.tab)
    if style == .field {
      screen.press(.enter)
      #expect(screen.showsMonth)
    }

    try screen.click("14")
    if chosen == .range {
      try screen.click("16")
    }

    #expect(plan.writes == 0)
    #expect(screen.showsMonth == (style == .calendar))
  }

  @Test(arguments: [DatePickerStyle.field, .calendar])
  func `a constant takes no focus and no press`(style: DatePickerStyle) throws {
    let day = try october(14)
    let screen = Screen {
      DatePicker("Opens", selection: .constant(day)).datePickerStyle(style)
    }
    let before = screen.lines

    screen.press(.tab, .enter)
    try screen.click(style == .field ? "Oct 14" : "21")

    #expect(screen.graph.focusedIdentity == nil)
    #expect(screen.lines == before)
  }

  @Test(arguments: [DatePickerStyle.field, .calendar])
  func `a press on the label goes to the date picker`(style: DatePickerStyle) throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day)).datePickerStyle(style)
    }

    try screen.click("Opens")

    #expect(screen.graph.focusedIdentity != nil)
  }

  // MARK: Limits and what is around the days

  @Test(
    arguments: Chosen.allCases.flatMap { chosen in Bounds.allCases.map { (chosen, $0) } },
    [DatePickerStyle.field, .calendar])
  func `days outside each form of limits cannot be picked`(
    form: (chosen: Chosen, bounds: Bounds), style: DatePickerStyle
  ) throws {
    let limits = try (first: october(13), last: october(18))
    /// What is chosen after a pick of `day`. A range takes the 15th after it, and then the
    /// 14th if the 15th was its first day.
    func picked(_ day: Int) throws -> [Int] {
      let plan = try Plan()
      let screen = Screen {
        picker(form.chosen, of: plan, in: form.bounds, limits)
          .month(plan.binding(\.month)).datePickerStyle(style)
      }
      screen.press(.tab)
      if style == .field {
        screen.press(.enter)
      }
      try screen.click("\(day)")
      switch form.chosen {
      case .day: return [plan.day.day]
      case .optional: return [plan.due?.day ?? 14]
      case .range:
        try screen.click("15")
        guard let stay = plan.stay else {
          try screen.click("14")
          return [plan.stay?.lowerBound.day, plan.stay?.upperBound.day].compactMap(\.self)
        }
        return [stay.lowerBound.day, stay.upperBound.day]
      }
    }
    /// What is chosen after a pick of `day`, if the limits leave it open, and if not.
    func expected(_ day: Int, isOpen: Bool) -> [Int] {
      switch form.chosen {
      case .day, .optional: [isOpen ? day : 14]
      case .range: isOpen ? [min(day, 15), max(day, 15)] : [14, 15]
      }
    }

    #expect(try picked(12) == expected(12, isOpen: form.bounds == .through))
    #expect(try picked(13) == expected(13, isOpen: true))
    #expect(try picked(18) == expected(18, isOpen: true))
    #expect(try picked(19) == expected(19, isOpen: form.bounds == .from))
  }

  @Test
  func `a month on the page opens on a day outside the limits, and keys go back inside`()
    throws
  {
    let plan = try Plan()
    plan.day = try #require(CalendarDay(year: 2_026, month: 12, day: 25))
    let limits = try october(13)...october(18)
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day), in: limits)
        .datePickerStyle(.calendar)
    }

    #expect(screen.lines.contains { $0.contains("December 2026") })
    #expect(screen.lines.contains { $0.contains("25▌") }, "\(screen.lines)")

    screen.press(.tab, .enter)
    #expect(plan.day.month == 12)
    screen.press(.left)
    #expect(screen.lines.contains { $0.contains("October 2026") })
    screen.press(.enter)
    #expect(try plan.day == october(18))
  }

  @Test
  func `a field opens on the nearest day inside the limits`() throws {
    let plan = try Plan()
    plan.day = try #require(CalendarDay(year: 2_026, month: 12, day: 25))
    let limits = try october(13)...october(18)
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day), in: limits)
        .datePickerStyle(.field)
    }

    screen.press(.tab, .enter)
    #expect(screen.lines.contains { $0.contains("October 2026") }, "\(screen.lines)")
    screen.press(.enter)
    #expect(try plan.day == october(18))
  }

  @Test(arguments: [DatePickerStyle.field, .calendar])
  func `marks, today and a note reach the month`(style: DatePickerStyle) throws {
    let plan = try Plan()
    let (marked, late) = try (october(8), october(20))
    func screen(_ shape: @escaping (DatePicker) -> DatePicker) -> Screen {
      let screen = Screen {
        shape(DatePicker(selection: plan.binding(\.day))).datePickerStyle(style)
      }
      screen.press(.tab)
      if style == .field {
        screen.press(.enter)
      }
      return screen
    }
    func lines(_ shape: @escaping (DatePicker) -> DatePicker) -> [String] {
      screen(shape).lines
    }
    let plain = lines(\.self)

    #expect(
      lines { $0.note("Closed on Friday") }.contains { $0.contains("Closed on Friday") })
    #expect(lines { $0.marks([marked: .accent]) }.contains { $0.contains(" 8•") })
    #expect(lines { $0.marks([marked: .warning]) }.contains { $0.contains(" 8⚠") })
    #expect(lines { $0.marks([:]) } == plain)

    screen { $0.today(late) }.press(.character("t"), .enter)
    #expect(plan.day == late)
  }

  // MARK: Disabled

  @Test(arguments: [DatePickerStyle.field, .calendar], [true, false])
  func `a disabled date picker takes nothing and says why`(
    style: DatePickerStyle, isAround: Bool
  ) throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day))
        .disabled(reason: "Set by your plan")
        .disabledAround(isAround)
        .datePickerStyle(style)
    }

    screen.press(.tab, .enter)
    try screen.click(style == .field ? "Oct 14" : "21")
    screen.press(.enter)

    #expect(screen.graph.focusedIdentity == nil)
    #expect(try plan.day == october(14))
    #expect(screen.showsMonth == (style == .calendar))
    #expect(screen.lines.contains { $0.contains("Set by your plan") })
  }

  @Test
  func `the last disabled written wins`() throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day)).disabled(reason: "No").disabled(
        false)
    }

    screen.press(.tab, .enter)

    #expect(screen.showsMonth)
  }

  // MARK: The month and whether it is open

  @Test(arguments: [DatePickerStyle.field, .calendar])
  func `the month follows its binding and writes a turn to it`(
    style: DatePickerStyle
  ) throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day))
        .month(plan.binding(\.month)).datePickerStyle(style)
    }
    screen.press(.tab)
    if style == .field {
      screen.press(.enter)
    }

    screen.press(.pageDown)
    #expect(plan.month == CalendarMonth(year: 2_026, month: 11))
    #expect(screen.lines.contains { $0.contains("November 2026") })

    plan.month = try #require(CalendarMonth(year: 2_027, month: 2))
    screen.update()
    #expect(screen.lines.contains { $0.contains("February 2027") })
    #expect(try plan.day == october(14))
  }

  @Test
  func `the field opens and closes with its binding, and writes what a person does`()
    throws
  {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day)).open(plan.binding(\.isOpen))
    }

    plan.isOpen = true
    screen.update()
    #expect(screen.showsMonth)
    screen.press(.escape)
    #expect(!plan.isOpen)
    #expect(!screen.showsMonth)

    screen.press(.tab, .enter)
    #expect(plan.isOpen)
    plan.isOpen = false
    screen.update()
    #expect(!screen.showsMonth)
  }

  @Test
  func `a program that refuses to open the field keeps it closed`() throws {
    let plan = try Plan()
    let screen = Screen {
      DatePicker("Opens", selection: plan.binding(\.day)).open(.constant(false))
    }

    screen.press(.tab, .enter)

    #expect(!screen.showsMonth)
  }

  // MARK: Styles

  @Test
  func `the nearest style wins`() throws {
    let plan = try Plan()
    let screen = Screen {
      VStack {
        DatePicker("Opens", selection: plan.binding(\.day)).datePickerStyle(.field)
      }
      .datePickerStyle(.calendar)
    }

    #expect(!screen.showsMonth)
  }
}
