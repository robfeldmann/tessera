import TesseraCore
import TesseraTerminalInput

// swiftlint:disable sorted_enum_cases
// The first case of a look is the one the design page draws.

/// The track of a ``Slider``.
@_spi(Looks) public enum SliderTrackLook: KindLook {
  /// A line with a thumb, as the design page draws.
  case line
  /// A bar of blocks, whose thumbs show while the slider is focused or held.
  case bar
}
// swiftlint:enable sorted_enum_cases

/// Whether a ``Slider`` draws a button to step the value at each end of its track.
@_spi(Looks) public enum SliderArrowsLook: KindLook {
  /// No buttons, as the design page draws.
  case hidden
  /// A button of three cells at each end.
  case shown
}

/// Where a ``Slider`` draws its ticks.
@_spi(Looks) public enum SliderTicksLook: KindLook {
  /// On the track, as the design page draws.
  case onTrack
  /// On a row of their own under the track.
  case under
}

/// A value, or a range of two, dragged along a track (`slider`).
///
/// The slider draws the program's value, moved to the nearest step within the bounds, and
/// asks for another through ``onChange(_:)``; it changes when the program sets it. While a
/// thumb is held the slider draws the held value, and asks for it on the release.
///
/// The arrows move a thumb one step, Home and End take it to the ends, and Space takes the
/// other thumb of a range. A press on the track brings the nearest thumb there, which then
/// follows the pointer whatever row it is on; Esc puts it back. Where the label and the
/// value leave a track too few cells beside them, the track takes a row of its own.
@_spi(Kinds) public struct Slider: Disablable, InteractiveKind, StatefulView {
  package static var role: String { "slider" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("bounds", \.bounds),
      KindProp("step", \.step),
      KindProp("label", \.label),
      KindProp("unit", \.unit),
      KindProp("format", \.format),
      KindProp("ticks", \.ticks),
      KindProp("variant", \.variant),
      KindProp("disabled", \.disabled),
    ]
  }

  /// The value, or the two ends of a range.
  public var value: SliderValue
  /// The ends of the track; 0 to 100 without.
  public var bounds: SliderBounds?
  /// What the value moves by; a hundredth of the span's order of magnitude without.
  public var step: Double?
  /// The slider's name.
  public var label: String?
  /// The text after a number.
  public var unit: String?
  /// How the value reads.
  public var format: SliderFormat?
  /// The ticks on the track.
  public var ticks: SliderTicks?
  /// The slider's look.
  public var variant: SliderVariant?
  /// Whether the slider is dimmed and inert, and why.
  public var disabled: Disabling?

  private var changeAction: ((SliderValue) -> Void)?

  package var viewState = SliderState()

  package var takesFocus: Bool { true }

  package var pointerEvents: PointerInterest { .presses }

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      SliderCells(drawing: drawn.drawing(isFocused: environment.isFocused))
    }
  }

  /// A slider named `label` at `value`, between the ends of `bounds` and moving by `step`.
  public init(
    _ label: String? = nil, value: Double, in bounds: ClosedRange<Double>? = nil,
    step: Double? = nil
  ) {
    self.label = label
    self.value = .single(value)
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// A range slider named `label` with two thumbs at `values`, between the ends of `bounds`
  /// and moving by `step`.
  public init(
    _ label: String? = nil, values: ClosedRange<Double>,
    in bounds: ClosedRange<Double>? = nil, step: Double? = nil
  ) {
    self.label = label
    self.value = .range(values)
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// This slider asking for another value with `action`.
  public func onChange(_ action: @escaping (SliderValue) -> Void) -> Self {
    setting(\.changeAction, action)
  }

  /// This slider writing its number after `unit`.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This slider reading its value as `format`.
  public func format(_ format: SliderFormat) -> Self {
    setting(\.format, format)
  }

  /// This slider with `ticks` under its track.
  public func ticks(_ ticks: SliderTicks) -> Self {
    setting(\.ticks, ticks)
  }

  /// This slider's look.
  public func variant(_ variant: SliderVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This slider dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This slider dimmed and inert, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }
}

// MARK: - Interaction

extension Slider {
  /// The keys that move the active thumb, take the other one, and let go of a held one.
  package var keyBindings: [KeyDeclaration] {
    let scale = scale
    let current = scale.normalized(value)
    let thumb = viewState.active
    let index = scale.index(of: current[thumb])
    func move(
      _ code: KeyCode, _ label: String, to target: Double, isListed: Bool = true
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code), label: label,
        event: SliderEvent.change(current.moving(thumb, to: target)).described,
        priority: 4, isListed: isListed)
    }
    var declarations = [
      move(.left, "lower", to: scale.value(at: index - 1)),
      move(.right, "higher", to: scale.value(at: index + 1)),
      move(.home, "lowest", to: scale.lowerBound, isListed: false),
      move(.end, "highest", to: scale.value(at: scale.lastIndex), isListed: false),
    ]
    if !current.isSingle {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: "other thumb",
          event: SliderEvent.swap.described, priority: 3))
    }
    if viewState.held != nil {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.escape), label: "cancel", event: SliderEvent.cancel.described,
          priority: 5))
    }
    return declarations
  }

  package var stateDescription: [String: DescriptionValue] {
    var state: [String: DescriptionValue] = [:]
    if let held = viewState.held {
      state["held"] = held.value.descriptionValue
    }
    if !value.isSingle {
      state["active"] = .string(viewState.active.rawValue)
    }
    return state
  }

  /// A thumb stays held while the slider keeps focus and the program's value is the one the
  /// press landed on, or one the slider asked for before it.
  package func reconcile(_ state: inout SliderState, isFocused: Bool) {
    let scale = scale
    let current = scale.normalized(value)
    var isOwnAnswer = false
    if let seen = state.seen, seen != value {
      isOwnAnswer = state.unanswered.answers(current)
    }
    state.seen = value
    // A slider that loses focus, as one the views around it lock does, is told nothing of
    // the release.
    let lostFocus = state.isFocused && !isFocused
    state.isFocused = isFocused
    guard var held = state.held else {
      return
    }
    if isOwnAnswer {
      held.value = held.thumb.map { current.moving($0, to: held.value[$0]) } ?? current
      held.base = current
    }
    // The limits may have changed under the held value.
    held.value = scale.normalized(held.value)
    state.held = disabled == nil && !lostFocus && held.base == current ? held : nil
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let isPress: Bool
    switch pointer.kind {
    case .press(.left):
      isPress = true
    case .drag(.left), .release(.left), .release(nil):
      // Only a press on the track holds a thumb.
      guard viewState.held != nil else {
        return nil
      }
      isPress = false
    default:
      return nil
    }
    let plan = SliderPlan(
      drawing(isFocused: false), width: pointer.size.columns, charset: pointer.charset,
      looks: pointer.environment.kindLooks)
    // The label, the value and the ends take the press, which moves focus and nothing else.
    // A thumb let go where no track is left goes back.
    guard let track = plan.track else {
      if case .release = pointer.kind {
        return SliderEvent.cancel.described
      }
      return SliderEvent.consume.described
    }
    let column = pointer.position.column
    let cell = column - track.column
    guard isPress else {
      if case .drag = pointer.kind {
        return SliderEvent.drag(cell: cell, width: track.width).described
      }
      return SliderEvent.release(cell: cell, width: track.width).described
    }
    guard pointer.position.row == track.row else {
      return SliderEvent.consume.described
    }
    if track.columns.contains(column) {
      return SliderEvent.press(cell: cell, width: track.width).described
    }
    for (button, steps) in [(plan.lowerButton, -1), (plan.raiseButton, 1)] {
      if let button, (button..<(button + SliderPlan.button)).contains(column) {
        return step(by: steps).described
      }
    }
    return SliderEvent.consume.described
  }

  package func receive(_ event: DescribedEvent, state: inout SliderState)
    -> EventDisposition
  {
    guard disabled == nil, let event = SliderEvent(event) else {
      return .ignored
    }
    let scale = scale
    switch event {
    case .change(let asked):
      guard asked.isSingle == value.isSingle else {
        return .ignored
      }
      // Nothing is asked while a thumb is held.
      if state.held == nil {
        send(asked, state: &state)
      }
    case .swap:
      state.active = state.active == .low ? .high : .low
    case .cancel:
      state.held = nil
    case .consume:
      break
    case .press(let cell, let width):
      let base = scale.normalized(value)
      let thumb = scale.thumb(
        atCell: cell, width: width, of: base, active: state.active)
      let hold = SliderHold(base: base, value: base, thumb: thumb)
      drag(hold, toCell: cell, width: width, state: &state)
    case .drag(let cell, let width):
      if let hold = state.held {
        drag(hold, toCell: cell, width: width, state: &state)
      }
    case .release(let cell, let width):
      if let hold = state.held {
        drag(hold, toCell: cell, width: width, state: &state)
        if let value = state.held?.value {
          send(value, state: &state)
        }
        state.held = nil
      }
    }
    return .handled
  }

  private func drag(
    _ hold: SliderHold, toCell cell: Int, width: Int, state: inout SliderState
  ) {
    let hold = scale.dragging(hold, toCell: cell, width: width)
    state.held = hold
    if let thumb = hold.thumb {
      state.active = thumb
    }
  }

  /// The event asking for the active thumb `steps` increments on.
  private func step(by steps: Int) -> SliderEvent {
    let current = scale.normalized(value)
    let index = scale.index(of: current[viewState.active])
    return .change(
      current.moving(viewState.active, to: scale.value(at: index + steps)))
  }

  /// Asks the program for `asked`, unless it holds that value and nothing asked before is
  /// about to change it.
  private func send(_ asked: SliderValue, state: inout SliderState) {
    let asked = scale.normalized(asked)
    let pending = state.unanswered.values.last
    if asked != scale.normalized(value) || (pending != nil && pending != asked) {
      state.unanswered.ask(asked)
      changeAction?(asked)
    }
  }
}

