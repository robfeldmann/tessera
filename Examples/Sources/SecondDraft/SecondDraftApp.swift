@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

/// The desk of a teacher who marks a class's programs while the lab is still running.
///
/// The desk opens on Noor Lindqvist's report. `[` and `]` turn to the run, the program, the
/// data and, after a second run, the changes. Escape goes back to the report. `a` asks for a
/// second try, `r` runs it, `n` goes to the next person, F10 opens the menus and `?` lists
/// every key.
///
/// Under 91 columns the pile is a screen of its own, one step back from the report, and the
/// parts of the run stand one under the other.
///
/// ``Desk`` holds what the teacher did and when, and answers what shows at a time. This type
/// holds what belongs to the screen alone: its size, the focus, the open menu and sheet, and
/// the places of the pages.
@MainActor
public final class SecondDraftApp: @MainActor Application {
  /// The views that the app gives the focus to.
  enum Focus: Hashable {
    case checklist
    case data(Student)
    case field
    case file(SentFile)
    case given
    case letter
    case page
    case pile
    case questions
    case report(Student)
    case trace
  }

  /// What opens over the page.
  enum Sheet {
    case brief
    case keys
    case messages
  }

  /// A page of a person, which keeps its place while another shows.
  struct PageOf: Hashable {
    let student: Student
    let page: Page
  }

  /// What was written for a person and neither saved nor sent.
  struct Unsent {
    var notes: Int
    var hasMessage: Bool
  }

  /// What a scroll view reports back.
  struct Extent: Equatable {
    var maximumOffset = 0
    var offset = 0
    var rows = 0
  }

  /// The narrowest screen with the pile beside the pages: 25 columns for the pile and its
  /// rule, and 66 in which a report keeps its notes beside the text.
  static let wideColumns = 91

  var desk = Desk()
  private(set) var columns = 100
  private(set) var rows = 30
  public private(set) var isFinished = false

  var focus: Focus? {
    didSet {
      if let focus, focus != .field {
        focusBeforeField = focus
      }
    }
  }
  /// The view that gets the focus back when the message field closes: the last one that had
  /// it on this page.
  private var focusBeforeField: Focus?
  /// The people whose Data page was opened, which stays mounted with its open rows and its
  /// cursor.
  private(set) var dataPages: [Student] = []
  /// The people whose report was open, which stays mounted with a note that is being written.
  private(set) var openedReports: Set<Student> = []
  /// The notes on each report that are written and not saved, the open one last.
  var unsavedNotes: [Student: [DocUnsavedNote]] = [:]
  /// Whether the message field stands under the run, or under the narrow report.
  private(set) var isWriting = false
  /// The menu that is open, by its id.
  var openMenu: String?
  var sheet: Sheet?
  /// The question of Mark and return that is unfolded, counted from zero.
  var question = 0
  var changesExtent = Extent()
  var reportExtents: [Student: Extent] = [:]
  /// The rows at which pages were left.
  var places: [PageOf: Int] = [:]

  public var body: some View {
    // The minutes of the lab's clock. A key press has no time of its own: what it starts
    // counts from the last beat, so while a press can start something they come closer.
    TimelineView(.every(canStart ? .milliseconds(100) : .seconds(60))) { _ in
      // Every beat evaluates the whole screen, so none is faster than what it shows: a
      // sending moves every 60 ms, and an answer and a run no faster than every 200 ms.
      TimelineView(self.beats(.milliseconds(100), through: self.desk.busyUntil)) { _ in
        TimelineView(self.beats(.milliseconds(60), through: self.desk.sendingUntil)) {
          self.screen(at: $0.now)
        }
      }
    }
  }

  /// Whether a press can start something that takes time: a request, a run or a sending.
  private var canStart: Bool { focus == .field || desk.waitsForPress }

  var isWide: Bool { columns >= Self.wideColumns }

  public init() {}

