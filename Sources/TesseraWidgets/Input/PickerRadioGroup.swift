import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// The kind `select` as radio buttons: what a ``Picker`` in the style
/// ``PickerStyle/radioGroup`` is once its style is known. A terminal that draws its own
/// controls is asked for the menu, since it has no radio group.
///
/// The group is one stop of the focus. The focus stands on its current option, which is the
/// chosen one, so a key that moves the focus chooses as well.
package struct PickerRadioGroup: Disablable, InteractiveKind, SizeAwareView {
  /// The group keeps nothing: it is sized to show its current option in a scroll view.
  package struct ViewState: Equatable, Sendable {}

  package static var role: String { PickerMenu.role }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("options", \.options),
      KindProp("label", \.label),
      KindProp("placeholder", \.placeholder),
      KindProp("disabled", \.disabled),
    ]
  }

  /// The text of the chosen option; nothing is chosen when no option has it.
  let selection: String?

  /// The options, in order, each with a text of its own.
  let options: [PickerMenuOption]

  let label: String?

  /// What a terminal that draws its own controls shows while nothing is chosen.
  let placeholder: String?

  let axis: Axis

  var disabled: Disabling?

  /// What takes the text of the option a person asks for, the chosen one too; `nil` when
  /// nothing can change the choice.
  let change: ((String) -> Void)?

  package var viewState = ViewState()

  package var laidOut: LaidOutGeometry?

  package var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      // A view that takes no focus passes on the focus around it.
      RadioLeaf(face: drawn.face(isFocused: environment.isFocused && drawn.isFocusable))
    }
  }

  init(
    selection: String?, options: [PickerMenuOption], label: String?, placeholder: String?,
    axis: Axis, disabled: Disabling?, change: ((String) -> Void)?
  ) {
    self.selection = selection
    self.options = options
    self.label = label
    self.placeholder = placeholder
    self.axis = axis
    self.disabled = disabled
    self.change = change
  }

  private func face(isFocused: Bool) -> RadioFace {
    RadioFace(
      label: label, options: options, chosen: choice.chosen,
      focused: isFocused ? choice.current : nil,
      isRow: axis == .horizontal, disabled: disabled)
  }

  private func plan(width: Int, in environment: EnvironmentValues) -> RadioPlan {
    RadioPlan(
      disabled(in: environment).face(isFocused: false), width: width,
      environment: environment)
  }
}

// MARK: - Interaction

extension PickerRadioGroup {
  private var choice: PickerChoice {
    PickerChoice(selection: selection, options: options)
  }

  package var revealRect: Rect? {
    guard let laidOut, let current = choice.current else {
      return nil
    }
    let columns = laidOut.size.columns
    let place = plan(width: columns, in: laidOut.environment).places[current]
    return Rect(
      column: place.column, row: place.row, columns: columns - place.column,
      rows: place.labelRows + place.noteRows)
  }

  package var takesFocus: Bool { change != nil && choice.current != nil }

  package var pointerEvents: PointerInterest { change == nil ? [] : .presses }

  /// One that nothing can change is still what its field names, so a press on the field's
  /// label never goes to a control beside it.
  package var isControl: Bool { true }

  package var keyBindings: [KeyDeclaration] {
    let choice = choice
    guard change != nil, let current = choice.current else {
      return []
    }
    let next = choice.option(after: current, isForward: true) ?? choice.first ?? current
    let previous =
      choice.option(after: current, isForward: false) ?? choice.last ?? current
    let moves = next != current
    return [
      choice.key(.up, previous, isListed: moves),
      choice.key(.down, next, isListed: moves),
      choice.key(.left, previous),
      choice.key(.right, next),
    ] + choice.fixedKeys(current: current)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = plan(width: pointer.size.columns, in: pointer.environment)
    return choice.event(for: pointer, on: plan.target(at: pointer.position))
  }

  package func receive(
    _ event: DescribedEvent, state _: inout ViewState
  ) -> EventDisposition {
    guard disabled == nil, let change else {
      return .ignored
    }
    if PickerChoice.isPress(event) {
      return .handled
    }
    guard event.name == "change", case .string(let text)? = event.value else {
      return .ignored
    }
    change(text)
    return .handled
  }
}
