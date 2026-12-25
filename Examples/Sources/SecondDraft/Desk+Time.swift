// swiftlint:disable sorted_enum_cases

/// The mark of a person in the pile and in the header.
public enum Status: Equatable, Sendable {
  case stopped
  case ran
  case askedAgain
  case secondTryToCome
  case toRun
  case notAllSent
  case returned(Grade)

  /// `nil` for a person returned, who has a grade in its place.
  public var symbol: String? {
    switch self {
    case .stopped: "✘"
    case .ran: "✔"
    case .askedAgain, .secondTryToCome, .toRun: "◷"
    case .notAllSent: "⚠"
    case .returned: nil
    }
  }

  public var words: String {
    switch self {
    case .stopped: "stopped"
    case .ran: "ran"
    case .askedAgain: "asked again"
    case .secondTryToCome: "second try to come"
    case .toRun: "to run"
    case .notAllSent: "not all sent"
    case .returned(let grade): "returned · \(grade.words)"
    }
  }
}

/// What Run has under its parts.
public enum Strip: Equatable, Sendable {
  /// The sentence from the brief and the button that asks for a second try.
  case brief
  /// The teacher's message, and ``Content/reading``.
  case reading
  /// The answer; no file yet.
  case answered
  /// The answer and the file, with `step` of its bar's 20 steps.
  case uploading(step: Int)
  /// The file is here, with the button that runs it.
  case here
  /// The second run is printing: the answer and the file, without the button.
  case running
  /// A line about a run that reached its end, and the button Mark and return.
  case ended(String)
  /// Dev, who was asked before the demo starts, and the button Mark and return.
  case asked(String)
}

/// How far a file has got.
public enum FileState: Equatable, Sendable {
  case waiting
  /// `step` of the bar's 20 steps.
  case uploading(step: Int)
  /// The connection was lost, at `step` of 20.
  case failed(step: Int)
  case sent
  /// Left out with `×`.
  case removed
}

/// A file on its way.
public struct Outgoing: Equatable, Sendable {
  public var file: SentFile
  public var name: String
  public var state: FileState
}

/// The newest run that has lines to show.
public struct Printed: Equatable, Sendable {
  public var run: Int
  public var time: Duration
  public var lines: ArraySlice<String>
  /// Whether more lines are to come.
  public var isRunning: Bool
}

/// A toast.
public struct Notice: Equatable, Sendable {
  public enum Event: Equatable, Sendable {
    case secondTryIsHere
    case sent(without: String?)
    case notAllSent
  }

  static let longest = Duration.milliseconds(5_200)

  public var event: Event
  public var student: Student
  public var since: Duration

  public var text: String {
    switch event {
    case .secondTryIsHere: "\(student.firstName)'s second try is here"
    case .sent(nil): "Sent to \(student.firstName)"
    case .sent(let name?): "Sent to \(student.firstName), without \(name)"
    case .notAllSent: "Not everything reached \(student.firstName)"
    }
  }

  public var isFailure: Bool { event == .notAllSent }

  /// How long a toast of this tone stays.
  public var duration: Duration { isFailure ? Self.longest : .milliseconds(2_200) }
}

public struct ChecklistStep: Equatable, Sendable {
  public enum State: Equatable, Sendable {
    case todo
    case active
    case done
    case blocked
  }

  public var title: String
  public var state: State
  public var detail: String?

  public init(_ title: String, _ state: State, detail: String? = nil) {
    self.title = title
    self.state = state
    self.detail = detail
  }
}

public struct ChecklistPhase: Equatable, Sendable {
  public var title: String
  public var steps: [ChecklistStep]

  public var done: Int { steps.count { $0.state == .done } }

  public init(title: String, steps: [ChecklistStep]) {
    self.title = title
    self.steps = steps
  }
}

