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
      label: label, options: options, chosen: chosen, focused: isFocused ? current : nil,
      isRow: axis == .horizontal, disabled: disabled)
  }

  private func plan(width: Int, in environment: EnvironmentValues) -> RadioPlan {
    RadioPlan(
      disabled(in: environment).face(isFocused: false), width: width,
      environment: environment)
  }
}

// MARK: - The options

extension PickerRadioGroup {
  /// The place of the chosen option.
  private var chosen: Int? {
    selection.flatMap { text in options.firstIndex { $0.value == text } }
  }

  /// The place of the option that shows the focus: the chosen one, or the first that can be
  /// chosen; `nil` when none can.
  private var current: Int? {
    if let chosen, !options[chosen].isDisabled {
      return chosen
    }
    return options.firstIndex { !$0.isDisabled }
  }

  package var revealRect: Rect? {
    guard let laidOut, let current else {
      return nil
    }
    let columns = laidOut.size.columns
    let place = plan(width: columns, in: laidOut.environment).places[current]
    return Rect(
      column: place.column, row: place.row, columns: columns - place.column,
      rows: place.labelRows + place.noteRows)
  }

  /// The option that can be chosen nearest to `place` in the direction of `step`, round the
  /// ends; `place` itself when it is the only one.
  private func option(from place: Int, step: Int) -> Int {
    var next = place
    repeat {
      next = (next + step + options.count) % options.count
    } while next != place && options[next].isDisabled
    return next
  }
}

// MARK: - Interaction

extension PickerRadioGroup {
  private static let press = "press"

  package var takesFocus: Bool { change != nil && current != nil }

  package var pointerEvents: PointerInterest { change == nil ? [] : .presses }

  /// One that nothing can change is still what its field names, so a press on the field's
  /// label never goes to a control beside it.
  package var isControl: Bool { true }

  package var keyBindings: [KeyDeclaration] {
    guard change != nil, let current else {
      return []
    }
    func choose(
      _ key: KeyPattern, _ place: Int, _ label: String = "choose", isListed: Bool = false
    ) -> KeyDeclaration {
      KeyDeclaration(
        key, label: label, event: Self.change(to: options[place].value),
        isListed: isListed)
    }
    let next = option(from: current, step: 1)
    let previous = option(from: current, step: -1)
    let first = option(from: options.count - 1, step: 1)
    let last = option(from: 0, step: -1)
    let moves = next != current
    var keys = [
      choose(KeyPattern(.up), previous, isListed: moves),
      choose(KeyPattern(.down), next, isListed: moves),
      choose(KeyPattern(.left), previous),
      choose(KeyPattern(.right), next),
      choose(KeyPattern(.home), first, "first"),
      choose(KeyPattern(.end), last, "last"),
      choose(KeyPattern(.character(" ")), current, isListed: current != chosen),
    ]
    // Once there is a choice, Enter goes on to the program, which can send the form.
    if current != chosen {
      keys.append(choose(KeyPattern(.enter), current))
    }
    return keys
  }

  /// The event that asks for the option of `text`, which a terminal that draws its own
  /// controls sends too.
  private static func change(to text: String) -> DescribedEvent {
    DescribedEvent(name: "change", value: .string(text))
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = plan(width: pointer.size.columns, in: pointer.environment)
    let target = plan.target(at: pointer.position)
    switch pointer.kind {
    case .press(.left):
      switch target {
      case .label:
        return DescribedEvent(name: Self.press)
      case .option(let place) where !options[place].isDisabled:
        return DescribedEvent(name: Self.press, value: .string(options[place].value))
      case .option, nil:
        return nil
      }
    case .release(.left), .release(nil):
      guard pointer.isOnPressedView, case .option(let place)? = target,
        pointer.pressEvent?.name == Self.press,
        pointer.pressEvent?.value == .string(options[place].value)
      else {
        return nil
      }
      return Self.change(to: options[place].value)
    default:
      return nil
    }
  }

  package func receive(
    _ event: DescribedEvent, state _: inout ViewState
  ) -> EventDisposition {
    guard disabled == nil, let change else {
      return .ignored
    }
    switch (event.name, event.value) {
    case (Self.press, _):
      return .handled
    case ("change", .string(let text)?):
      change(text)
      return .handled
    default:
      return .ignored
    }
  }
}
