import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// The kind `select`: what a ``Picker`` is once its style is known.
///
/// It is one node in every style, so a style that changes while the picker has the focus
/// keeps it there. A terminal that draws its own controls is asked for the menu whatever
/// the style, since it has no radio group and no segments.
///
/// Radio buttons and segments are one stop of the focus, which stands on the current
/// option. In a row that does not hold every segment the picker is its menu, with the
/// menu's keys and presses. Both take the focus in the same cases, so a resize never moves
/// it.
package struct PickerControl: Disablable, InteractiveKind, SizeAwareView, StyledView {
  /// What the style makes of the picker.
  enum Form {
    case menu
    /// Radio buttons along this axis.
    case radioGroup(Axis)
    case segments
  }

  package static var role: String { "select" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.menu.selection),
      KindProp("options", \.menu.options),
      KindProp("variant", \.menu.variant),
      KindProp("label", \.menu.label),
      KindProp("placeholder", \.menu.placeholder),
      KindProp("controlSize", \.menu.controlSize),
      KindProp("disabled", \.menu.disabled),
      KindProp("open", \.ownMenu?.isOpen),
      KindProp("active", \.menu.active?.text),
      KindProp("search", \.ownMenu?.isSearchable),
      KindProp("query", \.menu.query),
      KindProp("cursor", \.menu.cursor),
      KindProp("total", \.menu.total),
      KindProp("emptyText", \.menu.emptyText),
    ]
  }

  private let form: Form

  /// The picker as a menu, which holds what every form shows and keeps.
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
    switch form {
    case .menu:
      menu.body
    case .radioGroup(let axis):
      EnvironmentReader { environment in
        let drawn = disabled(in: environment)
        RadioLeaf(face: drawn.radioFace(axis, isFocused: drawn.hasFocus(in: environment)))
      }
    case .segments:
      EnvironmentReader { environment in
        let drawn = disabled(in: environment)
        segmentsLayout {
          SegmentsLeaf(
            face: drawn.segmentsFace(isFocused: drawn.hasFocus(in: environment)))
          drawn.shownMenu.body
        }
      }
    }
  }

  init(_ form: Form, menu: PickerMenu) {
    self.form = form
    self.menu = menu
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    menu.wording = environment.wording
  }
}

// MARK: - The forms

extension PickerControl {
  /// The menu of a picker whose style is one; `nil` in the other forms, which do not say
  /// whether it is open or searched.
  private var ownMenu: PickerMenu? {
    if case .menu = form { menu } else { nil }
  }

  /// Whether the picker is a menu: by its style, or as segments that did not fit in the
  /// last layout.
  private var isMenu: Bool {
    isMenu(in: laidOut?.size.columns)
  }

  /// The menu under the segments as it draws: shut while the segments have the row.
  private var shownMenu: PickerMenu {
    var shown = menu
    if !isMenu {
      shown.viewState = PickerMenuState()
    }
    return shown
  }

  private var choice: PickerChoice {
    PickerChoice(
      selection: menu.selection, options: menu.options, wording: menu.wording)
  }

  private var segmentsLayout: SegmentsOrMenu {
    SegmentsOrMenu(columns: segmentsFace(isFocused: false).widths.reduce(0, +))
  }

  private func optionKey(at place: Int) -> ValueKey? {
    menu.options.indices.contains(place)
      ? ValueKey(value: AnyHashable(menu.options[place].value)) : nil
  }

  private func isMenu(in columns: Int?) -> Bool {
    switch form {
    case .menu: true
    case .radioGroup: false
    case .segments: segmentsLayout.isMenu(in: columns)
    }
  }

  /// Whether the picker has the focus. A view that takes none passes on the focus around
  /// it, so a disabled picker in a focused pane reads that.
  private func hasFocus(in environment: EnvironmentValues) -> Bool {
    environment.isFocused && isFocusable
  }

  private func radioFace(_ axis: Axis, isFocused: Bool) -> RadioFace {
    let choice = choice
    return RadioFace(
      label: menu.label, options: menu.options, chosen: choice.chosen,
      focused: isFocused ? choice.current : nil,
      isRow: axis == .horizontal, disabled: disabled)
  }

