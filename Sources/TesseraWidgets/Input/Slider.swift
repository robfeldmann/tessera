@_spi(Kinds) import TesseraCore
import TesseraTerminalInput

/// Sets a number, or both ends of a range, by sliding along a line (`slider`).
///
/// The slider is a line with a thumb, its ticks on the line. It draws the program's value,
/// moved to the nearest step within the bounds. A change writes the value asked for to the
/// binding, if the slider was given one, and then does the action of ``onChange(_:)``. A
/// slider given a number instead of a binding changes when the program sets the number, and
/// one given a `.constant(_:)` binding takes no focus, key or press. While a thumb is held the slider
/// draws the held value, and asks for it on the release. While the slider is disabled with a
/// reason, the reason draws in italic under its label, and under the track without one.
///
/// While the pointer is over the track of a slider that can ask for a change, through a
/// binding or an ``onChange(_:)``, the thumb a press there would move draws in the accent
/// colour.
///
/// The arrows move a thumb one step, Home and End take it to the first and the last step,
/// and Space takes the other thumb of a range. A press on the track brings the nearest
/// thumb there, which then follows the pointer whatever row it is on; Esc puts it back.
/// Where the label and the value leave a track too few cells beside them, the track takes a
/// row of its own.
public struct Slider: Disablable, InteractiveKind, StatefulView, StyledView {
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
  @_spi(Kinds) public var value: SliderValue {
    get { read() }
    set { read = { newValue } }
  }
  /// The ends of the track; 0 to 100 without.
  @_spi(Kinds) public var bounds: SliderBounds?
  /// How far apart the values it can take are. By default this is the largest power of ten
  /// no greater than the span, divided by 100.
  @_spi(Kinds) public var step: Double?
  /// The slider's name.
  @_spi(Kinds) public var label: String?
  /// The text after a number.
  @_spi(Kinds) public var unit: String?
  /// How the value reads.
  @_spi(Kinds) public var format: SliderFormat?
  /// The ticks on the track.
  @_spi(Kinds) public var ticks: SliderTicks?
  /// Whether the slider is dimmed and inert, and why.
  @_spi(Kinds) public var disabled: Disabling?

  /// Reads the program's value.
  private var read: () -> SliderValue
  /// What writes a value asked for to the binding; `nil` without one.
  private let write: ((SliderValue) -> Void)?
  /// Whether the slider was given a constant binding, which nothing can change.
  private let isConstant: Bool
  private var changeAction: ((SliderValue) -> Void)?

  private var style = SliderStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  package var viewState = SliderState()

  /// The look the slider is sent as, `nil` for the default one.
  package var variant: SliderVariant? {
    switch style.look {
    case .accent: .accent
    case .automatic: nil
    }
  }

  package var takesFocus: Bool { !isConstant }

  /// A slider over a constant is still the control of the field around it: it takes the
  /// field's name, and a press on the field's label goes to no other control.
  package var isControl: Bool { true }

  /// Presses, and the pointer over a slider that has a binding or an ``onChange(_:)``: one
  /// without either is read-only, and looks the same under it.
  package var pointerEvents: PointerInterest {
    if isConstant {
      []
    } else if write == nil, changeAction == nil {
      .presses
    } else {
      [.hover, .presses]
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      // A part left by a view around the slider is not one of its thumbs.
      let part = drawn.pointerInterest.contains(.hover) ? environment.hoveredPart : nil
      SliderCells(
        drawing: drawn.drawing(
          isFocused: environment.isFocused,
          hovered: part.map { $0 == 0 ? .low : .high }))
    }
  }

