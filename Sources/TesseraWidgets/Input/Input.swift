@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A one-line text field the program owns (`input`): a search box, a command line, a URL,
/// a secret.
///
/// Beside the text it can show an icon, a keycap, a clear button, a prefix, a suffix, a unit,
/// a stepper, the word `Show` or `Hide` of a secret, and buttons.
///
/// The text is the program's. An edit writes it through the binding the input was made
/// with, or calls `onChange(_:)`, and the input draws whatever text the program gives it
/// next. The input keeps the caret, the selection and whether a secret shows. Clearing is an
/// edit, to the empty text. Stepping and the buttons write nothing and call the program, since
/// only it knows what a next value is.
///
/// An input over a constant binding shows its text and takes no focus, key, paste or press,
/// and offers no clear mark, step or way to show a secret. Its buttons keep their keys and
/// take presses. To let a person select, copy and scroll constant text, make the input
/// `readOnly()`: it then takes focus as any read-only input does.
///
/// While the input has focus it takes the keys that edit a line, the letters a person types
/// and a paste before the program sees them. Enter is the program's unless `onSubmit(_:)`
/// says what it does, and Escape is unless there is text and a clear mark to clear it.
///
/// Ctrl-Shift-Z, or Ctrl-_ in a terminal that cannot send it, takes back an edit, and Ctrl-Y
/// makes it again. With nothing to take back the key is the program's. A text the program
/// changes on its own starts over, and a secret keeps none of it.
/// Give an input that goes on to show another record an identity of its own with `id(_:)`, or
/// an edit of the one can be taken back in the other when their texts are the same.
///
/// A secret's text never enters the input's description, which says its dots.
public struct Input: Disablable, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "input" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.describedText),
      KindProp("cursor", \.cursor),
      KindProp("anchor", \.anchor),
      KindProp("decor", \.decorations),
      KindProp("ghost", \.describedGhost),
      KindProp("placeholder", \.placeholder),
      KindProp("prompt", \.prompt),
      KindProp("mode", \.mode),
      KindProp("language", \.language),
      KindProp("readonly", \.isReadonly),
      KindProp("sendable", \.isSendable),
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("keyboardShortcut", \.keys),
      KindProp("mono", \.isMono),
      KindProp("clear", \.isClearable),
      KindProp("prefix", \.prefix),
      KindProp("suffix", \.suffix),
      KindProp("unit", \.unit),
      KindProp("stepper", \.hasStepper),
      KindProp("secret", \.isSecret),
      KindProp("reveal", \.isRevealed),
      KindProp("buttons", \.styledButtons),
    ]
  }

  /// The text.
  package var text: String?
  /// The caret, a UTF-16 offset; the end of the text when `nil`.
  package var cursor: Int?
  /// The end of the selection opposite the caret, a UTF-16 offset.
  package var anchor: Int?
  /// The styled ranges of the text.
  package var decorations: [EditorDecor] = []
  /// A suggested ending for what is being typed, shown faintly from the caret on.
  package var ghost: String?
  /// Dim text shown while the text is empty.
  package var placeholder: Spans?
  /// Styled text that leads the first line.
  package var prompt: Spans?
  /// A mode label in a chip, which also turns native editing off.
  package var mode: String?
  /// The language of the text as code.
  package var language: String?
  /// Whether the text cannot be edited.
  package var isReadonly = false
  /// Whether the program takes a `send`, a whole text delivered at once, into this field.
  package var isSendable = false
  /// A leading icon.
  package var icon: IconName?
  /// A shortcut, drawn as a single cap at the far end for as long as the input is empty and
  /// not in use.
  package var keys: [String] = []
  /// Whether the text keeps the mono face in a region that is not mono.
  package var isMono = false
  /// Whether there is an × button, in a circle, that empties the input.
  package var isClearable = false
  /// Fixed text in a shaded fixed-width slot that precedes what is typed.
  package var prefix: String?
  /// Fixed text in a shaded fixed-width slot that follows what is typed.
  package var suffix: String?
  /// A unit of measure, such as `ms`, shown in the mono face inside the box after what is
  /// typed.
  package var unit: String?
  /// Whether an attached segment of two arrows steps the value.
  package var hasStepper = false
  /// Whether the text is drawn as dots.
  package var isSecret = false
  /// Whether a secret's text shows.
  package var isRevealed = false
  /// The buttons attached to the input, in order.
  package var buttons: [AttachedButton] = []
  /// The style of the environment around the input, for its buttons.
  private var buttonStyle = ButtonStyle.automatic
  private var style = InputStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Whether the binding is constant, so nothing typed could be kept.
  private var hasConstantBinding = false
  /// Whether the input is dimmed and inert, and why.
  package var disabled: Disabling?
  /// What the program does with an edited text.
  package var onChange: ((String) -> Void)?
  /// What Enter does.
  package var onSubmit: (() -> Void)?
  private var onIncrement: (() -> Void)?
  private var onDecrement: (() -> Void)?
  /// What clearing, stepping and the buttons do.
  package var onAction: ((ActionName) -> Void)?

  package var viewState = TextEntryState(TextEntry(""))
  package var laidOut: LaidOutGeometry?

  /// The look the input is sent as, `nil` for the default one.
  package var variant: InputVariant? {
    switch style.look {
    case .automatic: nil
    case .field: .field
    case .well: .well
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let model = drawn.model(
        in: environment, state: environment.hostedTextEntry?.state,
        isFocused: environment.isFocused && drawn.isFocusable
          || environment.drawsAsFocused)
      InputLayout(model: model) {
        InputCells(model)
        if let mode = model.mode, !mode.isEmpty {
          InputMode(label: mode, status: model.status)
        }
        ForEach(buttons, id: \.id) { button in
          drawn.view(of: button)
        }
      }
      .reasoned(drawn.disabled)
    }
  }

  /// An input holding `text`.
  public init(text: String? = nil) {
    self.text = text
  }

  /// An input that edits the text of `binding`.
  public init(text binding: Binding<String>) {
    text = binding.wrappedValue
    hasConstantBinding = binding.isConstant
    onChange = binding.isConstant ? nil : { binding.wrappedValue = $0 }
  }

  /// This input calling `action` with the text an edit made, after the binding is written
  /// when it has one.
  public func onChange(_ action: @escaping (String) -> Void) -> Self {
    let write = onChange
    return setting(\.onChange) {
      write?($0)
      action($0)
    }
  }

  /// This input calling `action` on Enter, which goes to the program without it.
  public func onSubmit(_ action: @escaping () -> Void) -> Self {
    setting(\.onSubmit, action)
  }

  /// This input calling `action` with `clear` when its clear mark is pressed, `inc` or `dec`
  /// when its value is stepped, and a button's act when the button is.
  @_spi(Kinds) public func onAction(_ action: @escaping (ActionName) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// This input dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This input dimmed and inert, with `reason` in italic under it.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This input with the icon `icon` leading it.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This input drawing the key `first`, or the chord of `first` and `more`, as one keycap
  /// at its end while it is empty and not in use: `keyCaps("/")`, `keyCaps("cmd", "f")`.
  ///
  /// The keycap only tells of a key. What binds it is the program's, which moves focus:
  ///
  /// ```swift
  /// Input(text: $query)
  ///   .keyCaps("/")
  ///   .focused($focus, equals: .search)
  ///   .keyBinding("/", label: "search") { focus = .search }
  /// ```
  public func keyCaps(_ first: String, _ more: String...) -> Self {
    setting(\.keys, [first] + more)
  }

  /// This input drawing the chord `keys` as one keycap at its end while it is empty and not
  /// in use. An empty chord draws none.
  public func keyCaps(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This input keeping the mono face for its text in a region that is not mono.
  @_spi(Kinds) public func mono(_ mono: Bool = true) -> Self {
    setting(\.isMono, mono)
  }

  /// This input offering a ringed × that empties it, shown when there is text and editing is
  /// allowed.
  public func clearable(_ clearable: Bool = true) -> Self {
    setting(\.isClearable, clearable)
  }

  /// This input with `prefix` in a mono well before its text.
  public func prefix(_ prefix: String) -> Self {
    setting(\.prefix, prefix)
  }

  /// This input with `suffix` in a mono well after its text.
  public func suffix(_ suffix: String) -> Self {
    setting(\.suffix, suffix)
  }

  /// This input with `unit` in mono after its text, inside the input.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This input with an attached segment of two arrows, and the keys Up and Down, that call
  /// `onIncrement` and `onDecrement`. The input writes nothing itself: what the next value
  /// is, is the program's to say.
  public func stepper(
    onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void
  ) -> Self {
    var input = setting(\.hasStepper, true)
    input.onIncrement = onIncrement
    input.onDecrement = onDecrement
    return input
  }

  /// This input with an attached segment of two arrows that step its value.
  @_spi(Kinds) public func stepper(_ stepper: Bool = true) -> Self {
    setting(\.hasStepper, stepper)
  }

  /// This input drawing a dot per UTF-16 unit of its text, with the word `Show` that
  /// reveals it.
  public func secret(_ secret: Bool = true) -> Self {
    setting(\.isSecret, secret)
  }

  /// This secret input showing its text when `revealed` is true.
  public func revealed(_ revealed: Bool = true) -> Self {
    setting(\.isRevealed, revealed)
  }

  /// This input with its caret at `cursor`, a UTF-16 offset.
  @_spi(Kinds) public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This input with the selection running from `anchor`, a UTF-16 offset, to the caret.
  @_spi(Kinds) public func anchor(_ anchor: Int?) -> Self {
    setting(\.anchor, anchor)
  }

  /// This input with `decorations` styling ranges of its text.
  @_spi(Kinds) public func decor(_ decorations: [EditorDecor]) -> Self {
    setting(\.decorations, decorations)
  }

  /// This input suggesting `suggestion` as the ending of what is being typed: drawn faintly
  /// after a caret at the end of the text, and typed by Right there. `nil` suggests
  /// nothing. A secret input draws no suggestion.
  public func suggestedText(_ suggestion: String?) -> Self {
    setting(\.ghost, suggestion)
  }

  /// This input showing `placeholder` dim while its text is empty. `nil` shows
  /// nothing.
  public func placeholder(_ placeholder: (any SpansConvertible)?) -> Self {
    setting(\.placeholder, placeholder?.spans)
  }

  /// This input with `prompt` before its text.
  @_spi(Kinds) public func prompt(_ prompt: some SpansConvertible) -> Self {
    setting(\.prompt, prompt.spans)
  }

  /// This input showing `mode` in a mode chip.
  @_spi(Kinds) public func mode(_ mode: String) -> Self {
    setting(\.mode, mode)
  }

  /// This input's text as code in `language`.
  @_spi(Kinds) public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This input not editable when `readOnly` is true.
  public func readOnly(_ readOnly: Bool = true) -> Self {
    setting(\.isReadonly, readOnly)
  }

  /// This input accepting an atomic send from its owner when `sendable` is true.
  @_spi(Kinds) public func sendable(_ sendable: Bool = true) -> Self {
    setting(\.isSendable, sendable)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    buttonStyle = environment.buttonStyle
    style = environment.inputStyle
    wording = environment.wording
  }

  /// This input with `buttons` attached, in order.
  @_spi(Kinds) public func buttons(_ buttons: [EditorButton]) -> Self {
    setting(\.buttons, AttachedButton.sent(buttons))
  }

  /// This input with the ``Button``s of `content` after it.
  ///
  /// ```swift
  /// Input(text: $query)
  ///   .buttons {
  ///     Button("Search") { search() }
  ///   }
  /// ```
  ///
  /// The key of a button presses it while the input has focus, before the input sees the
  /// key. While the button is disabled its key is the program's. A key that types a
  /// character is the text's, and Tab and Shift-Tab move the focus, so a button neither
  /// shows nor binds them.
  ///
  /// The buttons take the style ``TesseraCore/View/buttonStyle(_:)`` sets around the
  /// input, and a disabled input disables them.
  public func buttons(@ViewBuilder _ content: () -> some ButtonContent) -> Self {
    setting(\.buttons, content()._attachedButtons().buttons)
  }
}

// MARK: - The text

extension Input {
  /// The mode in which keys edit, as they do with none. In any other the program's own keys
  /// move the caret, through `cursor`.
  static let insertMode = "INSERT"

  /// The text as the description says it.
  fileprivate var describedText: String? {
    text.map { TextEntry.described($0, isSecret: isSecret) }
  }

  /// The ghost as the description says it.
  fileprivate var describedGhost: String? {
    ghost.map { TextEntry.described($0, isSecret: isSecret) }
  }

  /// What a person may do to the text while the input is not disabled.
  private var enabledAccess: TextEntry.Access {
    if isConstant || mode.map({ $0 != Self.insertMode }) == true {
      return .none
    }
    return isReadonly ? .reads : .edits
  }

  /// The text and what a person may do to it.
  private var entry: TextEntry {
    var entry = TextEntry(text ?? "")
    entry.copies = true
    entry.rules = TextEditRules(enter: onSubmit == nil ? .bubbles : .submits)
    entry.access = disabled == nil ? enabledAccess : .disabled
    entry.allowsReveal = disabled != nil || !isConstant
    entry.cursor = cursor
    entry.anchor = anchor
    entry.ghost = isSecret ? nil : ghost
    entry.isSecret = isSecret
    entry.isRevealed = isRevealed
    return entry
  }

  package var stateDescription: [String: DescriptionValue] {
    var described = entry.stateDescription(viewState)
    described["disabled"] = disabled?.descriptionValue
    return described
  }

  /// The text as it draws: less the ranges its decorations hide, and with no styles while
  /// the input is disabled. A masked text has no decorations, which would tell of it.
  private func decorated(_ entry: TextEntry, _ state: TextEntryState) -> DecoratedText {
    DecoratedText(
      entry.text,
      decorations: entry.isMasked(state)
        ? []
        : disabled == nil ? decorations : decorations.filter { $0.style.contains(.hide) })
  }

  package func makeViewState() -> TextEntryState {
    TextEntryState(entry)
  }

  package func reconcile(_ state: inout TextEntryState, isFocused: Bool) {
    entry.reconcile(&state, isFocused: isFocused)
    revealCaret(&state)
  }

  /// Scrolls by the least that shows the caret in the width the input was last laid out in.
  private func revealCaret(_ state: inout TextEntryState) {
    guard state.isFocused, let laidOut else {
      return
    }
    let model = model(in: laidOut.environment, state: state, isFocused: true)
    let plan = InputPlan(model, width: laidOut.size.columns)
    model.entry.revealCaret(&state, size: plan.textSize, over: model.decorated)
  }
}

// MARK: - Interaction

extension Input {
  /// The name of the event a press on a part that acts on release sends.
  private static let press = "press"
  /// The name of the event that clears, steps or runs a button.
  private static let action = "action"

  package var isDisabled: Bool { disabled != nil }

  package var isFocusable: Bool { disabled == nil && !isConstant }

  /// An input that nothing can change is still what the field around it names.
  package var isControl: Bool { true }

  package var pointerInterest: PointerInterest {
    disabled == nil && !isConstant ? [.hover, .presses] : []
  }

  package var declaredKeys: [KeyDeclaration] {
    guard disabled == nil else {
      return []
    }
    var keys = entry.keys(in: wording)
    if canStep {
      keys += [
        KeyDeclaration(
          KeyPattern(.up), label: wording.legend.increase, event: Self.action("inc")),
        KeyDeclaration(
          KeyPattern(.down), label: wording.legend.decrease, event: Self.action("dec")),
      ]
    }
    if canClear {
      keys.append(
        KeyDeclaration(
          KeyPattern(.escape), label: wording.legend.clear, event: Self.action("clear")))
    }
    return ButtonEntry.keys(keys, and: buttonEntries)
  }

  package var ownedKeys: [KeyPattern] {
    declaredKeys.map(\.key) + ButtonEntry.ownedKeys(of: buttonEntries)
  }

  /// Whether nothing here takes typing and nothing is left to read by keyboard: the
  /// binding is constant and the input is not read-only.
  private var isConstant: Bool { hasConstantBinding && !isReadonly }

  private var canStep: Bool {
    hasStepper && disabled == nil && !isReadonly && !isConstant
  }
  private var offersClear: Bool {
    isClearable && disabled == nil && !isReadonly && !isConstant
  }

  private var canClear: Bool { offersClear && !(text ?? "").isEmpty }

  private var buttonEntries: [ButtonEntry] {
    buttons.map { button in
      ButtonEntry(
        button: kind(of: button), help: button.help, claimsKey: button.claimsKey)
    }
  }

  private static func action(_ name: String) -> DescribedEvent {
    DescribedEvent(name: action, value: .name(name))
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard disabled == nil else {
      return nil
    }
    return ButtonEntry.claim(on: input, among: buttonEntries)
      ?? entry.event(for: input, state: viewState)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard disabled == nil else {
      return nil
    }
    let model = model(in: pointer.environment, isFocused: viewState.isFocused)
    let plan = InputPlan(model, width: pointer.size.columns)
    let target = plan.target(at: pointer.position)
    switch pointer.kind {
    case .press(.left):
      guard let target else {
        return nil
      }
      if let name = target.name {
        return isOffered(target)
          ? DescribedEvent(name: Self.press, value: .name(name)) : nil
      }
      guard case .text(let cell) = target else {
        return place(at: target, model: model)
      }
      let character = character(atCell: cell, plan: plan, model: model)
      return model.entry.press(
        at: character.place, holdsRowEnd: false, by: pointer, in: model.decorated)
    case .drag(.left):
      // The cell of the text's room, which is past it where the drag left it.
      let character = character(
        atCell: pointer.position.column - plan.text.lowerBound, plan: plan, model: model)
      return model.entry.drag(
        to: character.place, holdsRowEnd: false, following: pointer.pressEvent,
        in: model.decorated)
    case .release(.left), .release(nil):
      guard let target, let name = target.name, isOffered(target),
        pointer.isOnPressedView,
        pointer.pressEvent == DescribedEvent(name: Self.press, value: .name(name))
      else {
        return nil
      }
      return target == .reveal ? entry.toggleReveal(viewState) : Self.action(name)
    default:
      return nil
    }
  }

  /// Whether a press on `target` does anything now.
  private func isOffered(_ target: InputPlan.Target) -> Bool {
    switch target {
    case .clear: canClear
    case .decrement, .increment: canStep
    case .end, .reveal, .start, .text: true
    }
  }

  /// The part of the well a press under the pointer would act on: the clear mark, the word
  /// that reveals a secret, or a half of the stepper.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let model = model(in: pointer.environment, isFocused: viewState.isFocused)
    let plan = InputPlan(model, width: pointer.size.columns)
    return plan.target(at: pointer.position).flatMap {
      isOffered($0) ? $0.hoverPart : nil
    }
  }

  /// The character drawn on `cell` of the room the text has, or past an end of it.
  private func character(
    atCell cell: Int, plan: InputPlan, model: InputModel
  ) -> (place: Int, holdsRowEnd: Bool) {
    model.drawing(in: plan.textSize)
      .character(at: TerminalPosition(column: cell, row: 0))
  }

  /// The event of a press beside the text, which puts the caret at its start or its end.
  private func place(
    at target: InputPlan.Target, model: InputModel
  ) -> DescribedEvent {
    let place =
      switch target {
      case .end: model.decorated.text.count
      default: 0
      }
    return model.entry.place(place, in: model.decorated)
  }

  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState, asking host: inout HostRequests
  ) -> EventDisposition {
    let entry = entry
    let outcome = entry.clipboard(event, state: &state, asking: &host) {
      decorated(entry, $0)
    }
    guard let outcome else {
      return receive(event, state: &state)
    }
    return take(outcome, state: &state)
  }

  package func receive(
    _ event: DescribedEvent, state: inout TextEntryState
  ) -> EventDisposition {
    guard disabled == nil else {
      return .ignored
    }
    if let action = event.action {
      guard let index = buttons.index(of: event) else {
        return perform(action.name, state: &state)
      }
      return kind(of: buttons[index]).receive(Button.click)
    }
    switch (event.name, event.value) {
    case (Self.press, .name?):
      return .handled
    case (Button.click.name, _):
      return ButtonEntry.press(event, in: buttonEntries)
    default:
      break
    }
    guard !isConstant else {
      return .ignored
    }
    let entry = entry
    let outcome = entry.receive(event, state: &state) { decorated(entry, $0) }
    return take(outcome, state: &state)
  }

  /// Shows what `outcome` did to the text and tells the program.
  private func take(
    _ outcome: TextEntry.Outcome, state: inout TextEntryState
  ) -> EventDisposition {
    switch outcome {
    case .changed(let text):
      onChange?(text)
      return .handled
    case .handled:
      revealCaret(&state)
      return .handled
    case .ignored:
      return .ignored
    case .submitted:
      onSubmit?()
      return onSubmit == nil ? .ignored : .handled
    }
  }

  /// Clears or steps, as `name` says.
  private func perform(
    _ name: String, state: inout TextEntryState
  ) -> EventDisposition {
    if name == "clear" && canClear || ["dec", "inc"].contains(name) && canStep {
      if name == "clear" {
        entry.expectClear(&state)
        onChange?("")
      }
      if name == "inc" { onIncrement?() }
      if name == "dec" { onDecrement?() }
      onAction?(ActionName(name))
      return .handled
    }
    return .ignored
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var environment = laidOut?.environment ?? EnvironmentValues()
    environment.charset = charset
    guard disabled(in: environment).disabled == nil, !isConstant else {
      return []
    }
    let plan = InputPlan(
      model(in: environment, isFocused: viewState.isFocused), width: size.columns)
    let targets: [InputPlan.Target] = [.clear, .reveal, .increment, .decrement]
    return targets.compactMap { target in
      guard let name = name(of: target), isOffered(target),
        let rect = plan.rect(of: target)
      else {
        return nil
      }
      return DescribedPart(role: "control", label: name, rect: rect)
    }
  }

  /// What a description calls `target`; `nil` for a part that is no control.
  private func name(of target: InputPlan.Target) -> String? {
    switch target {
    case .clear: wording.input.clearMark
    case .decrement: wording.input.decreaseMark
    case .end, .start, .text: nil
    case .increment: wording.input.increaseMark
    case .reveal: wording.input.revealMark
    }
  }
}

