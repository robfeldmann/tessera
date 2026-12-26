// The times of the second try and its run, from the key that caused them.
private let answerAfter = Duration.seconds(4)
private let uploadAfter = Duration.seconds(6)
private let uploadStep = Duration.milliseconds(200)
private let hereAfter = Duration.seconds(10)
private let lineEvery = Duration.milliseconds(300)
private let printedAfter = Duration.milliseconds(2_100)

extension Desk {
  // MARK: - Time

  /// The time at which the answers, the uploads and the runs under way are over, and zero
  /// when there was none.
  var busyUntil: Duration {
    var end = Duration.zero
    for student in Student.allCases {
      if let asked = requestTime(for: student) {
        end = max(end, asked + hereAfter)
      }
      if let ran = work(student).ranAt {
        end = max(end, ran + printedAfter)
      }
    }
    return end
  }

  /// The time at which the last sending is over or waits for the teacher, and zero when
  /// nothing was sent.
  var sendingUntil: Duration {
    var end = Duration.zero
    for student in Student.allCases {
      if let sending = work(student).sending {
        end = max(end, arrivalTime(student) ?? queueEnd(sending))
      }
    }
    return end
  }

  /// Whether something waits for the press that starts it: a second try to be run, the
  /// question before a sending, or a file that did not go.
  var waitsForPress: Bool {
    isConfirming
      || Student.allCases.contains { student in
        let work = work(student)
        guard let sending = work.sending else {
          return requestTime(for: student) != nil && work.ranAt == nil
        }
        return failureTime(student) != nil && sending.retriedAt == nil
          && sending.removedAt == nil
      }
  }

  // MARK: - Where the teacher is

  /// What shows at `now`: the place last chosen, unless a sending that ended since has
  /// moved it on.
  func place(at now: Duration) -> Place {
    place(of: choices.last { $0.since <= now } ?? choices[0], at: now)
  }