  private func segmentsFace(isFocused: Bool) -> SegmentsFace {
    let choice = choice
    return SegmentsFace(
      label: menu.label, options: menu.options, chosen: choice.chosen,
      focused: isFocused ? choice.current : nil, disabled: disabled)
  }

  private func radioPlan(
    _ axis: Axis, width: Int, in environment: EnvironmentValues
  ) -> RadioPlan {
    RadioPlan(
      disabled(in: environment).radioFace(axis, isFocused: false), width: width,
      environment: environment)
  }

  private func segmentsPlan(width: Int, in environment: EnvironmentValues) -> SegmentsPlan
  {
    SegmentsPlan(
      disabled(in: environment).segmentsFace(isFocused: false), width: width,
      environment: environment)
  }
}

// MARK: - Interaction

extension PickerControl {
  package var takesFocus: Bool {
    guard case .menu = form else {
      return menu.takesFocus && choice.current != nil
    }
    return menu.takesFocus
  }

  package var pointerEvents: PointerInterest { menu.pointerEvents }

  /// A press does the same wherever it lands on a menu, so one on the label of the picker's
  /// field opens it. It only gives radio buttons and segments the focus.
  package var actsOnLabelPress: Bool { isMenu }

  /// One that nothing can change is still what its field names, so a press on the field's
  /// label never goes to a control beside it.
  package var isControl: Bool { true }

  package var bodyReadsLaidOutSize: Bool { menu.viewState.isOpen }

  /// The current radio button with its note, or the current segment, which a scroll view
  /// brings into sight.
  package var revealRect: Rect? {
    guard !isMenu, let laidOut, let current = choice.current else {
      return nil
    }
    let columns = laidOut.size.columns
    if case .radioGroup(let axis) = form {
      return radioPlan(axis, width: columns, in: laidOut.environment).rect(at: current)
    }
    return segmentsPlan(width: columns, in: laidOut.environment).rect(at: current)
  }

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
    let next = choice.option(after: current, isForward: true)
    let previous = choice.option(after: current, isForward: false)
    let moves = next != nil || previous != nil
    guard case .radioGroup = form else {
      return choice.keys(.left, previous ?? current, isListed: moves)
        + choice.keys(.right, next ?? current, isListed: moves)
        + choice.fixedKeys(current: current)
    }
    // Radio buttons go round: from the last to the first, and back.
    let below = next ?? choice.first ?? current
    let above = previous ?? choice.last ?? current
    return choice.keys(.up, above, isListed: moves)
      + choice.keys(.down, below, isListed: moves) + choice.keys(.left, above)
      + choice.keys(.right, below) + choice.fixedKeys(current: current)
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    isMenu ? menu.describedEvent(for: input) : nil
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let columns = pointer.size.columns
    guard !isMenu(in: columns) else {
      return menu.describedEvent(for: pointer)
    }
    let target =
      if case .radioGroup(let axis) = form {
        radioPlan(axis, width: columns, in: pointer.environment)
          .target(at: pointer.position)
      } else {
        segmentsPlan(width: columns, in: pointer.environment)
          .target(at: pointer.position)
      }
    // The rest of a click whose option has left chooses no other.
    if viewState.pressed?.hasLeft(pointer, keyAt: optionKey(at:)) == true {
      return RowCursor.rest
    }
    return choice.event(for: pointer, on: target)
  }

  package func reconcile(_ state: inout PickerMenuState, isFocused: Bool) {
    // An open menu closes where the options are all in sight again.
    if state.isOpen, !isMenu {
      menu.drop(&state)
    }
    menu.reconcile(&state, isFocused: isFocused)
  }

  package func receive(
    _ event: DescribedEvent, state: inout PickerMenuState
  ) -> EventDisposition {
    if !isMenu, event == RowCursor.rest || disabled == nil && PickerChoice.isPress(event)
    {
      return .handled
    }
    // The menu takes the option asked for in every form.
    guard isMenu || event.name == "change" else {
      return .ignored
    }
    let disposition = menu.receive(event, state: &state)
    if !isMenu, case .string(let value)? = event.value,
      let place = menu.options.firstIndex(where: { $0.value == value })
    {
      state.pressed = optionKey(at: place).map {
        RowCursor.PressedRow(place: place, key: $0)
      }
    }
    return disposition
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition { .ignored }
}