// MARK: - Drawing

extension Slider {
  private var scale: SliderScale {
    SliderScale(bounds: bounds, step: step)
  }

  /// What the slider draws: the held value while a thumb is held, else the program's.
  private func drawing(isFocused: Bool) -> SliderDrawing {
    let scale = scale
    // Nothing releases a thumb held as the slider is disabled.
    let held = disabled == nil ? viewState.held : nil
    return SliderDrawing(
      label: label,
      value: held?.value ?? scale.normalized(value),
      scale: scale,
      text: SliderText(format: format, unit: unit, decimals: scale.shownDecimals),
      ticks: ticks,
      isAccent: variant == .accent,
      isDisabled: disabled != nil,
      isFocused: isFocused,
      active: viewState.active,
      heldThumb: held?.thumb,
      isHeld: held != nil)
  }
}

/// What a slider holds for itself: the thumb the keys move, the one under a held press, and
/// what it has asked for.
package struct SliderState: Equatable, Sendable {
  var active = SliderThumb.low
  var held: SliderHold?
  /// Whether the slider was focused at the last pass.
  var isFocused = false
  var unanswered = Unanswered<SliderValue>()
  /// The program's value at the last pass.
  var seen: SliderValue?
}

/// The described events a slider takes.
enum SliderEvent: Equatable {
  /// Lets go of a held thumb, which goes back.
  case cancel
  /// Asks the program for a value.
  case change(SliderValue)
  /// A press that moves focus and nothing else.
  case consume
  /// The pointer moved to a cell of a track with a thumb held.
  case drag(cell: Int, width: Int)
  /// A press on a cell of a track.
  case press(cell: Int, width: Int)
  /// The held thumb was let go over a cell of a track.
  case release(cell: Int, width: Int)
  /// Takes the other thumb of a range.
  case swap