  /// Beats that go on to the first one at or after `end`, which need not fall on a beat, or
  /// none when `end` is zero.
  private func beats(_ interval: Duration, through end: Duration) -> TickRequirement {
    let length = interval.wholeMilliseconds
    let count = (end.wholeMilliseconds + length - 1) / length
    return count == 0 ? .none : .every(interval, until: interval * Int(count))
  }

  public func apply(_ event: InputEvent) {
    guard case .resize(let size) = event else {
      return
    }
    let wasWide = isWide
    columns = size.columns
    rows = size.rows
    if wasWide, !isWide {
      becomeNarrow()
    }
  }

  /// Shows, on the narrow screen, the part of the wide one that has the focus, so that
  /// writing goes on in it.
  private func becomeNarrow() {
    guard let place = desk.choices.last?.place else {
      return
    }
    var part = place.part
    switch focus {
    case .field:
      isWriting = sheet == nil
      showReportForPile(place)
    case .report:
      showReportForPile(place)
    case .file: part = .goesBack
    case .letter: part = .letter
    case .questions: part = .questions
    case .given, .trace:
      // The narrow run stays at its row, and the focus goes to a view in sight there.
      focus = nil
    case .checklist, .data, .page, .pile, nil: break
    }
    if place.page == .mark, let student = place.student, desk.canEdit(student),
      !desk.isConfirming
    {
      desk.narrow(to: .mark, part: part)
    }
  }

  /// The wide screen has the report beside the pile. The narrow one shows either.
  private func showReportForPile(_ place: Place) {
    if place.page == .pile {
      desk.narrow(to: .report, part: place.part)
    }
  }

  func quit() {
    isFinished = true
  }

  // MARK: - Writing to the student

  /// Whether the person who shows can be written to from here.
  func canWrite(at now: Duration) -> Bool {
    let place = desk.place(at: now)
    guard let student = place.student, desk.canEdit(student) else {
      return false
    }
    return place.page == .report || place.page == .run
  }

  /// Puts the caret in the message field, in the strip of the run or under the report.
  func write() {
    isWriting = true
    focus = .field
  }

  /// `a`: the drafted request in the field, unless something is written there.
  func ask(at now: Duration) {
    desk.fillDraft(at: now)
    write()
  }

  /// `w`: the field, or all the messages where the page has no room for it.
  func openMessages() {
    if isWide {
      write()
    } else {
      sheet = .messages
    }
  }

  /// Leaves the field and keeps the draft.
  func endWriting() {
    isWriting = false
    focus = focusBeforeField
  }

  func send(at now: Duration) {
    desk.sendDraft(at: now)
    if sheet != .messages {
      endWriting()
    }
  }

  // MARK: - Moving

  /// Leaves whatever the page that shows had open.
  private func leavePage(at now: Duration) {
    let place = desk.place(at: now)
    if let student = place.student, showsReport(place) {
      openedReports.insert(student)
    }
    isWriting = false
    focusBeforeField = focus == .field ? nil : focus
    changesExtent = Extent()
  }

  func open(_ page: Page, at now: Duration) {
    leavePage(at: now)
    desk.open(page, at: now)
    if page == .pile {
      focus = .pile
    } else if page == .data, let student = desk.place(at: now).student,
      !dataPages.contains(student)
    {
      dataPages.append(student)
    }
  }

  /// `r`: runs the second try. The narrow page then starts at what it prints.
  func runSecondTry(at now: Duration) {
    desk.runSecondTry(at: now)
    desk.scrollRun(to: 0, at: now)
  }

  /// `m`: Mark and return, on the first question without an answer, or once the work is on
  /// its way on the letter. On that page it goes back to the questions.
  func openMark(at now: Duration) {
    let place = desk.place(at: now)
    guard let student = place.student else {
      return
    }
    if place.page != .mark {
      leavePage(at: now)
      question =
        desk.firstUnanswered(for: student) ?? Content.questions(for: student).count - 1
      desk.openMark(at: now)
    } else if place.part != .questions {
      desk.openPart(.questions, at: now)
    }
    focus = desk.canEdit(student) ? .questions : .letter
  }

