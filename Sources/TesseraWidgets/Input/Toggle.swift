@_spi(Kinds) import TesseraCore
import TesseraLayout

/// A setting or an answer that is on or off, with its label beside it.
///
/// ```swift
/// Toggle("Wrap text", isOn: $settings.wrapsText)
///   .hint("Fold lines to fit the pane")
/// ```
///
/// The program owns the value. A toggle draws it and asks for the other one: it writes the
/// binding, if it was given one, and then does the action of ``onChange(_:)``. A toggle given
/// a plain `Bool` turns when the program answers that action with a new value. A toggle over
/// a constant binding shows its value and takes no focus, key or press.
///
/// How it looks comes from the nearest ``TesseraCore/View/toggleStyle(_:)``, on the toggle
/// itself or on any view around it: a switch at the end of the row, a small one or a
/// checkbox before its label, two named sides, or a ``ToggleStyle`` of the program's own.
/// With none set, a toggle draws the switch.
///
/// The switch is three cells, a filled cell between caps: `▐✓▌` on an `accent` fill while
/// on, and a blank cell on a grey fill while off. Without colour, in ASCII, and where the
/// fill paints nothing it stands between brackets, `[✓]` or `[x]` and `[ ]`. A width under
/// three cells draws the middle cell alone. A long label wraps while the switch stays level
/// with its first line, and the reason a toggle is disabled draws in italic in the hint's
/// place.
///
/// The checkbox is three cells in every charset, `[✓]` or `[ ]`, and `[x]` for the tick in
/// ASCII.
///
/// A toggle that stands for several others is mixed while they differ. It is one over
/// ``init(_:sources:isOn:)``, or one that the program says is ``mixed(_:)``. In every style
/// it draws a dash or the word `mixed`, never the look of a toggle that is off, and a change
/// asks for on.
///
/// ```swift
/// Toggle("All events", sources: $events, isOn: \.notifies)
///   .toggleStyle(.checkbox)
/// ```
///
/// A toggle takes focus, which its label shows, or its box or word when it has no label, or
/// no room for it.
/// Space and Enter ask for the other state, so Enter on a toggle flips it and submits
/// nothing. In the segmented style Left and Right ask for the side they point to. Clicking,
/// which means pressing and releasing, works on the label and on the box, word or side: a
/// side asks for itself, anything else for the opposite state. The hint and the reason do
/// not react. A disabled toggle takes no focus, key or press.
public struct Toggle: View {
  private let label: String?
  /// The state the program holds.
  private let value: () -> ToggleValue
  /// What writes a state asked for; `nil` when nothing can change it.
  private let write: ((Bool) -> Void)?
  private var isMixed = false
  private var hint: String?
  private var labels: ToggleLabels?
  private var disabled: Disabling?
  private var changeAction: ((Bool) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      let value = isMixed ? .mixed : value()
      ToggleControl(
        isOn: value == .on, isMixed: value == .mixed, label: label, hint: hint,
        labels: labels, disabled: disabled, style: environment.toggleStyle,
        change: write.map { write in
          { asked in
            write(asked)
            changeAction?(asked)
          }
        })
    }
  }

  /// A toggle named `label` that is on when `isOn` is true. The program answers what a
  /// person asks for in ``onChange(_:)``.
  public init(_ label: String? = nil, isOn: Bool) {
    self.label = label
    value = { isOn ? .on : .off }
    write = { _ in }
  }

  /// A toggle named `label` that shows and changes the value of `isOn`.
  public init(_ label: String? = nil, isOn: Binding<Bool>) {
    self.label = label
    value = { isOn.wrappedValue ? .on : .off }
    write = isOn.isConstant ? nil : { isOn.wrappedValue = $0 }
  }

  /// A toggle named `label` that stands for the value at `isOn` in every element of
  /// `sources`: on when all of them are on, off when none is or there are no elements, and
  /// mixed otherwise.
  ///
  /// A change writes the state asked for to every element, in one write of `sources`. A
  /// parent that must leave some of its children alone, such as disabled ones, takes a
  /// `Bool`, ``mixed(_:)`` and ``onChange(_:)`` instead.
  public init<Element>(
    _ label: String? = nil, sources: Binding<[Element]>,
    isOn: WritableKeyPath<Element, Bool>
  ) {
    self.label = label
    value = {
      let elements = sources.wrappedValue
      guard elements.contains(where: { $0[keyPath: isOn] }) else {
        return .off
      }
      return elements.allSatisfy { $0[keyPath: isOn] } ? .on : .mixed
    }
    // A constant array of objects still changes: the write goes to the objects.
    let isConstant =
      sources.isConstant && !(isOn is ReferenceWritableKeyPath<Element, Bool>)
    write =
      isConstant
      ? nil
      : { asked in
        var elements = sources.wrappedValue
        for index in elements.indices {
          elements[index][keyPath: isOn] = asked
        }
        sources.wrappedValue = elements
      }
  }

  /// This toggle standing for values that differ when `isMixed` is true, whatever state it
  /// was given. A person never makes a toggle mixed: from mixed, a change asks for on.
  public func mixed(_ isMixed: Bool = true) -> Self {
    setting(\.isMixed, isMixed)
  }

  /// This toggle with `hint` as a muted line under its label.
  public func hint(_ hint: String) -> Self {
    setting(\.hint, hint)
  }

  /// This toggle with its two sides named `off` and `on` in the segmented style, in place
  /// of `Off` and `On`. The other styles draw no names. A ``ToggleStyle`` of a program's own
  /// is not given these names; one that draws a built-in look shows them there.
  public func labels(off: String, on: String) -> Self {
    setting(\.labels, ToggleLabels(off: off, on: on))
  }

  /// This toggle dimmed and inert when `disabled` is true.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This toggle dimmed and inert, with `reason` in italic where its hint would stand.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This toggle doing `perform` with the state a key or a click asks for, after it is
  /// written to the binding the toggle was given.
  public func onChange(_ perform: @escaping (_ isOn: Bool) -> Void) -> Self {
    setting(\.changeAction, perform)
  }

  private func setting<Value>(_ keyPath: WritableKeyPath<Self, Value>, _ value: Value)
    -> Self
  {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

/// What a toggle shows of the values it stands for: all on, all off, or some of each.
private enum ToggleValue {
  case mixed
  case off
  case on
}

/// The kind `switch`: what a ``Toggle`` is once its style is known, since the style decides
/// the `variant` it describes.
///
/// It keeps the focus, the keys and the clicks; its style draws it.
package struct ToggleControl: Disablable, InteractiveKind, StyledView {
  package static var role: String { "switch" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("isOn", \.isOn),
      KindProp("mixed", \.isMixed),
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("hint", \.hint),
      KindProp("labels", \.labels),
      KindProp("disabled", \.disabled),
    ]
  }

  /// Whether the toggle is on; `false` while it is mixed.
  let isOn: Bool
  /// Whether the values the toggle stands for differ, which a terminal that draws its own
  /// controls is not told: it shows the toggle off.
  var isMixed = false
  let label: String?
  let hint: String?
  let labels: ToggleLabels?
  var disabled: Disabling?
  /// The words of the environment the view sits in.
  var wording = Wording()
  let style: any ToggleStyle
  /// What asks the program for a state; `nil` when nothing can change it.
  let change: ((Bool) -> Void)?

  /// The look in Tessera's own styles, whose parts answer presses each in their way.
  private var look: BuiltInToggleStyle.Look? {
    (style as? BuiltInToggleStyle)?.look
  }

  /// The look a terminal that draws its own controls is asked for.
  var variant: ToggleVariant? {
    switch look {
    case .checkbox, .compactSwitch: .compact
    case .segmented: .segment
    case .automatic, .switch, nil: nil
    }
  }

  package var takesFocus: Bool {
    change != nil
  }

  /// A toggle that nothing can change is still the control of the field around it: it takes
  /// the field's name, and a press on the field's label goes to no other control.
  package var isControl: Bool { true }

  package var pointerEvents: PointerInterest {
    change == nil ? [] : .presses
  }

  /// A toggle with a label of its own is one of several things its field may name, so a
  /// press on the field's label gives it the focus and leaves its state.
  package var actsOnLabelPress: Bool {
    label == nil
  }

  package var keyBindings: [KeyDeclaration] {
    guard change != nil else {
      return []
    }
    var keys = [
      KeyDeclaration(
        KeyPattern(.character(" ")), label: wording.legend.toggle,
        event: Self.change(!isOn), priority: 550),
      KeyDeclaration(
        KeyPattern(.enter), label: wording.legend.toggle, event: Self.change(!isOn),
        isListed: false),
    ]
    if look == .segmented {
      keys += RowKeys.declarations(
        .left, label: wording.legend.choose, event: Self.change(false),
        priority: .standard)
      keys += RowKeys.declarations(
        .right, label: wording.legend.choose, event: Self.change(true),
        priority: .standard)
    }
    return keys
  }

  package var body: some View {
    EnvironmentReader { environment in
      disabled(in: environment).drawing(in: environment)
    }
  }

  /// The drawing its style makes of the toggle.
  private func drawing(in environment: EnvironmentValues) -> AnyView {
    // A view that takes no focus passes on the focus around it, so a disabled toggle in a
    // focused pane reads `true`.
    let hasFocus = environment.isFocused && isFocusable
    let showsFocus = environment.drawsToggleFocus && disabled == nil
    return style.drawing(of: configuration(isFocused: hasFocus || showsFocus))
  }

  private func configuration(isFocused: Bool) -> ToggleStyleConfiguration {
    ToggleStyleConfiguration(
      label: label, isOn: isOn, isMixed: isMixed, isFocused: isFocused,
      isEnabled: disabled == nil,
      sideWords: labels ?? ToggleLabels(off: wording.toggle.off, on: wording.toggle.on),
      note: ControlNote(hint: hint, disabled: disabled))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

// MARK: - Interaction

extension ToggleControl {
  /// The event a press on the toggle sends, which its release on the toggle follows with a
  /// ``change(_:)``: the toggle takes the press and asks nothing.
  static let press = DescribedEvent(name: "press")

  /// The event that asks for the toggle to be `isOn`.
  static func change(_ isOn: Bool) -> DescribedEvent {
    DescribedEvent(name: "change", value: .bool(isOn))
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left):
      return change(under: pointer) == nil ? nil : Self.press
    case .release(.left), .release(nil):
      guard pointer.pressEvent == Self.press, pointer.isOnPressedView else {
        return nil
      }
      return change(under: pointer)
    default:
      return nil
    }
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard disabled == nil, let change else {
      return .ignored
    }
    if event == Self.press {
      return .handled
    }
    guard event.name == "change", case .bool(let asked)? = event.value else {
      return .ignored
    }
    if isMixed || asked != isOn {
      change(asked)
    }
    return .handled
  }

  /// The change a click under `pointer` asks for: a side's own state on a side, and else
  /// the other state; `nil` on the cells that take no press.
  private func change(under pointer: PointerEvent) -> DescribedEvent? {
    guard let look else {
      return Self.change(!isOn)
    }
    let plan = TogglePlan(
      look, configuration(isFocused: false), width: pointer.size.columns,
      environment: pointer.environment)
    guard !plan.isPlain(pointer.position, in: pointer.size) else {
      return nil
    }
    return Self.change(plan.state(pressedAt: pointer.position, from: isOn))
  }
}
