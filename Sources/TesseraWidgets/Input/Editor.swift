import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A multi-line text field the program owns (`editor`): a composer, a note, a code buffer,
/// a shell line.
///
/// An editor over a constant binding shows its text and takes no focus, key, paste or
/// press. The wheel still scrolls it, and its buttons keep their keys and take presses. To
/// let a person select, copy and scroll constant text with the keys, make the editor
/// `readOnly()`: it then takes focus as any read-only editor does.
///
/// The text is the program's. An edit writes it through the binding the editor was made
/// with, or calls `onChange(_:)`, and the editor draws whatever text the program gives it
/// next. The editor keeps the caret, the selection and the scroll. Lines wrap at the width
/// unless `wrap(false)` is set, and the editor is as tall as its rows until `lineLimit(_:)`
/// or the room it is given makes it scroll.
///
/// While the editor has focus it takes the keys that edit a text, the letters a person
/// types and a paste before the program sees them. Enter breaks the line unless
/// `onSubmit(_:)` is given; then Ctrl-J and Enter with Shift or Alt break it. Up on the
/// first row and Down on the last go to the program, and so does Escape.
///
/// Ctrl-Shift-Z, or Ctrl-_ in a terminal that cannot send it, takes back an edit, and Ctrl-Y
/// makes it again. With nothing to take back the key is the program's. A text the program
/// changes on its own starts over.
/// Give an editor that goes on to show another record an identity of its own with `id(_:)`, or
/// an edit of the one can be taken back in the other when their texts are the same.
public struct Editor: Disablable, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "editor" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("cursor", \.cursor),
      KindProp("anchor", \.anchor),
      KindProp("decor", \.decorations),
      KindProp("ghost", \.ghost),
      KindProp("placeholder", \.placeholder),
      KindProp("prompt", \.prompt),
      KindProp("mode", \.mode),
      KindProp("language", \.language),
      KindProp("highlight", \.isHighlighted),
      KindProp("readonly", \.isReadonly),
      KindProp("sendable", \.isSendable),
      KindProp("typeahead", \.hasTypeahead),
      KindProp("maxLines", \.maxLines),
      KindProp("nowrap", \.isNowrap),
      KindProp("topline", \.topline),
      KindProp("followCursor", \.followsCursor),
      KindProp("gutter", \.describedGutter),
      KindProp("virtualText", \.virtualText),
      KindProp("variant", \.variant),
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
  /// Whether the syntax highlighter colors the text; the program's own colors when `false`.
  package var isHighlighted: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Whether the text cannot be edited.
  package var isReadonly = false
  /// Whether the program takes a `send`, a whole text delivered at once, into this field.
  package var isSendable = false
  /// Whether text typed while the program cannot read input yet is kept and drawn.
  package var hasTypeahead = false
  /// The most lines of height before the editor scrolls inside.
  package var maxLines: Int?
  /// Turns wrapping off: a line wider than the editor is cut at its edge, and the text
  /// scrolls sideways to follow the caret.
  package var isNowrap = false
  /// The line, counted from 0, at the top of the editor.
  package var topline: Int?
  /// Whether the editor scrolls to keep the caret in view; `false` leaves its scroll alone.
  package var followsCursor: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// A column of spans outside the text, one entry per line.
  package var gutter: [Spans] = []
  /// Whether each line has its number before it, where there is no `gutter`.
  package var numbersLines = false
  /// Spans at the end of each line, outside the text, one entry per line.
  package var virtualText: [Spans] = []
  /// The buttons attached to the editor, in order.
  package var buttons: [AttachedButton] = []
  /// The style of the environment around the editor, for its buttons.
  private var buttonStyle = ButtonStyle.automatic
  private var style = EditorStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Whether the binding is constant, so nothing typed could be kept.
  private var hasConstantBinding = false
  /// Whether the editor is dimmed and inert, and why.
  package var disabled: Disabling?
  /// What the program does with an edited text.
  package var onChange: ((String) -> Void)?
  /// What Enter does.
  package var onSubmit: (() -> Void)?
  /// What the buttons do.
  package var onAction: ((ActionName) -> Void)?

  package var viewState = EditorState(entry: TextEntryState(TextEntry("")))
  package var laidOut: LaidOutGeometry?

  /// The look the editor is sent as, `nil` for the default one.
  package var variant: EditorVariant? {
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
        in: environment,
        isFocused: environment.isFocused && drawn.isFocusable
          || environment.drawsAsFocused)
      EditorLayout(model: model) {
        EditorCells(model: model)
        if !model.modeAtEnd, let mode = model.chip {
          EditorModeChip(label: mode, isDisabled: model.status.isDisabled)
        }
        if let remaining = model.remaining {
          EditorCounter(
            remaining: remaining, status: model.status, isInside: model.buttonsInside)
        }
        ForEach(buttons, id: \.id) { button in
          drawn.view(of: button)
        }
      }
      .reasoned(drawn.disabled)
    }
  }

  /// An editor holding `text`.
  public init(text: String? = nil) {
    self.text = text
  }

  /// An editor that edits the text of `binding`.
  public init(text binding: Binding<String>) {
    text = binding.wrappedValue
    hasConstantBinding = binding.isConstant
    onChange = binding.isConstant ? nil : { binding.wrappedValue = $0 }
  }

  /// This editor calling `action` with the text an edit made, after the binding is written
  /// when it has one.
  public func onChange(_ action: @escaping (String) -> Void) -> Self {
    let write = onChange
    return setting(\.onChange) {
      write?($0)
      action($0)
    }
  }

  /// This editor calling `action` on Enter, which breaks the line without it.
  public func onSubmit(_ action: @escaping () -> Void) -> Self {
    setting(\.onSubmit, action)
  }

  /// This editor calling `action` with a button's act when the button is pressed.
  @_spi(Kinds) public func onAction(_ action: @escaping (ActionName) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// This editor dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This editor dimmed and inert, with `reason` in italic under it.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This editor using the program's own decoration colors when `highlight` is false.
  @_spi(Kinds) public func highlight(_ highlight: Bool) -> Self {
    setting(\.isHighlighted, highlight)
  }

  /// This editor capped at `lines` lines of height, scrolling inside.
  /// `nil` lets it grow with its text.
  public func lineLimit(_ lines: Int?) -> Self {
    setting(\.maxLines, lines)
  }

  /// This editor wrapping its lines at its width, as it does by default. With `false` a line
  /// wider than the editor is cut at its edge, and the text scrolls sideways to follow the
  /// caret.
  public func wrap(_ wrap: Bool = true) -> Self {
    setting(\.isNowrap, !wrap)
  }

  /// This editor scrolled so line `line`, counted from 0, sits at its top.
  @_spi(Kinds) public func topline(_ line: Int) -> Self {
    setting(\.topline, line)
  }

  /// This editor leaving its scroll alone when the caret moves, when `follow` is false.
  @_spi(Kinds) public func followCursor(_ follow: Bool) -> Self {
    setting(\.followsCursor, follow)
  }

  /// This editor with the number of each line before it, counted from 1. A line that wraps
  /// has its number on its first row.
  ///
  /// An editor under 24 cells wide gives the cells of the numbers to its text.
  public func lineNumbers(_ lineNumbers: Bool = true) -> Self {
    setting(\.numbersLines, lineNumbers)
  }

  /// This editor with `gutter` as a column of spans, one entry per line, outside its text.
  @_spi(Kinds) public func gutter(_ gutter: [Spans]) -> Self {
    setting(\.gutter, gutter)
  }

  /// This editor with `virtual` spans at the end of each line, one entry per line, for
  /// inlay hints and diagnostics, outside its text.
  @_spi(Kinds) public func virtualText(_ virtual: [Spans]) -> Self {
    setting(\.virtualText, virtual)
  }

  /// This editor with its caret at `cursor`, a UTF-16 offset.
  @_spi(Kinds) public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This editor with the selection running from `anchor`, a UTF-16 offset, to the caret.
  @_spi(Kinds) public func anchor(_ anchor: Int?) -> Self {
    setting(\.anchor, anchor)
  }

  /// This editor with `decorations` styling ranges of its text.
  @_spi(Kinds) public func decor(_ decorations: [EditorDecor]) -> Self {
    setting(\.decorations, decorations)
  }

  /// This editor suggesting `suggestion` as the ending of what is being typed: drawn faintly
  /// after a caret at the end of the text while the editor has focus, and typed by Right
  /// there. `nil` suggests nothing. The suggestion takes its rows with or without focus, so
  /// focus moves nothing.
  public func suggestedText(_ suggestion: String?) -> Self {
    setting(\.ghost, suggestion)
  }

  /// This editor showing `placeholder` dim while its text is empty. `nil` shows
  /// nothing.
  public func placeholder(_ placeholder: (any SpansConvertible)?) -> Self {
    setting(\.placeholder, placeholder?.spans)
  }

  /// This editor with `prompt` before its first line.
  @_spi(Kinds) public func prompt(_ prompt: some SpansConvertible) -> Self {
    setting(\.prompt, prompt.spans)
  }

  /// This editor showing `mode` in a mode chip.
  @_spi(Kinds) public func mode(_ mode: String) -> Self {
    setting(\.mode, mode)
  }

  /// This editor's text as code in `language`.
  @_spi(Kinds) public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This editor not editable when `readOnly` is true.
  public func readOnly(_ readOnly: Bool = true) -> Self {
    setting(\.isReadonly, readOnly)
  }

  /// This editor accepting an atomic send from its owner when `sendable` is true.
  @_spi(Kinds) public func sendable(_ sendable: Bool = true) -> Self {
    setting(\.isSendable, sendable)
  }

  /// This editor keeping the text typed into it while the program cannot read input yet.
  @_spi(Kinds) public func typeahead(_ typeahead: Bool = true) -> Self {
    setting(\.hasTypeahead, typeahead)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    buttonStyle = environment.buttonStyle
    style = environment.editorStyle
    wording = environment.wording
  }

  /// This editor with `buttons` attached, in order.
  @_spi(Kinds) public func buttons(_ buttons: [EditorButton]) -> Self {
    setting(\.buttons, AttachedButton.sent(buttons))
  }

  /// This editor with the ``Button``s of `content` at its end, under the text.
  ///
  /// ```swift
  /// Editor(text: $draft)
  ///   .buttons {
  ///     Button("Send", role: .primary) { send() }.keyboardShortcut("ctrl", "s")
  ///   }
  /// ```
  ///
  /// The key of a button presses it while the editor has focus, before the editor sees the
  /// key. While the button is disabled its key is the program's. A key that types a
  /// character is the text's, and Tab and Shift-Tab move the focus, so a button neither
  /// shows nor binds them.
  ///
  /// The buttons take the style ``TesseraCore/View/buttonStyle(_:)`` sets around the
  /// editor, and a disabled editor disables them.
  public func buttons(@ViewBuilder _ content: () -> some ButtonContent) -> Self {
    setting(\.buttons, content()._attachedButtons().buttons)
  }
}