  /// A slider named `label` at `value`, between the ends of `bounds` and moving by `step`.
  public init(
    _ label: String? = nil, value: Double, in bounds: ClosedRange<Double>? = nil,
    step: Double? = nil
  ) {
    self.label = label
    read = { .single(value) }
    write = nil
    isConstant = false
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
    read = { .range(values) }
    write = nil
    isConstant = false
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// A slider named `label` that shows and changes the number of `value`, between the ends
  /// of `bounds` and moving by `step`.
  ///
  /// A number outside the bounds or between two steps draws at the nearest step within
  /// them, and is written only once a change is asked for.
  public init(
    _ label: String? = nil, value: Binding<Double>, in bounds: ClosedRange<Double>? = nil,
    step: Double? = nil
  ) {
    self.label = label
    read = { .single(value.wrappedValue) }
    write = { asked in
      if case .single(let number) = asked {
        value.wrappedValue = number
      }
    }
    isConstant = value.isConstant
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// A range slider named `label` with two thumbs that shows and changes the range of
  /// `values`, between the ends of `bounds` and moving by `step`.
  ///
  /// A change writes both ends at once. A range outside the bounds or between two steps
  /// draws at the nearest steps within them, and is written only once a change is asked for.
  public init(
    _ label: String? = nil, values: Binding<ClosedRange<Double>>,
    in bounds: ClosedRange<Double>? = nil, step: Double? = nil
  ) {
    self.label = label
    read = { .range(values.wrappedValue) }
    write = { asked in
      if case .range(let range) = asked {
        values.wrappedValue = range
      }
    }
    isConstant = values.isConstant
    self.bounds = bounds.map(SliderBounds.init)
    self.step = step
  }

  /// This slider doing `action` with the value a key, a click or a drag asks for, after it
  /// is written to the binding the slider was given.
  public func onChange(_ action: @escaping (SliderValue) -> Void) -> Self {
    setting(\.changeAction, action)
  }

  /// This slider writing `unit` after its number. ``SliderFormat/percent`` and
  /// ``SliderFormat/duration`` have their own.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This slider reading its value as `format`.
  public func format(_ format: SliderFormat) -> Self {
    setting(\.format, format)
  }

  /// This slider with `ticks` on its track.
  public func ticks(_ ticks: SliderTicks) -> Self {
    setting(\.ticks, ticks)
  }

  /// This slider dimmed and inert when `disabled` is true.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This slider dimmed and inert, with `reason` in italic under its label.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }
}

// MARK: - Interaction

extension Slider {
  /// The keys that move the active thumb, take the other one, and let go of a held one.
  package var keyBindings: [KeyDeclaration] {
    guard !isConstant else {
      return []
    }
    let scale = scale
    let current = scale.normalized(value)
    let thumb = viewState.active
    let index = scale.index(of: current[thumb])
    func move(
      _ code: KeyCode, _ label: String, to target: Double, isListed: Bool = true
    ) -> [KeyDeclaration] {
      RowKeys.declarations(
        code, label: label,
        event: SliderEvent.change(current.moving(thumb, to: target)).described,
        priority: 540, isListed: isListed)
    }
    var declarations = [
      move(.left, wording.legend.lower, to: scale.value(at: index - 1)),
      move(.right, wording.legend.higher, to: scale.value(at: index + 1)),
      move(.home, "lowest", to: scale.lowerBound, isListed: false),
      move(.end, "highest", to: scale.value(at: scale.lastIndex), isListed: false),
    ].flatMap(\.self)
    if !current.isSingle {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.character(" ")), label: wording.legend.otherThumb,
          event: SliderEvent.swap.described, priority: 530))
    }
    if viewState.held != nil {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.escape), label: wording.legend.cancel,
          event: SliderEvent.cancel.described,
          priority: 550))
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
    let plan = plan(under: pointer)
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
    guard pointer.position.row == track.row, track.reach.contains(column) else {
      return SliderEvent.consume.described
    }
    // A press beside the track keeps its cell, which asks for that end's value.
    return SliderEvent.press(cell: cell, width: track.width).described
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.sliderStyle
    wording = environment.wording
  }

  /// Without colour no thumb has a hovered look.
  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    environment.styleRoles.inputs.tier != .monochrome
  }

  /// The thumb a press where the pointer rests would move, `0` for the low one and `1` for
  /// the high one, and none off the track. From two thumbs on one cell, which a press on
  /// that cell leaves for the drag to tell apart, it is the one the keys move.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let column = pointer.position.column
    guard let track = plan(under: pointer).track, pointer.position.row == track.row,
      track.reach.contains(column)
    else {
      return nil
    }
    let scale = scale
    let thumb = scale.thumb(
      atCell: min(max(column - track.column, 0), track.width - 1), width: track.width,
      of: scale.normalized(value), active: viewState.active)
    return (thumb ?? viewState.active) == .low ? 0 : 1
  }

  /// Where the parts stand in the view `pointer` is on.
  private func plan(under pointer: PointerEvent) -> SliderPlan {
    SliderPlan(
      drawing(isFocused: false), width: pointer.size.columns, charset: pointer.charset,
      environment: pointer.environment)
  }

  package func receive(_ event: DescribedEvent, state: inout SliderState)
    -> EventDisposition
  {
    guard disabled == nil, !isConstant, let event = SliderEvent(event) else {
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
        atCell: min(max(cell, 0), width - 1), width: width, of: base, active: state.active
      )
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

  /// Asks the program for `asked`, unless it holds that value and nothing asked before is
  /// about to change it.
  private func send(_ asked: SliderValue, state: inout SliderState) {
    let asked = scale.normalized(asked)
    let pending = state.unanswered.values.last
    if asked != scale.normalized(value) || (pending != nil && pending != asked) {
      state.unanswered.ask(asked)
      write?(asked)
      changeAction?(asked)
    }
  }
}

// MARK: - Drawing

extension Slider {
  private var scale: SliderScale {
    SliderScale(bounds: bounds, step: step)
  }

  /// What the slider draws: the held value while a thumb is held, else the program's, and
  /// the pointer's thumb `hovered` only without a held one.
  private func drawing(isFocused: Bool, hovered: SliderThumb? = nil) -> SliderDrawing {
    let scale = scale
    // Nothing releases a thumb held as the slider is disabled.
    let held = disabled == nil ? viewState.held : nil
    return SliderDrawing(
      label: label,
      value: held?.value ?? scale.normalized(value),
      scale: scale,
      text: SliderText(
        format: format, unit: unit, decimals: scale.shownDecimals,
        units: wording.units, point: wording.decimalSeparator),
      ticks: ticks,
      isAccent: style == .accent,
      isDisabled: disabled != nil,
      isFocused: isFocused,
      active: viewState.active,
      heldThumb: held?.thumb,
      isHeld: held != nil,
      hoveredThumb: held == nil ? hovered : nil,
      note: ControlNote(hint: nil, disabled: disabled))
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