  private func place(of choice: Choice, at now: Duration) -> Place {
    var place = choice.place
    guard let student = place.student else {
      return place
    }
    if let returned = arrivalTime(student), returned <= now {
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
  func nextStudent(after row: PileRow, at now: Duration) -> Student? {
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
  func pages(for student: Student, at now: Duration) -> [Page] {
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
  func toMark(at now: Duration) -> [Student] {
    Student.allCases.filter { !isReturned($0, at: now) }
  }

  /// Those returned before the demo, then those sent back since, in the order the work
  /// reached them.
  func returned(at now: Duration) -> [Student] {
    Student.allCases.filter { $0.earlierGrade != nil }
      + Student.allCases
      .filter { $0.earlierGrade == nil && isReturned($0, at: now) }
      .sorted { (arrivalTime($0) ?? .zero) < (arrivalTime($1) ?? .zero) }
  }

  /// The rows of the List, without the line about those not in.
  func pileRows(at now: Duration) -> [PileRow] {
    var rows = toMark(at: now).map(PileRow.student)
    rows.append(.returned)
    if showsReturned {
      rows += returned(at: now).map(PileRow.student)
    }
    return rows
  }

  /// When the work went back, before the demo or during it, and `nil` while it has not.
  /// The header of a returned person has this time.
  func returnedTime(for student: Student, at now: Duration) -> Duration? {
    if student.earlierGrade != nil {
      return student.firstRunTime
    }
    return arrivalTime(student).flatMap { $0 <= now ? $0 : nil }
  }

  /// Whether the work had gone back by `now`.
  func isReturned(_ student: Student, at now: Duration) -> Bool {
    returnedTime(for: student, at: now) != nil
  }

  /// The mark the work went back with, or goes with once all four answers are given.
  func grade(for student: Student) -> Grade? {
    student.earlierGrade
      ?? work(student).answers[3].first.map { Grade.allCases[$0] }
  }

  /// The mark beside a person's name at `now`.
  func status(for student: Student, at now: Duration) -> Status {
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
  func pileWords(for student: Student, at now: Duration) -> String {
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
  /// this, and Run has the trace while it has not.
  func runReachedEnd(for student: Student, at now: Duration) -> Bool {
    student == .noor ? secondRunIsOver(at: now) : !student.firstRunStopped
  }

  /// When the newest run that is over was.
  func runTime(for student: Student, at now: Duration) -> Duration {
    if student == .noor, secondRunIsOver(at: now), let ran = work(student).ranAt {
      return ran
    }
    return student.firstRunTime
  }

  /// When the second try was asked for, during the demo.
  func requestTime(for student: Student) -> Duration? {
    student == .noor ? work(student).sent.first?.time : nil
  }

  /// When the second try's file arrived.
  func secondTryTime(for student: Student, at now: Duration) -> Duration? {
    guard let asked = requestTime(for: student), now >= asked + hereAfter else {
      return nil
    }
    return asked + hereAfter
  }

  private func secondRunIsOver(at now: Duration) -> Bool {
    work(.noor).ranAt.map { now >= $0 + printedAfter } ?? false
  }

  /// Whether `a` is on: on Noor's Run page, until the second try is asked for.
  func canAsk(_ student: Student, at now: Duration) -> Bool {
    student == .noor && isOnRun(student, at: now) && work(student).sent.isEmpty
  }

  /// Whether `r` runs the second try: on its Run page, once, when the file is here.
  func canRun(_ student: Student, at now: Duration) -> Bool {
    isOnRun(student, at: now) && secondTryTime(for: student, at: now) != nil
      && work(student).ranAt == nil
  }

  private func isOnRun(_ student: Student, at now: Duration) -> Bool {
    let place = place(at: now)
    return place.student == student && place.page == .run
  }

  /// `nil` for a person returned.
  func strip(for student: Student, at now: Duration) -> Strip? {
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
  func printed(for student: Student, at now: Duration) -> Printed {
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
  func picture(for student: Student, at now: Duration) -> Picture {
    runReachedEnd(for: student, at: now) ? .skerryPoint : .unfinished
  }

  /// The frame the trace has chosen, counted from the newest.
  func frame(for student: Student) -> Int {
    work(student).frame
  }

  /// The `draw.py` that Program shows: with a line from a frame the one that stopped, and
  /// otherwise the newest that is here.
  func program(for student: Student, at now: Duration) -> String {
    place(at: now).line == nil && secondTryTime(for: student, at: now) != nil
      ? Content.secondTry : Content.firstTry
  }

  /// How far the changes are scrolled, in rows.
  func changesOffset(for student: Student) -> Int {
    work(student).changesOffset
  }

  /// How far the narrow Run is scrolled.
  func runOffset(for student: Student, at now: Duration) -> Int {
    runReachedEnd(for: student, at: now)
      ? work(student).endedRunOffset : work(student).stoppedRunOffset
  }

  // MARK: - Notes and messages

  /// The notes on a person's report, in the order they were made.
  func notes(for student: Student) -> [Note] {
    work(student).notes
  }

  /// What stands in the message field.
  func draft(for student: Student) -> String {
    work(student).draft
  }

  /// Every message with a person, the newest last.
  func messages(with student: Student, at now: Duration) -> [DeskMessage] {
    var messages = work(student).sent
    if student == .noor {
      messages.insert(
        DeskMessage(
          sender: .student, time: LabClock.time(15, 12), text: Content.question),
        at: 0
      )
      if let asked = requestTime(for: student), now >= asked + answerAfter {
        let reply = DeskMessage(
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
  func canEdit(_ student: Student) -> Bool {
    student.earlierGrade == nil && work(student).sending == nil
  }

  /// The ticked choices of each of the four questions.
  func answers(for student: Student) -> [[Int]] {
    work(student).answers.map { $0.sorted() }
  }

  /// How many of the four questions have an answer.
  func answered(for student: Student) -> Int {
    work(student).answers.count { !$0.isEmpty }
  }

  /// The question the focus goes to, counted from zero.
  func firstUnanswered(for student: Student) -> Int? {
    work(student).answers.firstIndex { $0.isEmpty }
  }

  /// Whether a file's toggle can be ticked.
  func isEnabled(
    _ file: SentFile,
    for student: Student,
    at now: Duration
  ) -> Bool {
    let time = filesTime(of: student, at: now)
    return switch file {
    case .report, .output: true
    case .picture: runReachedEnd(for: student, at: time)
    case .changes: student == .noor && secondRunIsOver(at: time)
    }
  }

  /// Whether a file goes back with the letter.
  func isTicked(
    _ file: SentFile,
    for student: Student,
    at now: Duration
  ) -> Bool {
    isEnabled(file, for: student, at: now)
      && work(student).ticks[file] ?? (file != .changes)
  }

  /// The files that go back, in the order they are sent.
  func tickedFiles(for student: Student, at now: Duration) -> [SentFile] {
    SentFile.allCases.filter { isTicked($0, for: student, at: now) }
  }

  /// The words of a file's toggle.
  func label(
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
  func name(of file: SentFile, for student: Student, at now: Duration) -> String {
    switch file {
    case .report: "report.md"
    case .output: "run-\(newestRun(of: student, at: now)).txt"
    case .picture: Picture.skerryPoint.name
    case .changes: "changes.diff"
    }
  }

  private func newestRun(of student: Student, at now: Duration) -> Int {
    student == .noor && secondRunIsOver(at: filesTime(of: student, at: now)) ? 2 : 1
  }

  /// The time the files are read at: that of the send once there is one, since what was
  /// sent stays as it was.
  private func filesTime(of student: Student, at now: Duration) -> Duration {
    work(student).sending?.since ?? now
  }

  /// The letter as it stands, which is the draft until the teacher types in it.
  func letter(for student: Student, at now: Duration) -> String {
    if let letter = work(student).letter {
      return letter
    }
    return student == .noor && secondRunIsOver(at: now)
      ? Content.letter : "Dear \(student.firstName),"
  }

  /// What the confirm asks: the mark, how many files, and whose work it is. The narrow one
  /// leaves out the letter.
  func confirmQuestion(
    for student: Student,
    isNarrow: Bool,
    at now: Duration
  ) -> String {
    let count = tickedFiles(for: student, at: now).count
    let files =
      switch count {
      case 0: "no files"
      case 1: "1 file"
      default: "\(count) files"
      }
    let mark = grade(for: student)?.words ?? ""
    return isNarrow
      ? "Send \(mark) and \(files) to \(student.firstName)?"
      : "Send \(mark), \(files) and the letter to \(student.firstName)?"
  }

  // MARK: - The checklist

  /// The three phases under the pile; none for a person returned.
  func checklist(for student: Student, at now: Duration) -> [DeskPhase] {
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
      DeskPhase(
        title: "Read",
        steps: [
          ChecklistStep("Report", work.hasRead ? .done : .active),
          ChecklistStep("Margin note", work.notes.isEmpty ? .todo : .done),
        ]
      ),
      DeskPhase(title: "Run", steps: run),
      DeskPhase(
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
  func notice(at now: Duration) -> Notice? {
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
      if let sending = work(student).sending, let returned = arrivalTime(student),
        returned <= now
      {
        notices.append(
          Notice(
            event: .sent(without: nameLeftOut(of: sending)),
            student: student,
            since: returned
          )
        )
      }
    }
    // A toast takes the place of the one before it, which does not come back.
    guard let newest = notices.max(by: { $0.since < $1.since }),
      now < newest.since + newest.duration
    else {
      return nil
    }
    // On the Run page the file and its button say the same, and the toast would stand over
    // them.
    let hasSeenIt =
      newest.event == .secondTryIsHere
      && choices.contains {
        $0.since >= newest.since && $0.since <= now && $0.place.page == .run
          && $0.place.student == newest.student
      }
    return hasSeenIt ? nil : newest
  }

  func steps(of step: Duration, in elapsed: Duration) -> Int {
    Int(elapsed.wholeMilliseconds / step.wholeMilliseconds)
  }
}