// MARK: - The text

/// What an editor's node keeps between one value of the view and the next.
package struct EditorState: Equatable, Sendable {
  var entry: TextEntryState
  var rows = EditorRows()
  /// Where the caret stands among the rows laid out last, or `nil` without focus.
  fileprivate var caretRow: EditorCaretRow?
}

/// The caret's row in an editor's text, which tells a move by rows that has nowhere to go
/// without laying the text out.
private struct EditorCaretRow: Equatable, Sendable {
  var row: Int
  /// The row the text ends on, a ghost after it left out.
  var lastRow: Int
  /// The number of rows the well shows.
  var shown: Int

  /// Whether `movement` has no row to go to, so that its key belongs to whatever holds the
  /// editor. Extending the selection by a row goes on to the end of the text.
  func isStuck(_ movement: TextEditMovement, extending: Bool) -> Bool {
    switch movement {
    case .pageDown: lastRow < shown || (!extending && row >= lastRow)
    case .pageUp: lastRow < shown || (!extending && row == 0)
    case .rowDown: !extending && row >= lastRow
    case .rowUp: !extending && row == 0
    default: false
    }
  }
}

extension Editor {
  /// Whether nothing here takes typing and nothing is left to read by keyboard: the
  /// binding is constant and the editor is not read-only.
  private var isConstant: Bool { hasConstantBinding && !isReadonly }