  var described: DescribedEvent {
    func cells(_ name: String, _ cell: Int, _ width: Int) -> DescribedEvent {
      DescribedEvent(
        name: name, value: .record(["cell": .integer(cell), "width": .integer(width)]))
    }
    return switch self {
    case .cancel: DescribedEvent(name: "cancel")
    case .change(.single(let number)):
      DescribedEvent(name: "change", value: .number(number))
    case .change(.range(let range)):
      DescribedEvent(
        name: "change",
        value: .list([.number(range.lowerBound), .number(range.upperBound)]))
    case .consume: DescribedEvent(name: "consume")
    case .drag(let cell, let width): cells("drag", cell, width)
    case .press(let cell, let width): cells("press", cell, width)
    case .release(let cell, let width): cells("release", cell, width)
    case .swap: DescribedEvent(name: "swap")
    }
  }

  init?(_ event: DescribedEvent) {
    func number(_ value: DescriptionValue) -> Double? {
      switch value {
      case .integer(let number): Double(number)
      case .number(let number): number
      default: nil
      }
    }
    switch (event.name, event.value) {
    case ("cancel", nil):
      self = .cancel
    case ("consume", nil):
      self = .consume
    case ("swap", nil):
      self = .swap
    case ("change", .list(let ends)?):
      guard ends.count == 2, let low = number(ends[0]), let high = number(ends[1]) else {
        return nil
      }
      self = .change(.range(min(low, high)...max(low, high)))
    case ("change", let value?):
      guard let value = number(value) else {
        return nil
      }
      self = .change(.single(value))
    case ("press", .record(let at)?), ("drag", .record(let at)?),
      ("release", .record(let at)?):
      guard case .integer(let cell)? = at["cell"], case .integer(let width)? = at["width"]
      else {
        return nil
      }
      switch event.name {
      case "press": self = .press(cell: cell, width: width)
      case "drag": self = .drag(cell: cell, width: width)
      default: self = .release(cell: cell, width: width)
      }
    default:
      return nil
    }
  }
}
