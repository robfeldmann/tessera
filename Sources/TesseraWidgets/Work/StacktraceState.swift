@_spi(Kinds) import TesseraCore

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
  var copyConfirmation = CopyConfirmation()
  private var error: StackError?
  /// The words the calls and ``title`` are measured and written in.
  private var words = Wording().stacktrace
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
  private var look = StacktraceStyle.Look.frames
  /// Whether the program takes `select`, and so may answer a choice.
  private var answersSelection = false
  /// Whether the program's selection is a constant, so that no choice changes.
  private var isFixed = false
  /// The frame the last click chose, which the second press of a double-click activates.
  private var pressed: Int?
  /// The first frame of the library run the last click folded or unfolded.
  private var pressedRun: Int?
  /// Whether the last click was on the code or another cell that is no row.
  private var pressedCode = false

  /// The rows from the top.
  private(set) var rows: [StacktraceRow] = []
  /// The number of the chosen frame; `nil` without frames.
  private(set) var chosen: Int?
  /// `nil` without frames.
  private(set) var cursor: StacktraceCursor?
  /// How many rows were ever laid, the measure of the work done on them.
  private(set) var rowsLaid = 0

  /// The error as one line, `type: message`, or the word for one that has neither.
  private(set) var title = ""
  /// The error and every call with its full path, the folded ones too, in English whatever
  /// the words on the screen: it is pasted where a trace as engines write it is expected.
  private(set) var copyText = ""
  /// The cells of the widest function and file of the calls, a library's two cells in.
  private(set) var longestCall = 0
  /// The cells each call takes as the plain look writes it on one row.
  private(set) var plainWidths: [Int] = []
  /// The lines of the longest source a call came with; 0 where none has any.
  private(set) var longestExcerpt = 0
  /// Which list of calls this is, counted up with each new one.
  private(set) var list = 0
  /// The highlighter's tokens for the source of the chosen call.
  var highlighted = CodeViewState()
  /// What of the last layout the next one takes over.
  var kept = StacktraceKept()
  /// The rows of the list scrolled past, where the view has fewer than it likes.
  var scroll = ListScroll()
  /// Whether the wheel scrolled last, so the window stays where it left it.
  var wheeled = false
  /// Whether the trace itself has the focus.
  var isFocused = false
  /// Whether the last event was a press on words, which did nothing but give the focus.
  var isPressedOnWords = false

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
  var cursorRow: StacktraceRow? {
    cursorPlace.map { rows[$0] }
  }

  /// The place in ``rows`` of the chosen frame; `nil` while its library run is folded.
  var chosenPlace: Int? {
    guard let chosen else {
      return nil
    }
    let place = place(of: chosen)
    guard rows.indices.contains(place), case .frame(chosen, _) = rows[place] else {
      return nil
    }
    return place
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

  package init() {}

  private static func title(
    of error: StackError?, in words: Wording.Stacktrace
  ) -> String {
    let text = [error?.type, error?.message]
      .compactMap { $0.flatMap { $0.isEmpty ? nil : $0 } }
      .joined(separator: ": ")
    return text.isEmpty ? words.error : text
  }

  private static func copyText(of error: StackError?, frames: [StackFrame]) -> String {
    let english = Wording().stacktrace
    var text = title(of: error, in: english)
    for frame in frames {
      text += "\n    " + english.call(Stacktrace.name(of: frame, in: english))
      if let place = Stacktrace.place(of: frame) {
        text += " (\(place))"
      }
    }
    return text
  }

  private static func isSameCall(_ old: StackFrame, _ new: StackFrame) -> Bool {
    old.function == new.function && old.file == new.file && old.line == new.line
      && old.column == new.column
  }

  /// Whether two frames stand for the same entry of a list: the same call, of the same
  /// owner. The code the program attaches to a call does not count.
  private static func isSameEntry(_ old: StackFrame, _ new: StackFrame) -> Bool {
    isSameCall(old, new) && (old.app == false) == (new.app == false)
  }

  /// Measures the calls once for each list and its words, so that a frame on screen measures none.
  private mutating func measure() {
    list += 1
    longestCall = 0
    plainWidths = frames.map { frame in
      let name = Stacktrace.name(of: frame, in: words)
      var call = cellWidth(of: name) + (frame.app == false ? 2 : 0)
      var plain = cellWidth(of: words.call(name))
      if let place = Stacktrace.place(of: frame), let file = frame.file {
        plain += 3 + cellWidth(of: place)
        let base = file.split(separator: "/").last ?? Substring(file)
        call += 1 + cellWidth(of: String(base))
        call += frame.line.map { cellWidth(of: ":\($0)") } ?? 0
      }
      longestCall = max(longestCall, call)
      return plain
    }
  }

  /// Brings the state in line with what the program now says of `trace`.
  ///
  /// A changed `selected` takes the place of a person's choice, unless it is an earlier
  /// choice coming back. A list of other calls folds its runs again but for the chosen
  /// frame's, and keeps a person's choice while the list still has that number. The cursor
  /// goes with a chosen frame that moves.
  mutating func reconcile(with trace: Stacktrace) {
    let isNewError = trace.error != error
    error = trace.error
    let isNewLook = trace.look != look
    let isNewWords = !words.writesCalls(as: trace.wording.stacktrace)
    if isNewWords {
      words = trace.wording.stacktrace
    }
    look = trace.look
    answersSelection = trace.answersSelection
    isFixed = trace.isFixed
    // A selection is what says which call is chosen, so a write it did not take is undone.
    if trace.isBound {
      pick = nil
    }
    if !answersSelection {
      asked = Unanswered()
    }
    let isChanged = trace.frames != frames
    let isNewList =
      isChanged && !trace.frames.elementsEqual(frames, by: Self.isSameEntry)
    // Code can arrive for a call without making a new list.
    if isChanged {
      longestExcerpt = trace.frames.reduce(0) { max($0, $1.source?.lines.count ?? 0) }
    }
    if isNewList {
      let earlier = frames
      func isStillThere(_ number: Int) -> Bool {
        trace.frames.indices.contains(number)
          && Self.isSameCall(earlier[number], trace.frames[number])
      }
      pressed = pressed.flatMap { isStillThere($0) ? $0 : nil }
      pressedRun = pressedRun.flatMap { isStillThere($0) ? $0 : nil }
      openRuns = []
      if let pick, !trace.frames.indices.contains(pick) {
        self.pick = nil
      }
    }
    frames = trace.frames
    if isNewList || isNewWords {
      measure()
    }
    if isNewError || isNewWords || title.isEmpty {
      title = Self.title(of: error, in: words)
    }
    if isNewList || isNewError || copyText.isEmpty {
      copyText = Self.copyText(of: error, frames: frames)
    }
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
    wheeled = false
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
      guard look != .mono, frames[number].app == false else {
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

  /// Enter; on a frame it does nothing unless `activates`, and goes on to the page.
  mutating func enter(activates: Bool = true) -> StacktraceOutcome {
    switch cursorRow {
    case .frame(let number, _):
      guard activates else {
        return .passed
      }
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

  /// Chooses the frame `number` for a driver, unfolding the library run that holds it.
  mutating func select(_ number: Int) -> StacktraceOutcome {
    guard frames.indices.contains(number) else {
      return .passed
    }
    openRun(holding: number)
    layRows()
    return choose(number)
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
    cursor = .frame(number)
    guard !isFixed else {
      return .handled()
    }
    pick = number
    chosen = number
    // A program that takes no `select`, or states no `selected`, never answers: a later
    // `selected` of its own with this number is its own news, not an echo.
    if answersSelection, selected != nil {
      asked.ask(number)
    }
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
  /// view must end it on every cell that is no row, with `clickCode()`, the message too;
  /// else a double-click there activates the frame clicked last, however long ago.
  mutating func click(row place: Int) -> StacktraceOutcome {
    pressed = nil
    pressedRun = nil
    pressedCode = false
    guard rows.indices.contains(place) else {
      return .passed
    }
    switch rows[place] {
    case .frame(let number, _):
      pressed = number
      return choose(number)
    case .run(let first, _, let isOpen):
      pressedRun = first
      return setRun(first, isOpen: !isOpen)
    }
  }

  /// The second press of a double-click, over the row at `place` or, when `nil`, over no
  /// row, as on the code. Whatever is under the pointer by then, it activates the frame the
  /// first press chose, or folds or unfolds the run the first press did, and after a first
  /// press on neither it does nothing. Where a new list no longer has that frame or run at
  /// its number, it is a click of its own.
  ///
  /// Only the second press belongs here. A third click or later does nothing, so a view
  /// sends it neither here, which would activate again, nor to `click(row:)`, since another
  /// frame may be under the pointer.
  mutating func secondPress(row place: Int?) -> StacktraceOutcome {
    if let pressed {
      return .handled([.activate(pressed)])
    }
    if let pressedRun {
      for case .run(pressedRun, _, let isOpen) in rows {
        return setRun(pressedRun, isOpen: !isOpen)
      }
    }
    guard let place, !pressedCode else {
      return .passed
    }
    return click(row: place)
  }

  /// A click on the code, or on any other cell that is no row and no button.
  mutating func clickCode() -> StacktraceOutcome {
    pressed = nil
    pressedRun = nil
    pressedCode = true
    return .passed
  }
}