// The times of the second try and its run, from the key that caused them.
private let answerAfter = Duration.seconds(4)
private let uploadAfter = Duration.seconds(6)
private let uploadStep = Duration.milliseconds(200)
private let hereAfter = Duration.seconds(10)
private let lineEvery = Duration.milliseconds(300)
private let printedAfter = Duration.milliseconds(2_100)
// The times of a sending.
private let fileTakes = Duration.milliseconds(1_200)
private let fileStep = Duration.milliseconds(60)
private let failingFile = 2
private let failingStep = 12
private let letterTakes = Duration.milliseconds(600)

extension Desk {
  // MARK: - Time

  /// The time at which everything now running is over, which the fast beat runs until, and
  /// zero when nothing ever ran.
  public var busyUntil: Duration {
    var end = Duration.zero
    for student in Student.allCases {
      if let asked = requestTime(for: student) {
        end = max(end, asked + hereAfter)
      }
      if let ran = work(student).ranAt {
        end = max(end, ran + printedAfter)
      }
      if let sending = work(student).sending {
        end = max(end, returnedTime(student) ?? queueEnd(sending))
      }
    }
    return end
  }

  // MARK: - Where the teacher is

  /// What shows at `now`: the place last chosen, unless a sending that ended since has
  /// moved it on.
  public func place(at now: Duration) -> Place {
    place(of: choices.last { $0.since <= now } ?? choices[0], at: now)
  }

  private func place(of choice: Choice, at now: Duration) -> Place {
    var place = choice.place
    guard let student = place.student else {
      return place
    }
    if student.earlierGrade == nil, let returned = returnedTime(student), returned <= now
    {
      if place.page == .mark, choice.since < returned {
        if let next = nextStudent(after: place.row, at: returned) {
          return Place(row: .student(next), page: .report)
        }
        return Place(row: .returned, page: .pile)
      }
      if place.page != .pile {
        place.page = .report
      } else if !showsReturned {
        place.row = .returned
      }
    }
    if place.page == .mark, let failure = failureTime(student), failure <= now,
      failure > choice.since
    {
      place.part = .goesBack
    }
    return place
  }

  /// The next person still to mark after `row`, the first after the last; `nil` when nobody
  /// else is left.
  public func nextStudent(after row: PileRow, at now: Duration) -> Student? {
    let order = Student.allCases
    let start =
      if case .student(let student) = row, let index = order.firstIndex(of: student) {
        index
      } else {
        order.count - 1
      }
    return (1...order.count).lazy
      .map { order[(start + $0) % order.count] }
      .first { .student($0) != row && !isReturned($0, at: now) }
  }

  /// The tabs of a person.
  public func pages(for student: Student, at now: Duration) -> [Page] {
    if isReturned(student, at: now) {
      return [.report]
    }
    switch student {
    case .noor:
      return secondRunIsOver(at: now)
        ? [.report, .run, .program, .data, .changes]
        : [.report, .run, .program, .data]
    case .dev: return [.report, .run, .program, .data]
    default: return [.report, .run, .data]
    }
  }

  // MARK: - The pile

  /// Those still to mark, in the pile's order.
  public func toMark(at now: Duration) -> [Student] {
    Student.allCases.filter { !isReturned($0, at: now) }
  }

  /// Those returned before the demo, then those sent back since, in the order the work
  /// reached them.
  public func returned(at now: Duration) -> [Student] {
    Student.allCases.filter { $0.earlierGrade != nil }
      + Student.allCases
      .filter { $0.earlierGrade == nil && isReturned($0, at: now) }
      .sorted { (returnedTime($0) ?? .zero) < (returnedTime($1) ?? .zero) }
  }

  /// The rows of the List, without the line about those not in.
  public func pileRows(at now: Duration) -> [PileRow] {
    var rows = toMark(at: now).map(PileRow.student)
    rows.append(.returned)
    if showsReturned {
      rows += returned(at: now).map(PileRow.student)
    }
    return rows
  }

  /// Whether the work had gone back by `now`, before the demo or during it.
  public func isReturned(_ student: Student, at now: Duration) -> Bool {
    student.earlierGrade != nil || returnedTime(student).map { $0 <= now } ?? false
  }

  /// The mark the work went back with, or goes with once all four answers are given.
  public func grade(for student: Student) -> Grade? {
    student.earlierGrade
      ?? work(student).answers[3].first.map { Grade.allCases[$0] }
  }