  /// What a person may do to the text while the editor is not disabled.
  private var enabledAccess: TextEntry.Access {
    if isConstant || mode.map({ $0 != Input.insertMode }) == true {
      return .none
    }
    return isReadonly ? .reads : .edits
  }

  /// The text and what a person may do to it.
  private var entry: TextEntry {
    var entry = TextEntry(text ?? "")
    entry.copies = true
    entry.rules = TextEditRules(
      lines: .multiple, enter: onSubmit == nil ? .insertsLineBreak : .submits)
    entry.access = disabled != nil ? .disabled : enabledAccess
    entry.cursor = cursor
    entry.anchor = anchor
    entry.ghost = ghost
    return entry
  }

  package var stateDescription: [String: DescriptionValue] {
    var described = entry.stateDescription(viewState.entry)
    described["disabled"] = disabled?.descriptionValue
    return described
  }

  package func makeViewState() -> EditorState {
    EditorState(entry: TextEntryState(entry))
  }

  package func reconcile(_ state: inout EditorState, isFocused: Bool) {
    entry.reconcile(&state.entry, isFocused: isFocused)
    reveal(&state)
  }

  /// Lays the text out as the editor was last laid out, and scrolls to the program's
  /// `topline`, or by the least that shows the caret while the editor has focus.
  private func reveal(_ state: inout EditorState) {
    guard let laidOut else {
      return
    }
    let model = model(
      in: laidOut.environment, state: state, isFocused: state.entry.isFocused)
    let plan = plan(model, size: laidOut.size, rows: &state.rows)
    state.rows.endRound()
    state.caretRow = state.entry.isFocused ? caretRow(in: plan, model) : nil
    guard state.entry.isFocused || topline != nil else {
      return
    }
    var drawn = model.drawnEdit
    plan.reveal(&drawn, in: model)
    state.entry.edit = drawn.placed(as: state.entry.edit)
  }