  /// A tab of the narrow Mark and return.
  func openPart(_ part: MarkPart, at now: Duration) {
    desk.openPart(part, at: now)
    focus =
      switch part {
      case .questions: .questions
      case .goesBack: .file(.report)
      case .letter: .letter
      }
  }

  /// Enter with all four questions answered. The confirm takes the keys until it is answered.
  func askToSend(at now: Duration) {
    desk.askToSend(at: now)
  }

  /// Goes back to the questions, or to what was written and would not have been sent: the
  /// note opens with its text, or the message field has its draft.
  func cancelSend(at now: Duration) {
    desk.cancelSend(at: now)
    focus = .questions
    guard let student = desk.place(at: now).student, let unsent = unsent(for: student)
    else {
      return
    }
    open(.report, at: now)
    // The message field gives the focus back to the report.
    focus = .report(student)
    if unsent.notes > 0, let notes = unsavedNotes[student] {
      unsavedNotes[student] = notes.enumerated().map { index, note in
        var note = note
        note.isOpen = index == notes.count - 1
        return note
      }
    } else {
      openMessages()
    }
  }

  /// What the teacher wrote for `student` that a sending would leave behind, or `nil`.
  func unsent(for student: Student) -> Unsent? {
    let unsent = Unsent(
      notes: unsavedNotes[student]?.count ?? 0,
      hasMessage: desk.draft(for: student).contains { !$0.isWhitespace })
    return unsent.notes > 0 || unsent.hasMessage ? unsent : nil
  }

  func sendBack(at now: Duration) {
    desk.send(at: now)
    focus = .letter
  }

  func back(at now: Duration) {
    leavePage(at: now)
    desk.back(at: now)
  }

  func next(at now: Duration) {
    leavePage(at: now)
    desk.next(at: now)
  }

  func choose(_ row: PileRow, at now: Duration) {
    guard desk.place(at: now).row != row else {
      return
    }
    leavePage(at: now)
    desk.choose(row, at: now)
  }

  /// Enter on a row of the pile.
  func activate(_ row: PileRow, at now: Duration) {
    if row == .returned {
      desk.toggleReturned()
    } else if !isWide {
      choose(row, at: now)
      open(.report, at: now)
    }
  }

  /// Enter on a frame of the trace: the program with the line of the frame in view.
  func showFrame(_ frame: Int, at now: Duration) {
    leavePage(at: now)
    desk.chooseFrame(frame, at: now)
    desk.showFrame(at: now)
    let place = desk.place(at: now)
    if let student = place.student, let line = place.line {
      // The line stands in the middle of the page.
      places[PageOf(student: student, page: .program)] = max(line - pageRows / 2, 1)
    }
  }

  /// Moves the changes on the run, or the report, by `pages` pages less one row.
  func page(_ pages: Int, at now: Duration) {
    let place = desk.place(at: now)
    let extent = place.page == .run ? changesExtent : reportExtent(place)
    let row = min(
      max(extent.offset + pages * max(extent.rows - 1, 1), 0), extent.maximumOffset)
    if place.page == .run {
      desk.scrollChanges(to: row, at: now)
    } else if let student = place.student {
      places[PageOf(student: student, page: place.page)] = row
    }
  }

  /// Whether a report is on the page, which on the wide screen it is beside the pile too.
  func showsReport(_ place: Place) -> Bool {
    place.page == .report || (isWide && place.page == .pile)
  }

  /// How the report that shows stands in its place.
  func reportExtent(_ place: Place) -> Extent {
    place.student.flatMap { reportExtents[$0] } ?? Extent()
  }

  /// The row at which `page` of `student` stands.
  func rowBinding(_ student: Student, _ page: Page) -> Binding<TerminalPosition> {
    let key = PageOf(student: student, page: page)
    return Binding(
      get: { TerminalPosition(column: 0, row: self.places[key] ?? 0) },
      set: { self.places[key] = $0.row })
  }

  func focused(_ view: some View, _ name: Focus) -> some View {
    view.focused(Binding(get: { self.focus }, set: { self.focus = $0 }), equals: name)
  }
}