  /// The mark beside a person's name at `now`.
  public func status(for student: Student, at now: Duration) -> Status {
    if isReturned(student, at: now), let grade = grade(for: student) {
      return .returned(grade)
    }
    let place = place(at: now)
    if hasFailedFile(student, at: now),
      place.student != student || place.page != .mark
    {
      return .notAllSent
    }
    if runReachedEnd(for: student, at: now) {
      return .ran
    }
    if student == .dev {
      return .secondTryToCome
    }
    guard let asked = requestTime(for: student) else {
      return .stopped
    }
    return now < asked + hereAfter ? .askedAgain : .toRun
  }

  /// The status in words, with the notes on a report whose program has finished, or that it
  /// has not been read.
  public func pileWords(for student: Student, at now: Duration) -> String {
    let status = status(for: student, at: now)
    guard status == .stopped || status == .ran else {
      return status.words
    }
    let work = work(student)
    return switch work.notes.count {
    case 0: work.hasRead ? status.words : "\(status.words) · not read"
    case 1: "\(status.words) · 1 note"
    case let count: "\(status.words) · \(count) notes"
    }
  }

  // MARK: - The run

  /// Whether the newest run that is over reached its end. The tab of Run has its mark from
  /// this.
  public func runReachedEnd(for student: Student, at now: Duration) -> Bool {
    student == .noor ? secondRunIsOver(at: now) : !student.firstRunStopped
  }

  /// When the newest run that is over was.
  public func runTime(for student: Student, at now: Duration) -> Duration {
    if student == .noor, secondRunIsOver(at: now), let ran = work(student).ranAt {
      return ran
    }
    return student.firstRunTime
  }

  /// When the second try was asked for, during the demo.
  public func requestTime(for student: Student) -> Duration? {
    student == .noor ? work(student).sent.first?.time : nil
  }

  /// When the second try's file arrived.
  public func secondTryTime(for student: Student, at now: Duration) -> Duration? {
    guard let asked = requestTime(for: student), now >= asked + hereAfter else {
      return nil
    }
    return asked + hereAfter
  }

  private func secondRunIsOver(at now: Duration) -> Bool {
    work(.noor).ranAt.map { now >= $0 + printedAfter } ?? false
  }

  /// Whether `a` is on.
  public func canAsk(_ student: Student, at now: Duration) -> Bool {
    student == .noor && work(student).sent.isEmpty && !isReturned(student, at: now)
  }

  /// Whether `r` runs the second try.
  public func canRun(_ student: Student, at now: Duration) -> Bool {
    secondTryTime(for: student, at: now) != nil && work(student).ranAt == nil
      && !isReturned(student, at: now)
  }

  /// `nil` for a person returned.
  public func strip(for student: Student, at now: Duration) -> Strip? {
    if isReturned(student, at: now) {
      return nil
    }
    if student == .dev {
      return .asked(Content.devWasAsked)
    }
    if !student.firstRunStopped {
      return .ended(Content.firstRunEnded)
    }
    guard let asked = requestTime(for: student) else {
      return .brief
    }
    let elapsed = now - asked
    if elapsed < answerAfter {
      return .reading
    }
    if elapsed < uploadAfter {
      return .answered
    }
    if elapsed < hereAfter {
      return .uploading(step: steps(of: uploadStep, in: elapsed - uploadAfter))
    }
    if work(student).ranAt == nil {
      return .here
    }
    return secondRunIsOver(at: now) ? .ended(Content.secondRunEnded) : .running
  }

  /// What the newest run has printed by `now`.
  public func printed(for student: Student, at now: Duration) -> Printed {
    if student == .noor, let ran = work(student).ranAt {
      let count = min(Content.endedOutput.count, steps(of: lineEvery, in: now - ran))
      return Printed(
        run: 2,
        time: ran,
        lines: Content.endedOutput.prefix(count),
        isRunning: now < ran + printedAfter
      )
    }
    return Printed(
      run: 1,
      time: student.firstRunTime,
      lines: (student.firstRunStopped ? Content.stoppedOutput : Content.endedOutput)[...],
      isRunning: false
    )
  }

