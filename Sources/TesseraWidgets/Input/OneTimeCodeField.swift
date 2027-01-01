@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// A one-time code of fixed length, one cell per character (`otp`): a ring around each
/// cell, one field to a group, or a rule under each.
///
/// The text is the program's. A key or a paste writes it through the binding the code was
/// made with, or calls `onChange(_:)`, and the code draws whatever text the program gives it
/// next. It submits nothing by itself: the program sees the text reach the length and checks
/// it. The code keeps the active cell.
///
/// While the code has focus it takes letters and digits, the keys that move between cells
/// and delete, and a paste, before the program sees them; Enter and Escape are the
/// program's. A width too narrow for its look draws the code on one row.
///
/// A code over a constant binding shows its characters and takes no focus, key, paste or
/// press.
///
/// A masked code is a secret: its text never enters the code's description, which says
/// its dots, and no record of events keeps what was typed into it.
public struct OneTimeCodeField: Disablable, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "otp" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.describedText),
      KindProp("length", \.length),
      KindProp("group", \.group),
      KindProp("cursor", \.cursor),
      KindProp("variant", \.variant),
      KindProp("mask", \.mask),
      KindProp("state", \.state),
      KindProp("hint", \.hint),
      KindProp("disabled", \.disabled),
    ]
  }

  /// What has been entered, each character in a box of its own.
  package var text: String?
  /// The number of cells, from 1 to 12; 6 when `nil`.
  package var length: Int?
  /// The cells to a group, a dash between groups; 3 when `nil`. None, or at least the
  /// length, draws one group.
  package var group: Int?
  /// The active cell.
  package var cursor: OneTimeCodeFieldCursor?
  /// What a cell holding a character draws.
  package var mask: OneTimeCodeFieldMask?
  /// The verdict the cells are ringed as.
  package var state: OneTimeCodeFieldState?
  /// A subdued remark below the boxes.
  package var hint: String?
  /// Whether the binding is constant, so nothing typed could be kept.
  private var isConstant = false
  /// Whether the code is dimmed and inert, and why.
  package var disabled: Disabling?
  /// What the program does with an edited text.
  package var onChange: ((String) -> Void)?
  /// What a press on a cell tells the program: the act `focus` and the cell now active.
  package var onAction: ((_ action: ActionName, _ cell: Int) -> Void)?

  private var style = OneTimeCodeFieldStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  package var viewState = OneTimeCodeFieldViewState(entry: TextEntryState(TextEntry("")))
  package var laidOut: LaidOutGeometry?

  /// The look the code is sent as, `nil` for the default one.
  package var variant: OneTimeCodeFieldVariant? {
    switch style.look {
    case .automatic: nil
    case .cells: .cells
    case .joined: .joined
    case .underline: .underline
    }
  }

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let model = drawn.model(
        in: environment,
        isFocused: environment.isFocused && !drawn.isConstant
          || environment.drawsAsFocused)
      // A reason takes the hint's place: what the code waits for is what matters now.
      let reason = ControlNote(disabled: drawn.disabled)
      // A reason wraps within the cells. A hint keeps its line, save in a row field, where
      // a code that grew with it would move from the value's column.
      ControlNoteLayout(wrapsAtControlWidth: reason != nil || environment.isInRowField) {
        OneTimeCodeFieldCells(model: model)
        if let reason {
          ControlNoteLine(note: reason)
        } else if let hint, !hint.isEmpty {
          TextRows(
            words(
              of: marked(hint, verdict: model.verdict, charset: environment.charset),
              in: environment.styleRoles[drawn.hintRole(verdict: model.verdict)]))
        }
      }
    }
  }

  /// A code of `length` cells holding `text`.
  public init(text: String? = nil, length: Int? = nil) {
    self.text = text
    self.length = length
  }

  /// A code of `length` cells that edits the text of `binding`.
  public init(text binding: Binding<String>, length: Int? = nil) {
    self.init(text: binding.wrappedValue, length: length)
    isConstant = binding.isConstant
    onChange = binding.isConstant ? nil : { binding.wrappedValue = $0 }
  }

  /// This code calling `action` with the text an edit made, after the binding is written
  /// when it has one.
  public func onChange(_ action: @escaping (String) -> Void) -> Self {
    let write = onChange
    return setting(\.onChange) {
      write?($0)
      action($0)
    }
  }

  /// This code calling `action` with `focus` and the active cell, counted from 0, when a
  /// press puts the caret in a cell.
  @_spi(Kinds) public func onAction(
    _ action: @escaping (_ action: ActionName, _ cell: Int) -> Void
  )
    -> Self
  {
    setting(\.onAction, action)
  }

  /// This code with `size` cells to a group, a dash between groups.
  public func group(_ size: Int) -> Self {
    setting(\.group, size)
  }

  /// This code with the active cell at `cell`, counted from 0.
  @_spi(Kinds) public func cursor(_ cell: Int) -> Self {
    setting(\.cursor, .cell(cell))
  }

  /// This code with no active cell.
  @_spi(Kinds) public func withoutCursor() -> Self {
    setting(\.cursor, .absent)
  }

  /// This code drawing the characters typed into it as `mask` says.
  public func mask(_ mask: OneTimeCodeFieldMask) -> Self {
    setting(\.mask, mask)
  }

  /// This code ringed as `state`, or with none when `state` is `nil`.
  public func state(_ state: OneTimeCodeFieldState?) -> Self {
    setting(\.state, state)
  }

  /// This code with `hint` as a quiet line under its cells. `nil` is no hint.
  public func hint(_ hint: String?) -> Self {
    setting(\.hint, hint)
  }

  /// This code dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This code dimmed and inert, with `reason` in italic under its cells, in the hint's
  /// place.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }
}

