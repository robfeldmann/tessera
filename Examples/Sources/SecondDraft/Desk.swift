// swiftlint:disable sorted_enum_cases

/// A row of the pile that can be chosen.
public enum PileRow: Equatable, Sendable {
  case student(Student)
  case returned
}

public enum Page: Equatable, Sendable {
  /// The pile as a screen of its own, which only the narrow layout has. The wide layout
  /// draws the report for it, beside the pile.
  case pile
  case report
  case run
  case program
  case data
  case changes
  case mark
}

/// The three parts of Mark and return, which the narrow layout shows one at a time.
public enum MarkPart: CaseIterable, Equatable, Sendable {
  case questions
  case goesBack
  case letter
}

/// Where the teacher is.
public struct Place: Equatable, Sendable {
  public var row: PileRow
  public var page: Page
  public var part: MarkPart
  /// The line Program marks, when a frame of the trace led there. The program shown is then
  /// the run that stopped.
  public var line: Int?

  public var student: Student? {
    guard case .student(let student) = row else {
      return nil
    }
    return student
  }

  public init(row: PileRow, page: Page, part: MarkPart = .questions, line: Int? = nil) {
    self.row = row
    self.page = page
    self.part = part
    self.line = line
  }
}

/// A file that can go back with the letter, in the order they are sent.
public enum SentFile: CaseIterable, Equatable, Hashable, Sendable {
  case report
  case output
  case picture
  case changes
}

/// What the teacher did, and when. Everything that comes of it in time is worked out from
/// this and the time now.
///
/// Each action takes the time of the beat at which its key was pressed and keeps it rounded
/// down to a whole 20 ms. Times are on the app's time line, which is
/// `TimelineContext.now`. An action that its key has off does nothing.
public struct Desk: Equatable, Sendable {
  struct Choice: Equatable, Sendable {
    var place: Place
    var since: Duration
  }

  struct Sending: Equatable, Sendable {
    var since: Duration
    /// What was ticked when it was sent, with the names the files had then.
    var files: [Attachment]
    var retriedAt: Duration?
    var removedAt: Duration?
  }

  struct Attachment: Equatable, Sendable {
    var file: SentFile
    var name: String
  }

  struct Work: Equatable, Sendable {
    var notes: [Note]
    var hasRead = false
    var draft = ""
    /// The teacher's messages. Noor's first one is the request for a second try.
    var sent: [Message] = []
    var ranAt: Duration?
    var answers = [Set<Int>](repeating: [], count: 4)
    var ticks: [SentFile: Bool] = [:]
    /// `nil` until the teacher types in the letter, or sends it.
    var letter: String?
    var sending: Sending?
    var frame = 0
    var changesOffset = 0
    var stoppedRunOffset = 0
    var endedRunOffset = 0
  }

  /// The choices still needed, the latest last. A notice asks where the teacher was when
  /// its event came, so those of the last few seconds are kept.
  private(set) var choices = [
    Choice(place: Place(row: .student(.noor), page: .report), since: .zero)
  ]
  public private(set) var showsReturned = false
  public private(set) var isConfirming = false
  private var works: [Student: Work] = [:]

  public init() {}

  /// The time an action keeps for a key pressed at the beat `now`.
  public static func pressTime(_ now: Duration) -> Duration {
    .milliseconds(now.wholeMilliseconds / 20 * 20)
  }

  func work(_ student: Student) -> Work {
    works[student] ?? Work(notes: student.earlierNotes)
  }

  private mutating func change(_ student: Student, _ body: (inout Work) -> Void) {
    body(&works[student, default: Work(notes: student.earlierNotes)])
  }

  /// Makes `place` the latest choice.
  private mutating func go(to place: Place, at time: Duration) {
    let current = self.place(at: time)
    if let student = current.student, place.row == current.row,
      current.page == .report || current.page == .pile,
      [.run, .program, .data, .changes].contains(place.page)
    {
      change(student) { $0.hasRead = true }
    }
    while choices.count > 1, choices[1].since <= time - Notice.longest {
      choices.removeFirst()
    }
    choices.append(Choice(place: place, since: time))
    isConfirming = false
  }

  // MARK: - Moving

  /// ↑ ↓ in the pile, or a click on a row.
  public mutating func choose(_ row: PileRow, at now: Duration) {
    let time = Self.pressTime(now)
    let page: Page = place(at: time).page == .pile ? .pile : .report
    go(to: Place(row: row, page: page), at: time)
  }