  /// Picture 4, as the newest run that is over left it.
  public func picture(for student: Student, at now: Duration) -> Picture {
    runReachedEnd(for: student, at: now) ? .skerryPoint : .unfinished
  }

  /// Whether Run has the trace: the newest run that is over stopped.
  public func showsTrace(for student: Student, at now: Duration) -> Bool {
    !runReachedEnd(for: student, at: now)
  }

  /// The frame the trace has chosen, counted from the newest.
  public func frame(for student: Student) -> Int {
    work(student).frame
  }

  /// The `draw.py` that Program shows: with a line from a frame the one that stopped, and
  /// otherwise the newest that is here.
  public func program(for student: Student, at now: Duration) -> String {
    place(at: now).line == nil && secondTryTime(for: student, at: now) != nil
      ? Content.secondTry : Content.firstTry
  }

  /// How far the changes are scrolled, in rows.
  public func changesOffset(for student: Student) -> Int {
    work(student).changesOffset
  }

  /// How far the narrow Run is scrolled.
  public func runOffset(for student: Student, at now: Duration) -> Int {
    runReachedEnd(for: student, at: now)
      ? work(student).endedRunOffset : work(student).stoppedRunOffset
  }

  // MARK: - Notes and messages

  /// The notes on a person's report, in the order they were made.
  public func notes(for student: Student) -> [Note] {
    work(student).notes
  }

  /// What stands in the message field.
  public func draft(for student: Student) -> String {
    work(student).draft
  }

  /// Every message with a person, the newest last.
  public func messages(with student: Student, at now: Duration) -> [Message] {
    var messages = work(student).sent
    if student == .noor {
      messages.insert(
        Message(sender: .student, time: LabClock.time(15, 12), text: Content.question),
        at: 0
      )
      if let asked = requestTime(for: student), now >= asked + answerAfter {
        let reply = Message(
          sender: .student,
          time: asked + answerAfter,
          text: Content.reply
        )
        let later = messages.firstIndex { $0.time > reply.time } ?? messages.endIndex
        messages.insert(reply, at: later)
      }
    }
    return messages
  }

  // MARK: - Mark and return

  /// Whether notes, answers, ticks and the letter can still be changed.
  public func canEdit(_ student: Student) -> Bool {
    student.earlierGrade == nil && work(student).sending == nil
  }

  /// The ticked choices of each of the four questions.
  public func answers(for student: Student) -> [[Int]] {
    work(student).answers.map { $0.sorted() }
  }

  /// How many of the four questions have an answer.
  public func answered(for student: Student) -> Int {
    work(student).answers.count { !$0.isEmpty }
  }

  /// The question the focus goes to, counted from zero.
  public func firstUnanswered(for student: Student) -> Int? {
    work(student).answers.firstIndex { $0.isEmpty }
  }

  /// Whether a file's toggle can be ticked.
  public func isEnabled(
    _ file: SentFile,
    for student: Student,
    at now: Duration
  ) -> Bool {
    switch file {
    case .report, .output: true
    case .picture: runReachedEnd(for: student, at: now)
    case .changes: student == .noor && secondRunIsOver(at: now)
    }
  }

  /// Whether a file goes back with the letter.
  public func isTicked(
    _ file: SentFile,
    for student: Student,
    at now: Duration
  ) -> Bool {
    isEnabled(file, for: student, at: now)
      && work(student).ticks[file] ?? (file != .changes)
  }

  /// The files that go back, in the order they are sent.
  public func tickedFiles(for student: Student, at now: Duration) -> [SentFile] {
    SentFile.allCases.filter { isTicked($0, for: student, at: now) }
  }

  /// The words of a file's toggle.
  public func label(
    of file: SentFile,
    for student: Student,
    at now: Duration
  ) -> String {
    switch file {
    case .report: notes(for: student).isEmpty ? "The report" : "The report with your note"
    case .output: "What run \(newestRun(of: student, at: now)) printed"
    case .picture: "The picture of Skerry Point"
    case .changes: "What changed in draw.py"
    }
  }