  private func caretRow(in plan: EditorPlan, _ model: EditorModel) -> EditorCaretRow {
    let end = TextEditState(text: model.surface.decorated.text)
    return EditorCaretRow(
      row: plan.layout.position(of: model.drawnEdit).row,
      lastRow: plan.layout.position(of: end).row, shown: plan.textRows)
  }

  /// How the well of an editor of `size` divides, the rows under it taken off.
  private func plan(
    _ model: EditorModel, size: TerminalSize, rows: inout EditorRows
  ) -> EditorPlan {
    let under = EditorControls(model, columns: size.columns).rowsUnder
    return EditorPlan(
      model, width: size.columns, height: max(size.rows - under, 0), cache: &rows)
  }
}

// MARK: - Interaction

extension Editor {
  /// The name of the event of a turn of the wheel, in rows.
  private static let scroll = "scroll"

  package var isDisabled: Bool { disabled != nil }

  package var isFocusable: Bool { disabled == nil && !isConstant }

  /// An editor that nothing can change is still what the field around it names.
  package var isControl: Bool { true }

  package var pointerInterest: PointerInterest {
    disabled != nil ? [] : isConstant ? [.wheel] : [.presses, .wheel]
  }

  package var declaredKeys: [KeyDeclaration] {
    ButtonEntry.keys(entry.keys(in: wording), and: buttonEntries)
      .filter { !isStuck($0.event) }
  }

  package var ownedKeys: [KeyPattern] {
    entry.keys(in: wording).map(\.key) + ButtonEntry.ownedKeys(of: buttonEntries)
  }

  private var buttonEntries: [ButtonEntry] {
    buttons.map { button in
      ButtonEntry(
        button: kind(of: button), help: button.help, claimsKey: button.claimsKey)
    }
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard disabled == nil else {
      return nil
    }
    if let press = ButtonEntry.claim(on: input, among: buttonEntries) {
      return press
    }
    guard let event = entry.event(for: input, state: viewState.entry),
      !isStuck(event)
    else {
      return nil
    }
    return event
  }