  /// Enter on Returned.
  public mutating func toggleReturned() {
    showsReturned.toggle()
  }

  /// A tab or a View item, or Enter in the narrow pile. Does nothing for a page the person
  /// chosen does not have.
  public mutating func open(_ page: Page, at now: Duration) {
    let time = Self.pressTime(now)
    var place = place(at: time)
    if let student = place.student {
      guard pages(for: student, at: time).contains(page) else {
        return
      }
    } else if page != .report {
      return
    }
    place.page = page
    place.part = .questions
    place.line = nil
    go(to: place, at: time)
  }

  /// A tab of the narrow Mark and return.
  public mutating func openPart(_ part: MarkPart, at now: Duration) {
    let time = Self.pressTime(now)
    var place = place(at: time)
    guard place.page == .mark else {
      return
    }
    place.part = part
    go(to: place, at: time)
  }

  /// `[` and `]`: the page beside the one that shows, or the part of Mark and return.
  public mutating func turnPage(by step: Int, at now: Duration) {
    let time = Self.pressTime(now)
    let place = place(at: time)
    if place.page == .mark {
      if let part = MarkPart.allCases.element(beside: place.part, by: step) {
        openPart(part, at: time)
      }
    } else if let student = place.student {
      let pages = pages(for: student, at: time)
      let current = place.page == .pile ? .report : place.page
      if let page = pages.element(beside: current, by: step) {
        open(page, at: time)
      }
    }
  }

  /// Escape, with nothing nearer to close. The wide layout does not call it on the report.
  public mutating func back(at now: Duration) {
    let time = Self.pressTime(now)
    switch place(at: time).page {
    case .run, .program, .data, .changes: open(.report, at: time)
    case .mark: open(.run, at: time)
    case .report:
      var place = place(at: time)
      place.page = .pile
      go(to: place, at: time)
    case .pile: break
    }
  }

  /// `n`: the next person still to mark.
  public mutating func next(at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = nextStudent(after: place(at: time).row, at: time) else {
      return
    }
    go(to: Place(row: .student(student), page: .report), at: time)
  }

  // MARK: - The run

  /// ↑ ↓ in the trace.
  public mutating func chooseFrame(_ frame: Int, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student,
      Content.trace.frames.indices.contains(frame)
    else {
      return
    }
    change(student) { $0.frame = frame }
  }

  /// Enter on a frame: the program that stopped, at the frame's line.
  public mutating func showFrame(at now: Duration) {
    let time = Self.pressTime(now)
    var place = place(at: time)
    guard let student = place.student, showsTrace(for: student, at: time) else {
      return
    }
    place.page = .program
    place.line = Content.trace.frames[frame(for: student)].line
    go(to: place, at: time)
  }

  /// Shift-J and Shift-K, by the rows of a page of the changes.
  public mutating func scrollChanges(by rows: Int, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student else {
      return
    }
    change(student) { $0.changesOffset = max(0, $0.changesOffset + rows) }
  }

  /// What the Scroll of the narrow Run reports, and what `r` writes: the run that stopped
  /// and the page after a run have a place each.
  public mutating func scrollRun(to offset: Int, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student else {
      return
    }
    let reachedEnd = runReachedEnd(for: student, at: time)
    change(student) {
      if reachedEnd {
        $0.endedRunOffset = offset
      } else {
        $0.stoppedRunOffset = offset
      }
    }
  }

  /// `r` on Run.
  public mutating func runSecondTry(at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canRun(student, at: time) else {
      return
    }
    change(student) { $0.ranAt = time }
  }

  // MARK: - Notes and messages