  /// The name a file is sent under.
  public func name(of file: SentFile, for student: Student, at now: Duration) -> String {
    switch file {
    case .report: "report.md"
    case .output: "run-\(newestRun(of: student, at: now)).txt"
    case .picture: Picture.skerryPoint.name
    case .changes: "changes.diff"
    }
  }

  private func newestRun(of student: Student, at now: Duration) -> Int {
    student == .noor && secondRunIsOver(at: now) ? 2 : 1
  }

  /// The letter as it stands, which is the draft until the teacher types in it.
  public func letter(for student: Student, at now: Duration) -> String {
    if let letter = work(student).letter {
      return letter
    }
    return student == .noor && secondRunIsOver(at: now)
      ? Content.letter : "Dear \(student.firstName),"
  }

  /// What the confirm asks. The narrow one leaves out the name.
  public func confirmQuestion(
    for student: Student,
    isNarrow: Bool,
    at now: Duration
  ) -> String {
    let count = tickedFiles(for: student, at: now).count
    let what =
      switch count {
      case 0: "the letter"
      case 1: "1 file and the letter"
      default: "\(count) files and the letter"
      }
    return isNarrow ? "Send \(what)?" : "Send \(what) to \(student.firstName)?"
  }

  // MARK: - The sending

  /// The files on their way or arrived, or none before the work is sent.
  public func outgoing(for student: Student, at now: Duration) -> [Outgoing] {
    guard let sending = work(student).sending else {
      return []
    }
    let fails = hasFailingFile(sending)
    return sending.files.enumerated().map { index, attachment in
      let start = sending.since + startOfFile(index, fails: fails)
      let state: FileState =
        if fails && index == failingFile {
          failingState(sending, start: start, at: now)
        } else {
          state(from: start, at: now)
        }
      return Outgoing(file: attachment.file, name: attachment.name, state: state)
    }
  }

  /// Whether files or the letter are still to arrive.
  public func isSending(_ student: Student, at now: Duration) -> Bool {
    work(student).sending != nil && !isReturned(student, at: now)
  }

  /// Whether a file waits for Retry or `×`.
  public func hasFailedFile(_ student: Student, at now: Duration) -> Bool {
    guard let failure = failureTime(student), let sending = work(student).sending else {
      return false
    }
    return failure <= now && sending.retriedAt == nil && sending.removedAt == nil
  }

  private func state(from start: Duration, at now: Duration) -> FileState {
    if now < start {
      return .waiting
    }
    return now < start + fileTakes
      ? .uploading(step: steps(of: fileStep, in: now - start)) : .sent
  }

  private func failingState(
    _ sending: Sending,
    start: Duration,
    at now: Duration
  ) -> FileState {
    let failure = start + fileStep * failingStep
    if now < failure {
      return state(from: start, at: now)
    }
    if let removed = sending.removedAt, removed <= now {
      return .removed
    }
    if let retried = sending.retriedAt, retried <= now {
      return state(from: max(retried, queueEnd(sending)), at: now)
    }
    return .failed(step: failingStep)
  }

  /// The third file fails of the first sending in the demo that has three.
  private func hasFailingFile(_ sending: Sending) -> Bool {
    sending.files.count > failingFile
      && !Student.allCases.contains {
        work($0).sending.map {
          $0.files.count > failingFile && $0.since < sending.since
        } ?? false
      }
  }

  /// When the file at `index` starts, after the send: each follows the one before, and the
  /// one after the failed file starts when that one stops.
  private func startOfFile(_ index: Int, fails: Bool) -> Duration {
    let whole = fileTakes * index
    return fails && index > failingFile
      ? whole - fileTakes + fileStep * failingStep : whole
  }

  /// When the last file of the first round is through, or has failed.
  private func queueEnd(_ sending: Sending) -> Duration {
    let count = sending.files.count
    let fails = hasFailingFile(sending)
    if count == 0 {
      return sending.since
    }
    let last = count - 1
    let takes =
      fails && last == failingFile ? fileStep * failingStep : fileTakes
    return sending.since + startOfFile(last, fails: fails) + takes
  }

