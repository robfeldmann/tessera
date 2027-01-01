// The initializers, then the modifiers, then what they share.
// swiftlint:disable type_contents_order
import TesseraCore

/// Progress through a list of the program's own steps, which may be grouped into phases.
///
/// ```swift
/// Checklist(release.steps) { step in
///   ChecklistItem(step.title).status(step.status)
/// }
/// ```
///
/// Each step leads with the mark of its ``WorkStatus``; one without a status reads as
/// pending. A step that failed or was cancelled says so in words after its title. The person
/// reads a checklist and doesn't tick it: the program sets each status.
///
/// With phases, each has a row with its title and how many of its steps are finished. A phase
/// folds to that row when all its steps are finished, unless a person or the program chose
/// otherwise. `^` and `v` move between the
/// phases, `<-` and `->` close and open one, and `Enter`, `Space` or a click toggle it.
///
/// A checklist without a step draws nothing. ``TesseraCore/View/checklistStyle(_:)`` sets
/// whether it shows as the whole list, as a capsule, or as a reminder of what is still open.
public struct Checklist<PhaseID: Hashable>: View {
  private let phases: [ChecklistControlPhase]
  private let phaseIDs: [PhaseID]
  private var expandedPhases: Binding<Set<PhaseID>>?
  private var noteText: Spans?

  public var body: some View {
    control
  }

  private var control: ChecklistControl {
    var control = ChecklistControl(phases: phases)
    control.note = noteText
    guard let expandedPhases else {
      return control
    }
    let open = expandedPhases.wrappedValue
    for (place, id) in zip(control.phases.indices, phaseIDs) {
      control.phases[place].collapsed = !open.contains(id)
    }
    control.foldsByProgram = true
    if !expandedPhases.isConstant {
      control.onToggle = { [phaseIDs] place, isFolded in
        var open = expandedPhases.wrappedValue
        if isFolded {
          open.remove(phaseIDs[place])
        } else {
          open.insert(phaseIDs[place])
        }
        expandedPhases.wrappedValue = open
      }
    }
    return control
  }

  /// This checklist with the phases of `phases` open and every other one folded.
  ///
  /// A phase a person opens or closes is written to the binding. Without this, the checklist
  /// keeps the folds itself. A constant binding leaves the person no way to fold.
  public func expanded(_ phases: Binding<Set<PhaseID>>) -> Self {
    var copy = self
    copy.expandedPhases = phases
    return copy
  }

  /// This checklist with `note` after the count of open steps, where it shows as a reminder.
  /// A row too narrow for both sets the note below the count.
  public func note(_ note: some SpansConvertible) -> Self {
    var copy = self
    copy.noteText = note.spans
    return copy
  }

  /// A step as the control takes it, known by the text of `id`.
  private static func step(
    _ item: ChecklistItem, id: some Hashable
  ) -> ChecklistControlStep {
    ChecklistControlStep(
      item.title,
      id: TreeRow.text(of: ValueKey(value: id)),
      status: item.status,
      note: item.note
    )
  }
}

extension Checklist where PhaseID == Never {
  /// A checklist of the steps of `data`, told apart by `id`.
  public init<Data: RandomAccessCollection, ID: Hashable>(
    _ data: Data,
    id: KeyPath<Data.Element, ID>,
    content: (Data.Element) -> ChecklistItem
  ) {
    let steps = data.map { Self.step(content($0), id: $0[keyPath: id]) }
    phases = [ChecklistControlPhase("steps", items: steps)]
    phaseIDs = []
  }

  /// A checklist of the steps of `data`.
  public init<Data: RandomAccessCollection>(
    _ data: Data,
    content: (Data.Element) -> ChecklistItem
  ) where Data.Element: Identifiable {
    self.init(data, id: \.id, content: content)
  }
}

extension Checklist {
  /// A checklist of `data`, each a phase told apart by `id` that holds the steps at
  /// `steps`, which `stepID` tells apart.
  public init<
    Data: RandomAccessCollection, Steps: RandomAccessCollection, StepID: Hashable
  >(
    _ data: Data,
    id: KeyPath<Data.Element, PhaseID>,
    steps: KeyPath<Data.Element, Steps>,
    stepID: KeyPath<Steps.Element, StepID>,
    phase: (Data.Element) -> ChecklistPhase,
    step: (Steps.Element) -> ChecklistItem
  ) {
    var phases: [ChecklistControlPhase] = []
    var phaseIDs: [PhaseID] = []
    phases.reserveCapacity(data.count)
    phaseIDs.reserveCapacity(data.count)
    for element in data {
      let value = element[keyPath: id]
      let described = phase(element)
      let key = ValueKey(value: value)
      var made = ChecklistControlPhase(
        TreeRow.text(of: key),
        title: described.title,
        items: element[keyPath: steps].map {
          Self.step(step($0), id: $0[keyPath: stepID])
        }
      )
      made.key = key
      made.collapsed = described.isExpanded.map { !$0 }
      phases.append(made)
      phaseIDs.append(value)
    }
    self.phases = phases
    self.phaseIDs = phaseIDs
  }

  /// A checklist of `data`, each a phase that holds the steps at `steps`.
  public init<Data: RandomAccessCollection, Steps: RandomAccessCollection>(
    _ data: Data,
    steps: KeyPath<Data.Element, Steps>,
    phase: (Data.Element) -> ChecklistPhase,
    step: (Steps.Element) -> ChecklistItem
  )
  where
    Data.Element: Identifiable, PhaseID == Data.Element.ID, Steps.Element: Identifiable
  {
    self.init(data, id: \.id, steps: steps, stepID: \.id, phase: phase, step: step)
  }
}

/// One step of a ``Checklist``.
public struct ChecklistItem {
  let title: Spans
  private(set) var status: WorkStatus?
  private(set) var note: Spans?

  /// A step titled `title`.
  public init(_ title: some SpansConvertible) {
    self.title = title.spans
  }

  /// This step as it stands. `nil` reads as pending.
  public func status(_ status: WorkStatus?) -> Self {
    var copy = self
    copy.status = status
    return copy
  }

  /// This step with `note` on a line under its title.
  public func note(_ note: (any SpansConvertible)?) -> Self {
    var copy = self
    copy.note = note?.spans
    return copy
  }
}

/// The row of one phase of a ``Checklist``.
public struct ChecklistPhase {
  let title: Spans
  // swiftlint:disable:next discouraged_optional_boolean
  private(set) var isExpanded: Bool?

  /// A phase titled `title`.
  public init(_ title: some SpansConvertible) {
    self.title = title.spans
  }

  /// This phase open when it first shows, in a checklist that keeps its folds itself, or
  /// folded when `isExpanded` is `false`. The value counts when the phase first appears and
  /// then stands like a choice a person made there: a phase that starts open stays open when
  /// it finishes. A phase that never says folds when every step of it is finished. A checklist
  /// with ``Checklist/expanded(_:)`` shows what that names.
  public func expanded(_ isExpanded: Bool = true) -> Self {
    var copy = self
    copy.isExpanded = isExpanded
    return copy
  }
}
// swiftlint:enable type_contents_order