/// What the node of a code keeps: where the caret is, and the cell the program last gave.
package struct OneTimeCodeFieldViewState: Equatable, Sendable {
  var entry: TextEntryState
  var cursor: OneTimeCodeFieldCursor?
}

// MARK: - The text

extension OneTimeCodeField {
  /// The name of the event a press sends.
  private static let action = "action"
  /// The act of that event.
  private static let focus = "focus"

  private var cellCount: Int { min(max(length ?? 6, 1), 12) }

  private var groupSize: Int {
    let size = group ?? 3
    return size > 0 && size < cellCount ? size : cellCount
  }

  private var isSecret: Bool {
    switch mask {
    case .character, .dot: true
    case .visible?, nil: false
    }
  }

  /// The text as the description says it.
  fileprivate var describedText: String? {
    text.map { TextEntry.described($0, isSecret: isSecret) }
  }

  /// The text and what a person may do to it.
  private var entry: TextEntry {
    var entry = TextEntry(text ?? "")
    entry.rules = TextEditRules(codeLength: cellCount)
    entry.access = disabled != nil ? .disabled : isConstant ? .none : .edits
    entry.isSecret = isSecret
    // A code has no key and no event that shows its secret.
    entry.allowsReveal = false
    return entry
  }

  package var stateDescription: [String: DescriptionValue] {
    var state = viewState
    settle(&state)
    var described: [String: DescriptionValue] = [:]
    described["cursor"] = activeCell(state).map(DescriptionValue.integer)
    described["disabled"] = disabled?.descriptionValue
    return described
  }

  package func makeViewState() -> OneTimeCodeFieldViewState {
    var state = OneTimeCodeFieldViewState(entry: TextEntryState(entry))
    settle(&state)
    return state
  }

  package func reconcile(_ state: inout OneTimeCodeFieldViewState, isFocused: Bool) {
    settle(&state)
    entry.reconcile(&state.entry, isFocused: isFocused)
  }

  /// Takes the program's text, and its cell when it changed since `state` last saw it.
  private func settle(_ state: inout OneTimeCodeFieldViewState) {
    entry.settle(&state.entry)
    guard state.cursor != cursor else {
      return
    }
    state.cursor = cursor
    if case .cell(let cell)? = cursor {
      activate(cell, in: &state)
    }
  }

  private func activate(_ cell: Int, in state: inout OneTimeCodeFieldViewState) {
    // An edit still unanswered no longer says where the caret goes.
    state.entry.sent = nil
    state.entry.edit.activate(cell: max(cell, 0), in: text ?? "", length: cellCount)
  }

  /// Which box typing lands in, or `nil` if the program's cursor says none.
  private func activeCell(_ state: OneTimeCodeFieldViewState) -> Int? {
    cursor == .absent
      ? nil : state.entry.edit.activeCell(in: text ?? "", length: cellCount)
  }
}

// MARK: - Interaction

extension OneTimeCodeField {
  package var takesFocus: Bool { !isConstant }

  package var pointerEvents: PointerInterest { isConstant ? [] : .presses }

  /// A code that nothing can change is still what the field around it names.
  package var isControl: Bool { true }