  private func failureTime(_ student: Student) -> Duration? {
    guard let sending = work(student).sending, hasFailingFile(sending) else {
      return nil
    }
    return sending.since + startOfFile(failingFile, fails: true) + fileStep * failingStep
  }

  /// When the letter is through and the work counts as returned; `nil` before it is sent,
  /// and while a failed file waits for the teacher.
  private func returnedTime(_ student: Student) -> Duration? {
    guard let sending = work(student).sending else {
      return nil
    }
    let filesDone: Duration
    if !hasFailingFile(sending) {
      filesDone = queueEnd(sending)
    } else if let removed = sending.removedAt {
      filesDone = max(removed, queueEnd(sending))
    } else if let retried = sending.retriedAt {
      filesDone = max(retried, queueEnd(sending)) + fileTakes
    } else {
      return nil
    }
    return filesDone + letterTakes
  }

  // MARK: - The checklist

  /// The three phases under the pile; none for a person returned.
  public func checklist(for student: Student, at now: Duration) -> [ChecklistPhase] {
    guard !isReturned(student, at: now) else {
      return []
    }
    let work = work(student)
    var run = [
      runReachedEnd(for: student, at: now)
        ? ChecklistStep("Run draw.py", .done)
        : ChecklistStep("Run draw.py", .blocked, detail: "Stops after 3 of 5")
    ]
    if student.firstRunStopped {
      let secondTry: ChecklistStep.State =
        if secondTryTime(for: student, at: now) != nil {
          .done
        } else if student == .dev || requestTime(for: student) != nil {
          .active
        } else {
          .todo
        }
      run.append(ChecklistStep("Second try", secondTry))
    }
    let questions: ChecklistStep.State =
      switch answered(for: student) {
      case 0: .todo
      case work.answers.count: .done
      default: .active
      }
    return [
      ChecklistPhase(
        title: "Read",
        steps: [
          ChecklistStep("Report", work.hasRead ? .done : .active),
          ChecklistStep("Margin note", work.notes.isEmpty ? .todo : .done),
        ]
      ),
      ChecklistPhase(title: "Run", steps: run),
      ChecklistPhase(
        title: "Decide",
        steps: [
          ChecklistStep("Four questions", questions),
          ChecklistStep("Send it back", work.sending == nil ? .todo : .active),
        ]
      ),
    ]
  }

  // MARK: - Toasts

  /// The newest toast that is up at `now`.
  public func notice(at now: Duration) -> Notice? {
    var notices: [Notice] = []
    for student in Student.allCases {
      // Where the teacher was when `time` came: a key pressed at that beat saw it already.
      func wasAt(_ page: Page, at time: Duration) -> Bool {
        let choice = choices.last { $0.since < time } ?? choices[0]
        let place = place(of: choice, at: time)
        return place.student == student && place.page == page
      }
      if let asked = requestTime(for: student) {
        let here = asked + hereAfter
        if here <= now, !isReturned(student, at: here), !wasAt(.run, at: here) {
          notices.append(
            Notice(event: .secondTryIsHere, student: student, since: here)
          )
        }
      }
      if let failure = failureTime(student), failure <= now,
        !wasAt(.mark, at: failure)
      {
        notices.append(Notice(event: .notAllSent, student: student, since: failure))
      }
      if let sending = work(student).sending, let returned = returnedTime(student),
        returned <= now
      {
        let without =
          sending.removedAt == nil ? nil : sending.files[failingFile].name
        notices.append(
          Notice(event: .sent(without: without), student: student, since: returned)
        )
      }
    }
    return
      notices
      .filter { now < $0.since + $0.duration }
      .max { $0.since < $1.since }
  }

  private func steps(of step: Duration, in elapsed: Duration) -> Int {
    Int(elapsed.wholeMilliseconds / step.wholeMilliseconds)
  }
}
// swiftlint:enable sorted_enum_cases
