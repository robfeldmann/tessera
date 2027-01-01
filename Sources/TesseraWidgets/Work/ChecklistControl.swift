@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// Progress through a to-do list grouped into phases (`checklist`). It can show everything,
/// or shrink to a small label that pops up what remains, or to a foldable "still open"
/// group. It takes no children.
///
/// A step has its mark: `✔` done, `◐` running, `⚠` waiting for an answer, `✘` failed,
/// `○` pending and `⊘` cancelled, the text of a done or cancelled one struck through, a
/// failed one followed by the word `failed` and a cancelled one by `cancelled`.
///
/// The phases take the focus and fold with `Enter`, `Space`, `←` and `→` or a click; `↑`
/// and `↓` move between them. A ``ChecklistMode/hud`` capsule shows the list in a popover
/// above it, which `Esc`, `Tab` or a press elsewhere closes. A popover with more rows than
/// fit scrolls with the wheel and the page keys, and there `↑` and `↓` also scroll, so
/// that every step can be read. A ``ChecklistMode/reminder`` row discloses the open
/// steps. `h`, `j`, `k` and `l` act as `←`, `↓`, `↑` and `→` wherever those do.
@_spi(Kinds) public struct ChecklistControl: KindView, StyledView {
  package static var role: String { "checklist" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("phases", \.phases),
      KindProp("mode", \.mode),
      KindProp("note", \.note),
    ]
  }

  /// The phases, in order.
  public var phases: [ChecklistControlPhase] = []

  /// How the checklist presents itself.
  public var mode: ChecklistMode?

  /// Text after the count of a reminder.
  public var note: Spans?

  private var onActivate: ((String) -> Void)?
  /// Whether the folds are the ones the phases say, so that the checklist keeps none.
  package var foldsByProgram = false
  /// Told the place of a phase a person asked to fold or unfold, where the folds are the
  /// program's. Without it they stay as they are.
  package var onToggle: ((_ place: Int, _ isFolded: Bool) -> Void)?

  package var viewState = ChecklistState()
  package var laidOut: LaidOutGeometry?
  /// The words of the environment the view sits in.
  var wording = Wording()

  public var body: some View {
    EnvironmentReader { environment in
      let state = settled
      ChecklistLeaf(phases: phases, note: note, state: state)
        .layer(
          isOpen: state.isCapsuleOpen && environment.isEnabled, policy: .companion,
          placement: .besideOwner(.above, alignment: .trailing),
          // A press beside the popover is told first, and then offered to the checklist.
          closeEvent: { reason in
            reason == .outsidePress
              ? ChecklistEvent.beside.described : ChecklistEvent.close.described
          },
          content: { ChecklistPopover(phases: phases, state: state, wording: wording) })
    }
  }

  /// A checklist of `phases` in `mode`.
  public init(mode: ChecklistMode? = nil, phases: [ChecklistControlPhase] = []) {
    self.mode = mode
    self.phases = phases
  }

  /// This checklist with `note` after the count of a reminder.
  public func note(_ note: some SpansConvertible) -> Self {
    setting(\.note, note.spans)
  }

  /// This checklist calling `action` when a reader opens or closes the popover of the
  /// ``ChecklistMode/hud`` capsule, with the item `hud`. Folding a phase reports nothing.
  public func onActivate(_ action: @escaping (_ item: String) -> Void) -> Self {
    setting(\.onActivate, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    // Only the capsule activates, and `hud` is its one item.
    guard let onActivate, mode == .hud, event.name == "activate",
      event.value == .string("hud")
    else {
      return .ignored
    }
    onActivate("hud")
    return .handled
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
    mode = mode ?? environment.checklistStyle.mode
  }
}

// MARK: - State and input

extension ChecklistControl: InteractiveKind, SizeAwareView {
  /// The state brought in line with the list as it is now.
  private var settled: ChecklistState {
    var state = viewState
    state.reconcile(with: self)
    return state
  }

  package var takesFocus: Bool {
    let state = settled
    return switch state.mode {
    case .full: state.hasPhaseRows
    case .hud: state.count.total > 0
    case .reminder: !state.openSteps.isEmpty
    }
  }

  package var pointerEvents: PointerInterest {
    guard takesFocus else {
      return []
    }
    return settled.isCapsuleOpen ? [.presses, .outsidePresses] : [.presses]
  }

  package var stateDescription: [String: DescriptionValue] {
    let state = settled
    var description: [String: DescriptionValue] = [
      "folded": .list(
        phases.indices.filter(state.isFolded).map { .string(phases[$0].id) })
    ]
    if let place = state.cursorPlace {
      description["cursor"] = .string(phases[place].id)
    }
    switch state.mode {
    case .full: break
    case .hud: description["open"] = .bool(state.isCapsuleOpen)
    case .reminder: description["open"] = .bool(state.isReminderOpen)
    }
    return description
  }