  /// Whether `event` moves the focused caret by rows and has nowhere to go from where the
  /// caret is.
  private func isStuck(_ event: DescribedEvent) -> Bool {
    guard let caretRow = viewState.caretRow,
      case .edit(.move(let movement, let extending)) = TextEntryEvent(event)
    else {
      return false
    }
    return caretRow.isStuck(movement, extending: extending)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard disabled == nil else {
      return nil
    }
    switch pointer.kind {
    case .press(.left), .drag(.left):
      let model = model(in: pointer.environment, isFocused: viewState.entry.isFocused)
      var rows = viewState.rows
      let plan = plan(model, size: pointer.size, rows: &rows)
      var shown = model.drawnEdit
      plan.reveal(&shown, in: model)
      return pointer.kind == .press(.left)
        ? press(by: pointer, shown: shown, plan: plan, model: model)
        : drag(by: pointer, shown: shown, plan: plan, model: model)
    case .scroll(.down):
      return wheel(ListScroll.wheelRows, pointer: pointer)
    case .scroll(.up):
      return wheel(-ListScroll.wheelRows, pointer: pointer)
    default:
      return nil
    }
  }

  /// The event of a turn of the wheel over the well. Over the row under it the wheel belongs
  /// to whatever holds the editor.
  private func wheel(_ turn: Int, pointer: PointerEvent) -> DescribedEvent? {
    let model = model(in: pointer.environment, isFocused: viewState.entry.isFocused)
    var rows = viewState.rows
    guard pointer.position.row < plan(model, size: pointer.size, rows: &rows).rows else {
      return nil
    }
    return DescribedEvent(name: Self.scroll, value: .integer(turn))
  }

  /// The event of a press: the caret goes to the character pressed, to the end of the row
  /// past it, and to the row's start in the gutter and the leading edge. A press on the
  /// text's own cells starts a selection, which a drag extends.
  private func press(
    by pointer: PointerEvent, shown: TextEditState, plan: EditorPlan, model: EditorModel
  ) -> DescribedEvent? {
    let position = pointer.position
    guard (0..<plan.rows).contains(position.row),
      (0..<plan.columns).contains(position.column)
    else {
      return nil
    }
    let row = min(max(position.row - plan.textTop, 0), max(plan.textRows - 1, 0))
    let cell = position.column - plan.textLeft
    let column =
      cell < 0
      ? 0
      : cell >= plan.textColumns ? plan.layout.width + 1 : shown.reveal.column + cell
    let place = character(
      at: TerminalPosition(column: column, row: shown.reveal.row + row), plan: plan,
      model: model)
    let isOnText =
      (plan.textTop..<plan.textTop + plan.textRows).contains(position.row)
      && (0..<plan.textColumns).contains(cell)
    guard isOnText else {
      return entry.place(
        place.place, holdsRowEnd: place.holdsRowEnd, in: model.surface.decorated)
    }
    return entry.press(
      at: place.place, holdsRowEnd: place.holdsRowEnd, by: pointer,
      in: model.surface.decorated)
  }

  /// The event of a drag that follows a press on the text. A pointer outside the text's
  /// cells is on the character as far beyond them, which the text then scrolls to.
  private func drag(
    by pointer: PointerEvent, shown: TextEditState, plan: EditorPlan, model: EditorModel
  ) -> DescribedEvent? {
    let place = character(
      at: TerminalPosition(
        column: shown.reveal.column + pointer.position.column - plan.textLeft,
        row: shown.reveal.row + pointer.position.row - plan.textTop),
      plan: plan, model: model)
    return entry.drag(
      to: place.place, holdsRowEnd: place.holdsRowEnd, following: pointer.pressEvent,
      in: model.surface.decorated)
  }

  /// The character of the text that shows at `position` of its rows.
  private func character(
    at position: TerminalPosition, plan: EditorPlan, model: EditorModel
  ) -> (place: Int, holdsRowEnd: Bool) {
    let place = plan.layout.offset(at: position)
    return (
      TextEditState.characters(before: place.offset, in: model.surface.text),
      place.holdsRowEnd
    )
  }

