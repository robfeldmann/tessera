import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// The kind `select` as segments in a row: what a ``Picker`` in the style
/// ``PickerStyle/segmented`` is once its style is known. A terminal that draws its own
/// controls is asked for the menu, since it has no segments.
///
/// The segments are one stop of the focus, which stands on the current one. In a row that
/// does not hold them all the picker is the menu it keeps, with the menu's keys and presses.
/// Both take the focus in the same cases, so a resize never moves it.
package struct PickerSegments: Disablable, InteractiveKind, SizeAwareView {
  package static var role: String { PickerMenu.role }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.menu.selection),
      KindProp("options", \.menu.options),
      KindProp("label", \.menu.label),
      KindProp("placeholder", \.menu.placeholder),
      KindProp("disabled", \.menu.disabled),
    ]
  }

  /// The picker as a menu, which holds what it shows and what it keeps.
  private var menu: PickerMenu

  var disabled: Disabling? {
    get { menu.disabled }
    set { menu.disabled = newValue }
  }

  package var viewState: PickerMenuState {
    get { menu.viewState }
    set { menu.viewState = newValue }
  }

  package var laidOut: LaidOutGeometry? {
    get { menu.laidOut }
    set { menu.laidOut = newValue }
  }

  package var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      // A view that takes no focus passes on the focus around it.
      let face = drawn.face(isFocused: environment.isFocused && drawn.isFocusable)
      layout {
        SegmentsLeaf(face: face)
        drawn.shownMenu.body
      }
    }
  }

  init(menu: PickerMenu) {
    self.menu = menu
  }
}

// MARK: - The two forms

extension PickerSegments {
  private var layout: SegmentsOrMenu {
    SegmentsOrMenu(columns: face(isFocused: false).widths.reduce(0, +))
  }

  /// Whether the picker was last laid out as its menu.
  private var isMenu: Bool {
    layout.isMenu(in: laidOut?.size.columns)
  }

  /// The menu as it draws: shut while the segments have the row.
  private var shownMenu: PickerMenu {
    var shown = menu
    if !isMenu {
      shown.viewState = PickerMenuState()
    }
    return shown
  }

  private var choice: PickerChoice {
    PickerChoice(selection: menu.selection, options: menu.options)
  }

  private func face(isFocused: Bool) -> SegmentsFace {
    let choice = choice
    return SegmentsFace(
      label: menu.label, options: menu.options, chosen: choice.chosen,
      focused: isFocused ? choice.current : nil, disabled: disabled)
  }
}

// MARK: - Interaction

extension PickerSegments {
  package var takesFocus: Bool { menu.takesFocus && choice.current != nil }

  package var pointerEvents: PointerInterest { menu.pointerEvents }

  /// A press on the label of the picker's field opens the menu, and only gives the segments
  /// the focus.
  package var actsOnLabelPress: Bool { isMenu }

  /// One that nothing can change is still what its field names, so a press on the field's
  /// label never goes to a control beside it.
  package var isControl: Bool { true }

  package var bodyReadsLaidOutSize: Bool { menu.bodyReadsLaidOutSize }

  package var stateDescription: [String: DescriptionValue] {
    isMenu ? menu.stateDescription : [:]
  }

  package var keyBindings: [KeyDeclaration] {
    guard !isMenu else {
      return menu.keyBindings
    }
    let choice = choice
    guard menu.change != nil, let current = choice.current else {
      return []
    }
    let next = choice.option(after: current, isForward: true) ?? current
    let previous = choice.option(after: current, isForward: false) ?? current
    let moves = next != previous
    return [
      choice.key(.left, previous, isListed: moves),
      choice.key(.right, next, isListed: moves),
    ] + choice.fixedKeys(current: current)
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    isMenu ? menu.describedEvent(for: input) : nil
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let columns = pointer.size.columns
    guard !layout.isMenu(in: columns) else {
      return menu.describedEvent(for: pointer)
    }
    let plan = SegmentsPlan(
      disabled(in: pointer.environment).face(isFocused: false), width: columns,
      environment: pointer.environment)
    return choice.event(for: pointer, on: plan.target(at: pointer.position))
  }

  package func reconcile(_ state: inout PickerMenuState, isFocused: Bool) {
    // An open menu closes where the segments have room again.
    if state.isOpen, !isMenu {
      state.close()
    }
    menu.reconcile(&state, isFocused: isFocused)
  }

  package func receive(
    _ event: DescribedEvent, state: inout PickerMenuState
  ) -> EventDisposition {
    if !isMenu, disabled == nil, PickerChoice.isPress(event) {
      return .handled
    }
    // The menu takes the option asked for in both forms.
    guard isMenu || event.name == "change" else {
      return .ignored
    }
    return menu.receive(event, state: &state)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition { .ignored }
}
