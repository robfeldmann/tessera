// MARK: - Rows

/// A row of a stack trace: a frame, or the row that stands for a run of library frames.
enum StacktraceRow: Equatable, Sendable {
  /// The frame with this number; `run` is the number of the first frame of the open library
  /// run it stands under, `nil` outside one.
  case frame(Int, run: Int?)
  /// The library run that starts at this frame and holds `count` frames.
  case run(Int, count: Int, isOpen: Bool)

  /// The number of the frame, or of the run's first frame. It never falls from one row to
  /// the next.
  fileprivate var first: Int {
    switch self {
    case .frame(let number, _), .run(let number, _, _): number
    }
  }

  fileprivate var cursor: StacktraceCursor {
    switch self {
    case .frame(let number, _): .frame(number)
    case .run(let first, _, _): .run(first)
    }
  }
}

/// What the cursor of a stack trace is on.
enum StacktraceCursor: Equatable, Sendable {
  /// The frame with this number.
  case frame(Int)
  /// The library run that starts at this frame.
  case run(Int)
}

// MARK: - State

/// What a ``Stacktrace`` keeps between frames: the rows its frames make, the frame a person
/// chose over the program's, the library runs that are open, and the cursor.
///
/// A frame number counts from the failed call, at 0.
package struct StacktraceState: Equatable, Sendable {
  private var error: StackError?
  private var frames: [StackFrame] = []
  /// The `selected` the program last stated.
  private var selected: Int?
  /// The frame a person chose, until the program states a `selected` of its own.
  private var pick: Int?
  /// The frames reported as chosen that the program has not answered with yet.
  private var asked = Unanswered<Int>()
  /// The first frames of the library runs that are open.
  private var openRuns: Set<Int> = []
  /// The look last drawn; plain lines alone never fold.
  private var variant = StacktraceVariant.frames
  /// The frame the last click chose, which the second press of a double-click activates.
  private var pressed: Int?

  /// The rows from the top.
  private(set) var rows: [StacktraceRow] = []
  /// The number of the chosen frame; `nil` without frames.
  private(set) var chosen: Int?
  /// `nil` without frames.
  private(set) var cursor: StacktraceCursor?
  /// How many rows were ever laid, the measure of the work done on them.
  private(set) var rowsLaid = 0

  /// The place in ``rows`` of the row the cursor is on. A cursor whose row is gone is on
  /// the nearest one left: the last that starts no later than it did.
  var cursorPlace: Int? {
    switch cursor {
    case .frame(let number):
      return place(of: number)
    case .run(let first):
      let place = firstPlace { $0 >= first }
      if place < rows.count, case .run(first, _, _) = rows[place] {
        return place
      }
      return self.place(of: first)
    case nil:
      return nil
    }
  }

  /// The row the cursor is on.
  private var cursorRow: StacktraceRow? {
    cursorPlace.map { rows[$0] }
  }

  /// The person's choice, else the program's, else the first of the reader's own, else the
  /// first of all.
  private var settledChoice: Int? {
    guard !frames.isEmpty else {
      return nil
    }
    if let number = pick ?? selected, frames.indices.contains(number) {
      return number
    }
    return frames.firstIndex { $0.app != false } ?? 0
  }

  /// The error and every frame with its full path, the folded ones too.
  private var copyText: String {
    var text = [error?.type, error?.message]
      .compactMap { $0.flatMap { $0.isEmpty ? nil : $0 } }
      .joined(separator: ": ")
    if text.isEmpty {
      text = "Error"
    }
    for frame in frames {
      text += "\n    at "
      if let function = frame.fn, !function.isEmpty {
        text += function
      } else {
        text += "<anonymous>"
      }
      guard let file = frame.file else {
        continue
      }
      text += " (\(file)"
      if let line = frame.line {
        text += ":\(line)"
        if let column = frame.col {
          text += ":\(column)"
        }
      }
      text += ")"
    }
    return text
  }

  package init() {}

  private static func isSameCall(_ old: StackFrame, _ new: StackFrame) -> Bool {
    old.fn == new.fn && old.file == new.file && old.line == new.line && old.col == new.col
  }

  /// Whether two frames stand for the same entry of a list: the same call, of the same
  /// owner. The code the program attaches to a call does not count.
  private static func isSameEntry(_ old: StackFrame, _ new: StackFrame) -> Bool {
    isSameCall(old, new) && (old.app == false) == (new.app == false)
  }

  /// Brings the state in line with what the program now says of `trace`.
  ///
  /// A changed `selected` takes the place of a person's choice, unless it is an earlier
  /// choice coming back. A list of other calls folds its runs again but for the chosen
  /// frame's, and keeps a person's choice while the list still has that number. The cursor
  /// goes with a chosen frame that moves.
  mutating func reconcile(with trace: Stacktrace) {
    error = trace.error
    let isNewLook = (trace.variant ?? .frames) != variant
    variant = trace.variant ?? .frames
    let isNewList =
      trace.frames != frames
      && !trace.frames.elementsEqual(frames, by: Self.isSameEntry)
    if isNewList {
      if let pressed,
        !(trace.frames.indices.contains(pressed)
          && Self.isSameCall(frames[pressed], trace.frames[pressed]))
      {
        self.pressed = nil
      }
      openRuns = []
      if let pick, !trace.frames.indices.contains(pick) {
        self.pick = nil
      }
    }
    frames = trace.frames
    if trace.selected != selected {
      selected = trace.selected
      if !asked.answers(selected) {
        pick = nil
      }
    }
    // The program holds the person's latest choice, so no echo of an earlier one is due.
    if let pick, pick == selected {
      asked = Unanswered()
    }
    let before = chosen
    chosen = settledChoice
    let isMoved = chosen != before
    guard isNewList || isMoved || isNewLook else {
      return
    }
    if let chosen {
      openRun(holding: chosen)
    }
    layRows()
    cursor = isMoved ? chosen.map { .frame($0) } : cursorRow?.cursor
  }

  private mutating func openRun(holding number: Int) {
    guard frames[number].app == false else {
      return
    }
    var first = number
    while first > 0, frames[first - 1].app == false {
      first -= 1
    }
    openRuns.insert(first)
  }

  private mutating func layRows() {
    rows.removeAll(keepingCapacity: true)
    var number = 0
    while number < frames.count {
      guard variant != .mono, frames[number].app == false else {
        rows.append(.frame(number, run: nil))
        number += 1
        continue
      }
      var end = number + 1
      while end < frames.count, frames[end].app == false {
        end += 1
      }
      let isOpen = openRuns.contains(number)
      rows.append(.run(number, count: end - number, isOpen: isOpen))
      if isOpen {
        for inner in number..<end {
          rows.append(.frame(inner, run: number))
        }
      }
      number = end
    }
    rowsLaid += rows.count
  }

  /// The first place whose row starts at a frame `isPast` takes, or the count of the rows.
  private func firstPlace(where isPast: (Int) -> Bool) -> Int {
    var low = 0
    var high = rows.count
    while low < high {
      let middle = (low + high) / 2
      if isPast(rows[middle].first) {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }

  /// The place of the frame `number`, or of the last row before where it would stand.
  private func place(of number: Int) -> Int {
    firstPlace { $0 > number } - 1
  }
}

// MARK: - Events

/// What a stack trace tells its program.
enum StacktraceReport: Equatable, Sendable {
  /// The frame with this number was activated.
  case activate(Int)
  /// The whole trace, as this text, goes to the clipboard.
  case copy(String)
  /// The frame with this number was chosen.
  case select(Int)
}

/// What a key or the pointer did to a stack trace: what it reports, and whether the trace
/// took it.
struct StacktraceOutcome: Equatable, Sendable {
  static let passed = Self(reports: [], isHandled: false)

  var reports: [StacktraceReport]
  var isHandled: Bool

  static func handled(_ reports: [StacktraceReport] = []) -> Self {
    Self(reports: reports, isHandled: true)
  }
}

// MARK: - Keys

extension StacktraceState {
  mutating func down() -> StacktraceOutcome {
    step(1)
  }

  mutating func up() -> StacktraceOutcome {
    step(-1)
  }

  mutating func home() -> StacktraceOutcome {
    move(to: 0)
  }

  mutating func end() -> StacktraceOutcome {
    move(to: rows.count - 1)
  }

  mutating func enter() -> StacktraceOutcome {
    switch cursorRow {
    case .frame(let number, _):
      // A frame that is not chosen is chosen first.
      let reports = number == chosen ? [] : choose(number).reports
      return .handled(reports + [.activate(number)])
    case .run(let first, _, let isOpen):
      return setRun(first, isOpen: !isOpen)
    case nil:
      return .passed
    }
  }

  mutating func space() -> StacktraceOutcome {
    guard case .run(let first, _, let isOpen) = cursorRow else {
      return .passed
    }
    return setRun(first, isOpen: !isOpen)
  }

  mutating func right() -> StacktraceOutcome {
    guard case .run(let first, _, _) = cursorRow else {
      return .passed
    }
    return setRun(first, isOpen: true)
  }

  mutating func left() -> StacktraceOutcome {
    switch cursorRow {
    case .run(let first, _, _):
      return setRun(first, isOpen: false)
    case .frame(_, let first?):
      cursor = .run(first)
      return .handled()
    default:
      return .passed
    }
  }

  /// `c`, which copies the whole trace.
  func copy() -> StacktraceOutcome {
    .handled([.copy(copyText)])
  }

  /// Moves the cursor `places` rows; past the first or the last the key goes on to the
  /// page.
  private mutating func step(_ places: Int) -> StacktraceOutcome {
    guard let place = cursorPlace, rows.indices.contains(place + places) else {
      return .passed
    }
    return move(to: place + places)
  }

  private mutating func move(to place: Int) -> StacktraceOutcome {
    guard rows.indices.contains(place) else {
      return .handled()
    }
    switch rows[place] {
    case .frame(let number, _):
      // Coming back to the chosen frame chooses nothing anew.
      guard number != chosen else {
        cursor = .frame(number)
        return .handled()
      }
      return choose(number)
    case .run(let first, _, _):
      cursor = .run(first)
      return .handled()
    }
  }

  private mutating func choose(_ number: Int) -> StacktraceOutcome {
    pick = number
    chosen = number
    cursor = .frame(number)
    // Once the kind draws, remember a choice only where the trace has a `select` handler:
    // a program without one never answers, and a later `selected` of its own with this
    // number would read as an echo.
    asked.ask(number)
    return .handled([.select(number)])
  }

  private mutating func setRun(_ first: Int, isOpen: Bool) -> StacktraceOutcome {
    guard openRuns.contains(first) != isOpen else {
      return .handled()
    }
    if isOpen {
      openRuns.insert(first)
    } else {
      openRuns.remove(first)
    }
    layRows()
    cursor = cursorRow?.cursor
    return .handled()
  }
}

// MARK: - Mouse

extension StacktraceState {
  /// A click on the frame or the library run at `place` in ``rows``.
  ///
  /// It is the first press a double-click may follow, and stays so until another press. A
  /// view must end it on every cell that is no row, with `clickCopy()` on Copy and
  /// `clickCode()` anywhere else, the message too; else a double-click there activates the
  /// frame clicked last, however long ago.
  mutating func click(row place: Int) -> StacktraceOutcome {
    pressed = nil
    guard rows.indices.contains(place) else {
      return .passed
    }
    switch rows[place] {
    case .frame(let number, _):
      pressed = number
      return choose(number)
    case .run(let first, _, let isOpen):
      return setRun(first, isOpen: !isOpen)
    }
  }

  /// The second press of a double-click, over the row at `place` or, when `nil`, over no
  /// row, as on the code. It activates the frame the first press chose, whatever is under
  /// the pointer by then; after a first press that chose none it is another click.
  ///
  /// Only the second press belongs here. A third click or later does nothing, so a view
  /// sends it neither here, which would activate again, nor to `click(row:)`, since another
  /// frame may be under the pointer.
  mutating func secondPress(row place: Int?) -> StacktraceOutcome {
    if let pressed {
      return .handled([.activate(pressed)])
    }
    guard let place else {
      return .passed
    }
    return click(row: place)
  }

  mutating func clickCopy() -> StacktraceOutcome {
    pressed = nil
    return copy()
  }

  /// A click on the code, or on any other cell that is no row and no button.
  mutating func clickCode() -> StacktraceOutcome {
    pressed = nil
    return .passed
  }
}