  package func receive(
    _ event: DescribedEvent, state: inout EditorState, asking host: inout HostRequests
  ) -> EventDisposition {
    let entry = entry
    let outcome = entry.clipboard(event, state: &state.entry, asking: &host) { _ in
      DecoratedText(entry.text, decorations: decorations)
    }
    guard let outcome else {
      return receive(event, state: &state)
    }
    return take(outcome, state: &state)
  }

  package func receive(
    _ event: DescribedEvent, state: inout EditorState
  ) -> EventDisposition {
    guard disabled == nil else {
      return .ignored
    }
    if event.action != nil {
      guard let index = buttons.index(of: event) else {
        return .ignored
      }
      return kind(of: buttons[index]).receive(Button.click)
    }
    switch (event.name, event.value) {
    case (Button.click.name, _):
      return ButtonEntry.press(event, in: buttonEntries)
    case (Self.scroll, .integer(let turn)?):
      return scroll(byRows: turn, state: &state)
    default:
      break
    }
    guard !isConstant else {
      return .ignored
    }
    return take(receiveText(event, state: &state), state: &state)
  }

  /// Shows what `outcome` did to the text and tells the program.
  private func take(
    _ outcome: TextEntry.Outcome, state: inout EditorState
  ) -> EventDisposition {
    switch outcome {
    case .changed(let text):
      // The scroll follows the typing before the program answers with the text.
      var typed = self
      typed.text = state.entry.text
      typed.ghost = nil
      typed.reveal(&state)
      onChange?(text)
      return .handled
    case .handled:
      reveal(&state)
      return .handled
    case .ignored:
      return .ignored
    case .submitted:
      onSubmit?()
      return onSubmit == nil ? .ignored : .handled
    }
  }

  /// Does what `event` says to the text, its moves and edits over the text that shows, and
  /// its moves by row over the rows the editor draws.
  private func receiveText(
    _ event: DescribedEvent, state: inout EditorState
  ) -> TextEntry.Outcome {
    let entry = entry
    guard case .edit(.move) = TextEntryEvent(event), let laidOut else {
      return entry.receive(event, state: &state.entry) { _ in
        DecoratedText(entry.text, decorations: decorations)
      }
    }
    let (moving, shown) = rowEntry(in: laidOut, state: &state)
    return moving.receive(event, state: &state.entry) { _ in shown }
  }

  /// The entry with the rows the editor draws, for the caret to move over, and the text
  /// that shows: a caret never stops inside hidden text.
  private func rowEntry(
    in laidOut: LaidOutGeometry, state: inout EditorState
  ) -> (entry: TextEntry, shown: DecoratedText) {
    var entry = entry
    entry.reconcile(&state.entry, isFocused: state.entry.isFocused)
    let model = model(
      in: laidOut.environment, state: state, isFocused: state.entry.isFocused)
    let plan = plan(model, size: laidOut.size, rows: &state.rows)
    entry.rules.lines = plan.layout.lines
    entry.rules.visibleRows = plan.textRows
    return (entry, model.surface.decorated)
  }

  /// Turns the wheel: the text scrolls and the caret stays where it is. A wheel that
  /// cannot move the text belongs to whatever holds the editor.
  private func scroll(byRows turn: Int, state: inout EditorState) -> EventDisposition {
    guard topline == nil, let laidOut else {
      return .ignored
    }
    let model = model(
      in: laidOut.environment, state: state, isFocused: state.entry.isFocused)
    let plan = plan(model, size: laidOut.size, rows: &state.rows)
    var shown = model.drawnEdit
    plan.reveal(&shown, in: model)
    guard shown.scroll(byRows: turn, in: plan.layout, size: plan.textSize) else {
      return .ignored
    }
    state.entry.edit = shown.placed(as: state.entry.edit)
    return .handled
  }
}

// MARK: - Drawing

extension Editor {
  /// The gutter as it is sent, the numbers of the lines written out.
  private var describedGutter: [Spans] {
    guard numbersLines, gutter.isEmpty else {
      return gutter
    }
    let count = (text ?? "").utf8.reduce(1) { $1 == UInt8(ascii: "\n") ? $0 + 1 : $0 }
    let digits = "\(count)".utf8.count
    return (1...count).map {
      Spans([TextSpan(EditorModel.lineNumber($0, digits: digits) + " ")])
    }
  }

