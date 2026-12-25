// MARK: - Counts

/// How many steps are finished, done or dropped, of how many there are.
struct ChecklistCount: Equatable, Sendable {
  var finished: Int
  var total: Int
}

private func isFinished(_ step: ChecklistItem) -> Bool {
  step.status == .done || step.status == .dropped
}

// MARK: - State

/// What a ``Checklist`` keeps between frames: the folds a person chose, the cursor over its
/// phases, and whether the capsule's popover or the reminder is open.
///
/// A phase is named by its place in the program's list, from 0.
package struct ChecklistState: Equatable, Sendable {
  /// A phase as the cursor remembers it: its id, and how many phases before it have the
  /// same one, so that the cursor moves through two phases that share an id.
  private struct PhaseKey: Equatable, Sendable {
    var id: String
    var earlier: Int

    init?(at place: Int, in phases: [ChecklistPhase]) {
      guard phases.indices.contains(place) else {
        return nil
      }
      let id = phases[place].id
      self.id = id
      self.earlier = phases[..<place].count { $0.id == id }
    }

    func place(in phases: [ChecklistPhase]) -> Int? {
      var left = earlier
      for (place, phase) in phases.enumerated() where phase.id == id {
        guard left > 0 else {
          return place
        }
        left -= 1
      }
      return nil
    }
  }

  private var phases: [ChecklistPhase] = []
  private(set) var mode = ChecklistMode.full
  /// The folds a person chose, by phase id. Phases that share an id share one.
  private var folds: [String: Bool] = [:]
  /// `nil` only without phases.
  private var cursor: PhaseKey?
  private(set) var isCapsuleOpen = false
  /// How many keys have acted on the cursor's phase since the popover opened: after each,
  /// the popover brings that phase into sight.
  private(set) var keyMoves = 0
  /// Whether the press now under way is beside the popover. A press inside the popover is
  /// offered to the checklist as one outside itself too, and closes nothing.
  private(set) var isPressedBeside = false
  private(set) var isReminderOpen = false
  /// Whether the checklist had the focus when it was last brought in line.
  var hadFocus = false

  /// Whether the phases have rows of their own to fold and to hold the cursor. A list
  /// without a step draws none, and neither does a single phase without a title.
  var hasPhaseRows: Bool {
    !isPlain && phases.contains { !$0.items.isEmpty }
  }

  var isPlain: Bool {
    phases.count == 1 && phases[0].title == nil
  }

  /// The place of the phase the cursor is on; `nil` without phase rows.
  var cursorPlace: Int? {
    hasPhaseRows ? cursor?.place(in: phases) : nil
  }

  /// The count of all phases together.
  var count: ChecklistCount {
    phases.reduce(into: ChecklistCount(finished: 0, total: 0)) { count, phase in
      count.finished += phase.items.count(where: isFinished)
      count.total += phase.items.count
    }
  }

  /// The step the capsule names: the first active one, else the first pending one. `nil`
  /// reads as `All done`, or as `No steps` when ``count`` has none.
  var currentStep: ChecklistItem? {
    current?.step
  }

  /// The steps a reminder counts and lists: the unfinished ones, in order. A reminder
  /// without any draws nothing.
  var openSteps: [ChecklistItem] {
    phases.flatMap { $0.items.filter { !isFinished($0) } }
  }

  private var hasOpenSteps: Bool {
    phases.contains { !$0.items.allSatisfy(isFinished) }
  }

  private var current: (phase: Int, step: ChecklistItem)? {
    first { $0.status == .active }
      ?? first { $0.status == .pending || $0.status == nil }
      ?? first { $0.status == .blocked }
  }

  package init() {}

  /// The count beside a phase's title; `nil` for a phase without steps.
  func count(ofPhase place: Int) -> ChecklistCount? {
    let steps = phases[place].items
    guard !steps.isEmpty else {
      return nil
    }
    return ChecklistCount(finished: steps.count(where: isFinished), total: steps.count)
  }

  /// Whether a phase shows its row alone: as a person chose, else as its `collapsed` says,
  /// else when it has steps and all are finished.
  func isFolded(_ place: Int) -> Bool {
    let phase = phases[place]
    // Without a row there would be nothing to unfold it with.
    guard !isPlain else {
      return false
    }
    return folds[phase.id] ?? phase.collapsed
      ?? (!phase.items.isEmpty && phase.items.allSatisfy(isFinished))
  }

  /// Brings the state in line with what the program now says of `list`.
  ///
  /// A changed mode closes the capsule. A phase that is gone takes its fold with it, and a
  /// cursor on it goes to the nearest phase left above it, else below.
  mutating func reconcile(with list: Checklist) {
    let newMode = list.mode ?? .full
    if newMode != mode {
      mode = newMode
      isCapsuleOpen = false
    }
    guard list.phases != phases else {
      return
    }
    let old = phases
    phases = list.phases
    if !folds.isEmpty {
      folds = folds.filter { fold in phases.contains { $0.id == fold.key } }
    }
    if let cursor, cursor.place(in: phases) != nil {
      return
    }
    var nearest: PhaseKey?
    if let place = cursor?.place(in: old) {
      let isLeft = { PhaseKey(at: $0, in: old)?.place(in: list.phases) != nil }
      nearest =
        ((0..<place).last(where: isLeft) ?? (place + 1..<old.count).first(where: isLeft))
        .flatMap { PhaseKey(at: $0, in: old) }
    }
    cursor = nearest ?? PhaseKey(at: isCapsuleOpen ? current?.phase ?? 0 : 0, in: phases)
  }

  private func first(
    where isIt: (ChecklistItem) -> Bool
  ) -> (phase: Int, step: ChecklistItem)? {
    for (place, phase) in phases.enumerated() {
      if let step = phase.items.first(where: isIt) {
        return (place, step)
      }
    }
    return nil
  }
}