  package var keyBindings: [KeyDeclaration] {
    let state = settled
    var keys: [KeyDeclaration] = []
    func arrow(_ code: KeyCode, _ label: String, _ event: ChecklistEvent) {
      keys += RowKeys.declarations(
        code, label: label, event: event.described, priority: 530)
    }
    func press(_ label: String) {
      let event = ChecklistEvent.pickCursor.described
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: label, event: event, priority: 550, actsOnce: true))
      keys.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: label, event: event, priority: 540,
          isListed: false, actsOnce: true))
    }
    /// The keys of the phases, `isFolded` saying how the one with the cursor stands.
    func folds(_ isFolded: Bool) {
      guard !foldsByProgram || onToggle != nil else {
        return
      }
      press(isFolded ? wording.legend.unfold : wording.legend.fold)
      arrow(.right, wording.legend.unfold, .unfold)
      arrow(.left, wording.legend.fold, .fold)
    }
    let isFolded = state.cursorPlace.map(state.isFolded) ?? false
    switch state.mode {
    case .full:
      guard state.hasPhaseRows, let place = state.cursorPlace else {
        return []
      }
      // At the first or the last phase an arrow goes on to the page.
      if place + 1 < phases.count {
        arrow(.down, wording.legend.move, .down)
      }
      if place > 0 {
        arrow(.up, wording.legend.move, .up)
      }
      folds(isFolded)
    case .hud:
      guard state.isCapsuleOpen else {
        if state.count.total > 0 {
          press(wording.legend.open)
        }
        break
      }
      // The arrows and the page keys are the popover's, which knows the rows in sight.
      folds(isFolded)
      keys.append(
        KeyDeclaration(
          KeyPattern(.escape), label: wording.legend.close,
          event: ChecklistEvent.escape.described,
          priority: 530))
      for tab in [KeyPattern(.tab), KeyPattern(.tab, modifiers: .shift)] {
        keys.append(
          KeyDeclaration(
            tab, label: wording.legend.leave, event: ChecklistEvent.tab.described,
            isListed: false))
      }
    case .reminder:
      if !state.openSteps.isEmpty {
        press(state.isReminderOpen ? wording.legend.hide : wording.legend.show)
        arrow(.right, wording.legend.show, .unfold)
        arrow(.left, wording.legend.hide, .fold)
      }
    }
    return keys
  }

  /// The rows of the phase the cursor is on, for the scroll views around.
  package var revealRect: Rect? {
    let state = settled
    guard state.mode == .full, let laidOut, let place = state.cursorPlace else {
      return nil
    }
    let rows = ChecklistLayout(
      phases: phases, note: note, state: state, environment: laidOut.environment,
      showsFocus: false
    )
    .headRows(ofPhase: place, columns: laidOut.size.columns)
    return Rect(column: 0, row: rows.lowerBound, columns: Int.max, rows: rows.count)
  }

  package func reconcile(_ state: inout ChecklistState, isFocused: Bool) {
    state.reconcile(with: self)
    // A popover goes with the focus that held its keys.
    if state.hadFocus, !isFocused {
      _ = state.tab()
    }
    state.hadFocus = isFocused
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var environment = EnvironmentValues()
    environment.charset = charset
    environment.wording = wording
    let state = settled
    let rows = ChecklistLayout(
      phases: phases, note: note, state: state, environment: environment,
      showsFocus: false
    ).rows(columns: size.columns)
    return rows.prefix(size.rows).parts(
      of: phases, state: state, columns: size.columns, charset: charset,
      wording: wording)
  }

  /// A press on a phase row, the capsule or the reminder's row, the release on it, and,
  /// while the popover is up, a press the popover's layer told of as beside it.
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(let button):
      if button == .left, let target = target(at: pointer) {
        return ChecklistEvent.press(target).described
      }
      return settled.isPressedBeside ? ChecklistEvent.dismiss.described : nil
    case .release(.left), .release(nil):
      guard pointer.isOnPressedView, let target = target(at: pointer),
        pointer.pressEvent == ChecklistEvent.press(target).described
      else {
        return nil
      }
      return ChecklistEvent.pick(target).described
    default:
      return nil
    }
  }

  private func target(at pointer: PointerEvent) -> ChecklistTarget? {
    guard pointer.isInside else {
      return nil
    }
    let columns = pointer.size.columns
    let rows = ChecklistLayout(
      phases: phases, note: note, state: settled, environment: pointer.environment,
      showsFocus: false
    ).rows(columns: columns, in: pointer.position.row..<pointer.position.row + 1)
    guard let row = rows.first else {
      return nil
    }
    guard !row.isTrailing || pointer.position.column >= row.column(in: columns) else {
      return nil
    }
    return row.target
  }

  package func receive(
    _ event: DescribedEvent, state: inout ChecklistState
  ) -> EventDisposition {
    guard let event = ChecklistEvent(event) else {
      return receive(event)
    }
    state.reconcile(with: self)
    let outcome =
      switch event {
      case .beside: state.pressBeside()
      case .close, .escape: state.escape()
      case .dismiss: state.clickOutside()
      case .down: state.down()
      case .fold: state.left()
      case .pick(.capsule): state.clickCapsule()
      case .pick(.phase(let place)): state.click(phase: place)
      case .pick(.popover): ChecklistOutcome.passed
      case .pick(.reminder): state.clickReminder()
      case .pickCursor: state.press()
      // A press takes the focus; what it asks for waits for the release.
      case .press: state.pressOnIt()
      case .tab: state.tab()
      case .unfold: state.right()
      case .up: state.up()
      }
    for report in outcome.reports {
      switch report {
      case .activate: onActivate?("hud")
      case .toggle(let place, let isFolded): onToggle?(place, isFolded)
      }
    }
    return outcome.isHandled ? .handled : .ignored
  }
}