// MARK: - Drawing

extension Input {
  /// The buttons as they are sent, each in the style it draws in.
  private var styledButtons: [EditorButton] {
    buttons.described(in: buttonStyle, typesText: enabledAccess == .edits)
  }

  /// What the input draws in `environment`.
  private func model(
    in environment: EnvironmentValues, state: TextEntryState? = nil, isFocused: Bool
  ) -> InputModel {
    let charset = environment.charset
    var state = state ?? viewState
    let entry = entry
    entry.reconcile(&state, isFocused: isFocused)
    var status = TextEntryStatus()
    status.isFocused = isFocused && disabled == nil
    status.isInvalid = environment.isFieldInvalid
    status.isDisabled = disabled != nil
    status.isReadonly = isReadonly
    status.isRinged = variant == .field
    var model = InputModel(
      entry: entry, state: state, status: status,
      placeholder: (placeholder?.runs
        ?? environment.hostedTextEntry?.placeholder.map { [TextSpan($0)] } ?? [])
        .drawnAsText(in: charset, wording: environment.wording),
      prompt: (prompt?.runs ?? []).drawnAsText(in: charset, wording: environment.wording),
      decorated: decorated(entry, state),
      buttonWidths: buttons.map { button in
        // The props are the field's, and its buttons take none of them.
        var environment = environment
        environment.nodeProps = nil
        return kind(of: button).width(in: environment)
      },
      line: charset == .ascii ? "|" : "│", mask: charset == .ascii ? "*" : "•")
    if let glyph = icon?.glyph(in: charset), !glyph.isNone {
      model.icon = glyph.text
    }
    model.keys = keys.map {
      KeyGlyph.label($0, in: charset, wording: environment.wording)
    }
    .joined(separator: charset == .ascii ? "-" : " ")
    model.prefix = prefix ?? ""
    model.suffix = suffix ?? ""
    model.unit = unit ?? ""
    model.mode = mode
    model.remaining = environment.characterLimit.map { $0 - entry.text.count }
    if offersClear {
      model.clearMark = IconName.xmarkCircle.glyph(in: charset).text
    }
    if isSecret, !isConstant {
      model.revealWord =
        entry.isMasked(state)
        ? environment.wording.input.show : environment.wording.input.hide
    }
    if hasStepper {
      model.steps = charset == .ascii ? ("^", "v") : ("˄", "˅")
    }
    return model
  }