  /// Saves a new note and returns its id, or `nil` once the work is sent.
  @discardableResult
  public mutating func saveNote(
    quote: String,
    text: String,
    offset: Int? = nil,
    at now: Duration
  ) -> Int? {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student) else {
      return nil
    }
    let id = (work(student).notes.map(\.id).max() ?? 0) + 1
    change(student) {
      $0.notes.append(Note(id: id, quote: quote, text: text, offset: offset))
      $0.hasRead = true
    }
    return id
  }

  public mutating func changeNote(_ id: Int, text: String, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student) else {
      return
    }
    change(student) {
      if let index = $0.notes.firstIndex(where: { $0.id == id }) {
        $0.notes[index].text = text
      }
    }
  }

  public mutating func deleteNote(_ id: Int, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student) else {
      return
    }
    change(student) { $0.notes.removeAll { $0.id == id } }
  }

  /// Typing in the message field.
  public mutating func setDraft(_ text: String, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student else {
      return
    }
    change(student) { $0.draft = text }
  }

  /// `a`: the drafted request in the field, if it is empty.
  public mutating func fillDraft(at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canAsk(student, at: time) else {
      return
    }
    change(student) {
      if $0.draft.isEmpty {
        $0.draft = Content.request
      }
    }
  }

  /// Enter in the message field.
  public mutating func sendDraft(at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, !isReturned(student, at: time),
      work(student).draft.contains(where: { !$0.isWhitespace })
    else {
      return
    }
    change(student) {
      $0.sent.append(Message(sender: .teacher, time: time, text: $0.draft))
      $0.draft = ""
    }
  }

  // MARK: - Mark and return

  /// `m`.
  public mutating func openMark(at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, !isReturned(student, at: time) else {
      return
    }
    let part: MarkPart = work(student).sending == nil ? .questions : .goesBack
    go(to: Place(row: .student(student), page: .mark, part: part), at: time)
  }

  /// Ticks a choice of a question, both counted from zero. A question with one answer keeps
  /// the choice; one with several ticks or unticks it.
  public mutating func answer(question: Int, choice: Int, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student) else {
      return
    }
    let questions = Content.questions(for: student)
    guard questions.indices.contains(question),
      questions[question].choices.indices.contains(choice)
    else {
      return
    }
    change(student) {
      if !questions[question].allowsMany {
        $0.answers[question] = [choice]
      } else if $0.answers[question].remove(choice) == nil {
        $0.answers[question].insert(choice)
      }
    }
  }

  /// A toggle of What goes back.
  public mutating func toggleFile(_ file: SentFile, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student),
      isEnabled(file, for: student, at: time)
    else {
      return
    }
    let ticked = isTicked(file, for: student, at: time)
    change(student) { $0.ticks[file] = !ticked }
  }

  public mutating func editLetter(_ text: String, at now: Duration) {
    let time = Self.pressTime(now)
    guard let student = place(at: time).student, canEdit(student) else {
      return
    }
    change(student) { $0.letter = text }
  }

  /// Enter with all four questions answered, or Send back.
  public mutating func askToSend(at now: Duration) {
    let time = Self.pressTime(now)
    var place = place(at: time)
    guard let student = place.student, place.page == .mark, canEdit(student),
      firstUnanswered(for: student) == nil
    else {
      return
    }
    place.part = .goesBack
    go(to: place, at: time)
    isConfirming = true
  }

  /// Escape or Cancel on the confirm.
  public mutating func cancelSend(at now: Duration) {
    let time = Self.pressTime(now)
    var place = place(at: time)
    guard isConfirming else {
      return
    }
    place.part = .questions
    go(to: place, at: time)
  }

  /// `y`, or Send on the confirm.
  public mutating func send(at now: Duration) {
    let time = Self.pressTime(now)
    let place = place(at: time)
    guard isConfirming, let student = place.student else {
      return
    }
    let letter = letter(for: student, at: time)
    let files = tickedFiles(for: student, at: time).map {
      Attachment(file: $0, name: name(of: $0, for: student, at: time))
    }
    change(student) {
      $0.letter = letter
      $0.sending = Sending(since: time, files: files)
    }
    go(to: place, at: time)
  }

  /// `r` on Mark and return, or Retry.
  public mutating func retry(at now: Duration) {
    let time = Self.pressTime(now)
    let place = place(at: time)
    guard let student = place.student, place.page == .mark,
      hasFailedFile(student, at: time)
    else {
      return
    }
    change(student) { $0.sending?.retriedAt = time }
  }

  /// `×` on the failed file: the work goes without it.
  public mutating func removeFailed(at now: Duration) {
    let time = Self.pressTime(now)
    let place = place(at: time)
    guard let student = place.student, place.page == .mark,
      hasFailedFile(student, at: time)
    else {
      return
    }
    change(student) { $0.sending?.removedAt = time }
  }
}

extension Array where Element: Equatable {
  /// The element `step` places after `element`, stopping at the ends.
  fileprivate func element(beside element: Element, by step: Int) -> Element? {
    guard let index = firstIndex(of: element) else {
      return nil
    }
    let other = Swift.min(Swift.max(index + step, 0), count - 1)
    return other == index ? nil : self[other]
  }
}

extension Duration {
  var wholeMilliseconds: Int64 {
    let (seconds, attoseconds) = components
    return seconds * 1_000 + attoseconds / 1_000_000_000_000_000
  }
}
// swiftlint:enable sorted_enum_cases