// MARK: - Events

/// What a checklist tells its program.
enum ChecklistReport: Equatable, Sendable {
  /// The capsule was used. Its item is `hud`.
  case activate
}

/// What a key or the pointer did to a checklist: what it reports, and whether the list took
/// it.
struct ChecklistOutcome: Equatable, Sendable {
  static let passed = Self(reports: [], isHandled: false)

  var reports: [ChecklistReport]
  var isHandled: Bool

  static func handled(_ reports: [ChecklistReport] = []) -> Self {
    Self(reports: reports, isHandled: true)
  }
}

// MARK: - Keys

extension ChecklistState {
  /// Whether the phases take keys: in the full list, or in the capsule's popover.
  private var isListShown: Bool {
    mode == .full || isCapsuleOpen
  }

  /// The answer to a key where there is no phase: the popover keeps every key it names.
  private var noPhase: ChecklistOutcome {
    isCapsuleOpen ? .handled() : .passed
  }

  mutating func down() -> ChecklistOutcome {
    step(1)
  }

  mutating func up() -> ChecklistOutcome {
    step(-1)
  }

  /// Enter or Space.
  mutating func press() -> ChecklistOutcome {
    if mode == .hud, !isCapsuleOpen {
      openCapsule()
      return .handled([.activate])
    }
    if mode == .reminder {
      return setReminder(isOpen: !isReminderOpen)
    }
    guard let place = cursorPlace else {
      return noPhase
    }
    keyMoves += 1
    return setFold(at: place, isFolded: !isFolded(place))
  }

  mutating func right() -> ChecklistOutcome {
    fold(false)
  }

  mutating func left() -> ChecklistOutcome {
    fold(true)
  }

  mutating func escape() -> ChecklistOutcome {
    guard isCapsuleOpen else {
      return .passed
    }
    isCapsuleOpen = false
    return .handled()
  }

  /// Tab leaves the capsule, so it closes the popover and goes on.
  mutating func tab() -> ChecklistOutcome {
    isCapsuleOpen = false
    return .passed
  }

  private mutating func step(_ places: Int) -> ChecklistOutcome {
    guard isListShown else {
      return .passed
    }
    guard let place = cursorPlace, phases.indices.contains(place + places) else {
      return noPhase
    }
    cursor = PhaseKey(at: place + places, in: phases)
    keyMoves += 1
    return .handled()
  }

  private mutating func fold(_ isFolded: Bool) -> ChecklistOutcome {
    if mode == .reminder {
      return setReminder(isOpen: !isFolded)
    }
    guard isListShown else {
      return .passed
    }
    guard let place = cursorPlace else {
      return noPhase
    }
    keyMoves += 1
    return setFold(at: place, isFolded: isFolded)
  }

  /// Remembers a choice only where it changes what shows, so the rule goes on deciding for
  /// a phase that a person left as it was.
  private mutating func setFold(at place: Int, isFolded: Bool) -> ChecklistOutcome {
    if self.isFolded(place) != isFolded { folds[phases[place].id] = isFolded }
    return .handled()
  }

  private mutating func setReminder(isOpen: Bool) -> ChecklistOutcome {
    guard hasOpenSteps else {
      return .passed
    }
    isReminderOpen = isOpen
    return .handled()
  }

  private mutating func openCapsule() {
    isCapsuleOpen = true
    keyMoves = 0
    cursor = PhaseKey(at: current?.phase ?? 0, in: phases)
  }
}

// MARK: - Mouse

extension ChecklistState {
  /// A click on the row of a phase, finished or not.
  mutating func click(phase place: Int) -> ChecklistOutcome {
    guard isListShown, hasPhaseRows, phases.indices.contains(place) else {
      return .passed
    }
    cursor = PhaseKey(at: place, in: phases)
    return setFold(at: place, isFolded: !isFolded(place))
  }

  mutating func clickCapsule() -> ChecklistOutcome {
    guard mode == .hud else {
      return .passed
    }
    if isCapsuleOpen {
      isCapsuleOpen = false
    } else {
      openCapsule()
    }
    return .handled([.activate])
  }

  /// A click outside both the capsule and its popover.
  mutating func clickOutside() -> ChecklistOutcome {
    isPressedBeside = false
    return escape()
  }

  /// The popover's layer tells of a press beside it, ahead of the press itself.
  mutating func pressBeside() -> ChecklistOutcome {
    isPressedBeside = true
    return .handled()
  }

  /// A press on the checklist's own rows takes the focus; what it asks for waits for the
  /// release.
  mutating func pressOnIt() -> ChecklistOutcome {
    isPressedBeside = false
    return .handled()
  }

  /// A click on the row of the reminder.
  mutating func clickReminder() -> ChecklistOutcome {
    guard mode == .reminder else {
      return .passed
    }
    return setReminder(isOpen: !isReminderOpen)
  }
}
