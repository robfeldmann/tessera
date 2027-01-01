import Tessera
import TesseraHarness
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// `settings`: the settings of one service, a form a person fills in and saves.
///
/// The head names the service, says whether anything is unsaved or wrong, and holds the
/// menu and Save; the fields scroll under it, and the dock lists the keys. Tab and shift-Tab
/// go from field to field, and the page scrolls to the one that has focus.
///
/// Letters belong to the fields, so each key of the page is a chord: `ctrl-s` saves,
/// `ctrl-p` chooses the branch, `ctrl-l` clears the freeze, `ctrl-t` rotates the token,
/// `ctrl-o` opens the menu and `ctrl-shift-z`, or `ctrl-_`, undoes what the toast reports
/// once the text field with focus has no edit of its own to take back. Escape closes what is
/// open over the page, and on the page it leaves, after a question when there are unsaved
/// changes.
///
/// Nothing is marked wrong until a save fails. Then each field that failed says why, focus
/// goes to the first of them, and the messages follow the typing until none is left. A
/// change that is typed back is no change.
///
/// The token is rotated at once, and not on the next save, so it takes the six digits of a
/// code, which the card gives away.
@MainActor
final class SettingsDemo: @MainActor Demo {
  /// What is open over the page.
  enum Sheet {
    case branches
    case leaving
    case rotating
  }

  /// What has focus in the form.
  enum Focus: Hashable {
    case field(SettingsField)
    /// The field a failed save sends focus to. It is a name of its own, so a save that
    /// fails for the field that has focus still changes the focus and scrolls to the field.
    case problem(SettingsField)
  }

  /// What the toast reports, with what its Undo needs.
  enum Notice {
    /// The edits that were thrown away.
    case discarded(ServiceSettings)
    case rotated
    /// The settings that were saved before.
    case saved(ServiceSettings)
  }

  static let name = "settings"
  static let summary = "A form to fill in and save"
  static let views = ["Field", "Input", "Picker", "SearchPanel"]
  static let sources = [
    "DemoSupport/SettingsData.swift",
    "DemoSupport/SettingsDemo.swift",
    "DemoSupport/SettingsPage.swift",
    "DemoSupport/StatusPageContent.swift",
  ]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [
    .desktop, .custom(TerminalSize(columns: 40, rows: 30)),
  ]
  static let fixtures: [DemoFixture<SettingsDemo>] = []

  private(set) var saved = ServiceSettings()
  private(set) var draft = ServiceSettings()
  private(set) var sheet: Sheet?
  private(set) var notice: Notice? {
    didSet { showNotice() }
  }
  let toasts = Toasts()
  private(set) var rotations = 0
  var drawing = KindLooksDrawing.terminal
  /// The row the list of branches is on.
  var branchCursor = ""
  private(set) var isCodeWrong = false
  var scrollRow = 0
  /// The part of the form that has focus.
  var focus: Focus?
  /// The code typed to rotate the token.
  var code = "" {
    didSet { isCodeWrong = false }
  }

  /// Whether the fields say what is wrong with them, from a failed save until none is.
  private var showsProblems = false
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool {
    quitRequested
  }

  /// Whether the head takes two rows and a press may land a row beside its button, as on a
  /// phone.
  var isCompact: Bool {
    size.columns < 80
  }

  var changes: [SettingsField] {
    draft.changes(from: saved)
  }

  /// The problems the page shows.
  var problems: [SettingsField: String] {
    showsProblems ? draft.problems : [:]
  }

  var canUndo: Bool {
    switch notice {
    case .discarded, .saved: true
    case .rotated, nil: false
    }
  }

  init() {}

  func apply(_ event: InputEvent) {
    if case .resize(let size) = event {
      self.size = size
    }
  }

  /// A field's value as the draft has it, whose every change is an edit.
  func binding<Value>(_ value: WritableKeyPath<ServiceSettings, Value>) -> Binding<Value>
  {
    Binding(get: { self.draft[keyPath: value] }, set: { self.set(value, to: $0) })
  }

  /// Edits the draft. What the toast reports is over once something else has changed.
  func set<Value>(_ value: WritableKeyPath<ServiceSettings, Value>, to new: Value) {
    let old = draft
    draft[keyPath: value] = new
    if draft != old {
      notice = nil
    }
    if draft.problems.isEmpty {
      showsProblems = false
    }
  }

  /// Steps the retries within their limits, from the saved count when what is typed is no
  /// number.
  func stepRetries(by step: Int) {
    let limits = 0...ServiceSettings.retryLimit
    let count = Int(draft.retries) ?? Int(saved.retries) ?? limits.lowerBound
    // Clamped before the step too, as a typed number may be the largest there is.
    let next = min(max(count, limits.lowerBound), limits.upperBound) + step
    set(\.retries, to: String(min(max(next, limits.lowerBound), limits.upperBound)))
  }

  /// Saves the draft, or shows what keeps it from being saved. Answers whether it is saved.
  @discardableResult
  func save() -> Bool {
    sheet = nil
    let problems = draft.problems
    if let first = SettingsField.pageOrder.first(where: { problems[$0] != nil }) {
      showsProblems = true
      focus = .problem(first)
      return false
    }
    if draft != saved {
      notice = .saved(saved)
      saved = draft
    }
    return true
  }

  /// Takes back what the toast reports. The edits of a save stay in the form, unsaved.
  func undo() {
    switch notice {
    case .discarded(let edits): draft = edits
    case .saved(let before): saved = before
    case .rotated, nil: return
    }
    notice = nil
  }

  /// Shows what ``notice`` reports as the one toast of the page, or closes that.
  private func showNotice() {
    let id: Toasts.ID = "notice"
    let undo = { [weak self] in
      Button("Undo") { self?.undo() }
        .keyboardShortcut("ctrl", "shift", "z")
    }
    switch notice {
    case .discarded:
      toasts.show("Changes discarded", tone: .info, id: id, action: undo)
    case .rotated:
      toasts.show("Token rotated", id: id)
    case .saved:
      toasts.show("Settings saved", id: id, action: undo)
    case nil:
      toasts.close(id)
    }
  }

  func discard() {
    notice = .discarded(draft)
    draft = saved
    showsProblems = false
  }

  func chooseBranch() {
    branchCursor = draft.branch
    sheet = .branches
  }

  func useBranch(_ branch: String) {
    set(\.branch, to: branch)
    sheet = nil
  }

  func askForCode() {
    code = ""
    sheet = .rotating
  }

  func rotateToken() {
    guard code == SettingsChoices.rotationCode else {
      code = ""
      isCodeWrong = true
      return
    }
    rotations += 1
    let token = "tk_live_rotated_\(rotations)"
    set(\.token, to: token)
    saved.token = token
    sheet = nil
    notice = .rotated
  }

  func leave() {
    if changes.isEmpty {
      quitRequested = true
    } else {
      sheet = .leaving
    }
  }

  func saveAndLeave() {
    quitRequested = save()
  }

  func discardAndLeave() {
    quitRequested = true
  }

  func closeSheet() {
    sheet = nil
  }
}