  package var keyBindings: [KeyDeclaration] {
    entry.keys(in: wording)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.oneTimeCodeFieldStyle
    wording = environment.wording
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    entry.event(for: input, state: viewState.entry)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard disabled == nil, case .press(.left) = pointer.kind else {
      return nil
    }
    let plan = plan(width: pointer.size.columns)
    let filled = min((text ?? "").count, cellCount)
    let cell = min(plan.cell(at: pointer.position) ?? filled, filled, cellCount - 1)
    return DescribedEvent(
      name: Self.action,
      value: .record(["act": .name(Self.focus), "value": .integer(cell)]))
  }

  package func receive(
    _ event: DescribedEvent, state: inout OneTimeCodeFieldViewState
  ) -> EventDisposition {
    guard disabled == nil, !isConstant else {
      return .ignored
    }
    settle(&state)
    if let action = event.action {
      guard action.name == Self.focus, case .integer(let cell)? = action.data else {
        return .ignored
      }
      activate(cell, in: &state)
      onAction?(
        ActionName(Self.focus),
        state.entry.edit.activeCell(in: text ?? "", length: cellCount))
      return .handled
    }
    switch entry.receive(event, state: &state.entry) {
    case .changed(let text):
      onChange?(text)
      return .handled
    case .handled: return .handled
    case .ignored, .submitted: return .ignored
    }
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    guard disabled == nil, !isConstant else {
      return []
    }
    let plan = plan(width: size.columns)
    return (0..<plan.length).map { cell in
      let columns = plan.columns(ofCell: cell)
      return DescribedPart(
        role: "control", label: wording.oneTimeCodeField.cell(cell + 1),
        rect: Rect(
          column: columns.lowerBound, row: 0, columns: columns.count,
          rows: plan.form.rows))
    }
  }
}

// MARK: - Drawing

extension OneTimeCodeField {
  private var look: OneTimeCodeFieldPlan.Form {
    switch style.look {
    case .automatic, .cells: .rings
    case .joined: .joined
    case .underline: .underline
    }
  }

  private func plan(width: Int?) -> OneTimeCodeFieldPlan {
    OneTimeCodeFieldPlan(length: cellCount, group: groupSize, look: look, width: width)
  }

  /// What the cells draw in `environment`.
  private func model(in environment: EnvironmentValues, isFocused: Bool)
    -> OneTimeCodeFieldModel
  {
    var state = viewState
    settle(&state)
    let characters = Array((text ?? "").prefix(cellCount))
    let mark = maskMark(in: environment.charset)
    return OneTimeCodeFieldModel(
      cells: (0..<cellCount).map { cell in
        guard cell < characters.count else {
          return nil
        }
        // A cell is one column wide: a wider character would break its ring.
        return mark
          ?? (cellWidth(of: String(characters[cell])) == 1 ? characters[cell] : "?")
      },
      group: groupSize, look: look, isMasked: mark != nil,
      active: isFocused && disabled == nil ? activeCell(state) : nil,
      verdict: environment.isFieldInvalid ? .error : self.state,
      isDisabled: disabled != nil)
  }

  /// What a cell holding a character draws in its place.
  private func maskMark(in charset: Charset) -> Character? {
    let isAscii = charset == .ascii
    let dot: Character = isAscii ? "*" : "•"
    switch mask {
    case .character(let string):
      guard let mark = string.first, cellWidth(of: String(mark)) == 1,
        !isAscii || mark.isASCII
      else {
        return dot
      }
      return mark
    case .dot: return dot
    case .visible?, nil: return nil
    }
  }

  private func hintRole(verdict: OneTimeCodeFieldState?) -> StyleRole {
    if disabled != nil {
      return .disabled
    }
    switch verdict {
    case .error: return .error
    case .success: return .success
    case nil: return .secondary
    }
  }

  /// `text` with its words in `style` and its blanks unstyled, as the page draws them.
  private func words(of text: String, in style: Style) -> [TextSpan] {
    var spans: [TextSpan] = []
    for character in text {
      let style = character == " " ? Style() : style
      if spans.last?.style == style {
        spans[spans.count - 1].content.append(character)
      } else {
        spans.append(TextSpan(String(character), style: style))
      }
    }
    return spans
  }

  /// `hint` with the mark of `verdict` before it, which says it without color.
  private func marked(_ hint: String, verdict: OneTimeCodeFieldState?, charset: Charset)
    -> String
  {
    guard let verdict else {
      return hint
    }
    let icon: IconName = verdict == .error ? .xmark : .check
    return "\(icon.glyph(in: charset).text) \(hint)"
  }
}