  /// The buttons as they are sent, each in the style it draws in.
  private var styledButtons: [EditorButton] {
    buttons.described(in: buttonStyle, typesText: enabledAccess == .edits)
  }

  /// What the editor draws in `environment`.
  private func model(
    in environment: EnvironmentValues, state: EditorState? = nil, isFocused: Bool
  ) -> EditorModel {
    let charset = environment.charset
    var state = state ?? viewState
    let entry = entry
    entry.reconcile(&state.entry, isFocused: isFocused)
    var status = TextEntryStatus()
    status.isFocused = isFocused && disabled == nil
    status.isInvalid = environment.isFieldInvalid
    status.isDisabled = disabled != nil
    status.isReadonly = isReadonly
    status.isRinged = variant == .field
    // A ghost takes its cells wherever the caret is and with or without focus, so neither
    // reflows the text. Whether it draws in them is the drawing's to say.
    let surface = EditorSurface(
      entry.text, decorations: decorations,
      ghost: entry.access == .edits ? ghost ?? "" : "")
    var model = EditorModel(
      entry: entry, state: state.entry, surface: surface, status: status)
    model.rows = state.rows
    model.placeholder = (placeholder?.runs ?? []).drawnAsText(
      in: charset, wording: environment.wording)
    model.prompt = (prompt?.runs ?? []).drawnAsText(
      in: charset, wording: environment.wording)
    model.gutter = gutter
    model.gutterColumns = gutter.reduce(0) { widest, spans in
      max(
        widest,
        spans.runs.drawnAsText(in: charset, wording: environment.wording).reduce(0) {
          $0 + cellWidth(of: $1.content)
        })
    }
    if numbersLines, gutter.isEmpty {
      model.numbersLines = true
      model.gutterColumns =
        "\(surface.sourceLine(ofDrawn: surface.lineCount - 1) + 1)".utf8.count + 1
    }
    model.remaining = environment.characterLimit.map { $0 - entry.text.count }
    model.virtualText = virtualText
    model.mode = mode
    model.buttonWidths = buttons.map { button in
      // The props are the field's, and its buttons take none of them.
      var environment = environment
      environment.nodeProps = nil
      return kind(of: button).width(in: environment)
    }
    model.maxLines = maxLines
    model.topline = topline
    model.followsCursor = followsCursor != false
    model.isNowrap = isNowrap
    model.buttonsInside = environment.kindLooks.editorButtonPlace == .inside
    model.modeAtEnd = environment.kindLooks.editorMode == .lastRow
    return model
  }

  /// Whether the editor takes the key `chord` names for its own work, so a button must not
  /// show it. A disabled editor's buttons show what they show enabled. Enter that sends the
  /// text is not taken in this sense: it does what the button that shows it does.
  private func takes(_ chord: [String]) -> Bool {
    guard let pattern = KeyPattern(chord: chord),
      pattern != KeyPattern(.enter) || onSubmit == nil
    else {
      return false
    }
    var entry = entry
    entry.access = enabledAccess
    // The keys that copy and undo are the text's only at times. A button keeps such a key on
    // show all the time, so it does not move.
    entry.copies = false
    let key = Key(code: pattern.code, modifiers: pattern.modifiers)
    guard !TextEditKeys.historyKeys.contains(where: { $0.key.matches(key) }) else {
      return false
    }
    return entry.event(for: .key(key), state: viewState.entry) != nil
  }

  /// The kind `Button` of `button`, whose key the editor binds.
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
    kind.keys = takes(button.keys) ? [] : button.keys
    kind.role = button.role
    // The button is measured outside the graph, where it takes nothing from around it.
    kind.ownStyle = button.style ?? buttonStyle
    kind.wording = wording
    kind.disabled = disabled == nil ? button.disabled : .yes
    kind.isBusy = button.isBusy
    return kind
  }

  private func view(of button: AttachedButton) -> some View {
    kind(of: button).setting(\.bindsKey, false)
  }
}