  /// The kind `Button` of `button`, whose key the input binds. A disabled input disables it.
  private func kind(of attached: AttachedButton) -> Button {
    let button: EditorButton
    switch attached.content {
    case .own(let own):
      return own.attached(
        style: buttonStyle, wording: wording, fieldDisabled: disabled,
        typesText: enabledAccess == .edits)
    case .sent(let sent):
      button = sent
    }
    var kind = Button(icon: button.icon ?? .xmark) { onAction?(button.action) }
    kind.icon = button.icon
    kind.title = button.text
    kind.ownHelp = button.help
    kind.keys = button.keys
    kind.role = button.role
    // The button is measured outside the graph, where it takes nothing from around it.
    kind.ownStyle = button.style ?? buttonStyle
    kind.wording = wording
    kind.disabled = disabled ?? button.disabled
    kind.isBusy = button.isBusy
    return kind
  }

  private func view(of button: AttachedButton) -> some View {
    kind(of: button).setting(\.bindsKey, false)
  }
}

// MARK: - Hosted text

/// The text of an input whose keys and presses another view takes: the input draws it
/// instead of its own.
struct HostedTextEntry: Equatable, Sendable {
  var state: TextEntryState
  /// What the empty input says when it has no placeholder of its own.
  var placeholder: String?
}

private enum HostedTextEntryKey: EnvironmentKey {
  static let defaultValue: HostedTextEntry? = nil
}

extension EnvironmentValues {
  /// The text the input here draws for the view that holds it.
  var hostedTextEntry: HostedTextEntry? {
    get { self[HostedTextEntryKey.self] }
    set { self[HostedTextEntryKey.self] = newValue }
  }
}

// MARK: - The limit

private enum CharacterLimitKey: EnvironmentKey {
  static let defaultValue: Int? = nil
}

extension EnvironmentValues {
  /// The number of characters the text fields here are made for.
  var characterLimit: Int? {
    get { self[CharacterLimitKey.self] }
    set { self[CharacterLimitKey.self] = newValue }
  }
}

extension View {
  /// Counts down from `limit` characters in each ``Input`` and ``Editor`` of this view: at
  /// the end of an input, and under the text of an editor, before its buttons. `nil` counts
  /// nothing.
  ///
  /// A character is one a reader counts, whatever it takes to store. The limit never stops a
  /// person typing: past it the count says how many characters are too many, and the program
  /// decides what to do with the text.
  public func characterLimit(_ limit: Int?) -> some View {
    environment(\.characterLimit, limit)
  }
}
