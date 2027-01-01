@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Puts multiple-choice questions to the user, a single one or several (`questions`).
/// Depending on its look they come one card per step, as chips among the text, or all in a
/// list. The only children it takes are the inputs for answers typed in words.
@_spi(Kinds)
public struct QuestionsControl<Content: View>: InteractiveKind, SizeAwareView,
  StyledView
{
  package static var role: String { "questions" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("step", \.step),
      KindProp("answers", \.answers),
      KindProp("variant", \.variant),
      KindProp("hint", \.hint),
      KindProp("submit", \.submit),
    ]
  }

  /// The questions, in order.
  public var items: [QuestionsControlItem] = []
  /// The index of the current question.
  public var step: Int?
  /// The answers so far, by question, in the order of the question ids.
  public var answers: [QuestionsControlResponse] = []
  /// The inline look's hint line.
  public var hint: String?
  /// The last step's submit label.
  public var submit: String?
  private var style = QuestionsStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  private var onAction: ((ActionName, String) -> Void)?
  private var onChange: ((String, QuestionsControlAnswer?) -> Void)?
  private var onSelect: ((String) -> Void)?
  private var onSubmit: (([String: QuestionsControlAnswer]) -> Void)?
  /// Whether ``answers``, ``step`` and the written texts are bindings of the program.
  package var isBound = false
  /// Called with the number of the question a person goes to.
  package var onStep: ((Int) -> Void)?
  private let content: Content

  package var viewState = QuestionsViewState()
  package var laidOut: LaidOutGeometry?

  package var variant: QuestionsVariant? {
    style.variant
  }

  private var look: QuestionsVariant {
    style.variant ?? .steps
  }

  public var body: some View {
    EnvironmentReader { environment in
      let inputs = writtenInputs(in: environment)
      let sheet = sheet(
        inputs: Set(inputs.keys), hovered: environment.hoveredPart,
        isFocused: environment.isFocused)
      let shown = viewState.model.shownIndex.map { items[$0] }
      let hosted = shown.flatMap { question in
        viewState.entries[question.id].map {
          HostedTextEntry(state: $0, placeholder: question.other?.placeholder)
        }
      }
      QuestionsLayout(sheet: sheet, environment: environment) {
        QuestionsCells(sheet: sheet)
        QuestionsInputs(
          content: content, shown: shown?.id, hosted: hosted,
          isFocused: environment.isFocused && viewState.model.cursor == .written)
      }
    }
  }

  /// A questionnaire of `items` at question `step`, with `answers` by question id, a
  /// `hint` line and a `submit` label, holding the input views `content`.
  public init(
    items: [QuestionsControlItem] = [],
    step: Int? = nil,
    answers: [String: QuestionsControlAnswer] = [:],
    hint: String? = nil,
    submit: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.items = items
    self.step = step
    self.answers = answers.sorted { $0.key < $1.key }
      .map { QuestionsControlResponse(question: $0.key, answer: $0.value) }
    self.hint = hint
    self.submit = submit
    self.content = content()
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.questionsStyle
    wording = environment.wording
  }

  /// This questionnaire calling `action` when a reader uses Next, Back or Skip, with that
  /// act (`next`, `back` or `skip`) and the id of the question they left.
  public func onAction(_ action: @escaping (_ action: ActionName, _ item: String) -> Void)
    -> Self
  {
    setting(\.onAction, action)
  }

  /// This questionnaire calling `action` with a question's id and its new answer when a
  /// reader picks a choice, ticks or clears one, or takes the only pick back. The answer
  /// is `nil` when that leaves none. What a reader writes in a line is told by that line's
  /// `Input`, through its own `onChange`.
  public func onChange(
    _ action: @escaping (_ item: String, _ value: QuestionsControlAnswer?) -> Void
  ) -> Self {
    setting(\.onChange, action)
  }

  /// This questionnaire calling `action` with the id of the question a reader opens in the
  /// list look.
  public func onSelect(_ action: @escaping (_ item: String) -> Void) -> Self {
    setting(\.onSelect, action)
  }

  /// This questionnaire calling `action` when a reader sends it with every required question
  /// answered, with every answer there is by its question's id. It is the `action` event's
  /// `submit` act, which carries the answers where the others carry a question.
  public func onSubmit(
    _ action: @escaping (_ value: [String: QuestionsControlAnswer]) -> Void
  ) -> Self {
    setting(\.onSubmit, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    if let action = event.action {
      return receive(action)
    }
    switch (event.name, event.value) {
    case ("change", .record(let fields)?):
      let answer = fields["value"].flatMap(QuestionsControlAnswer.init(carried:))
      // No value is no answer, unlike one that cannot be read.
      guard let onChange, case .string(let item)? = fields["item"], asks(item),
        answer != nil || fields["value"] == nil
      else {
        return .ignored
      }
      // A surface that draws the questions reports the last tick gone as an empty list.
      onChange(item, answer == .many([]) ? nil : answer)
    case ("select", .string(let item)?):
      guard onSelect != nil || onStep != nil,
        let index = items.firstIndex(where: { $0.id == item })
      else {
        return .ignored
      }
      onStep?(index)
      onSelect?(item)
    default:
      return .ignored
    }
    return .handled
  }

  /// Runs the act that sends the questions, or one that leaves a question.
  private func receive(_ action: DescribedAction) -> EventDisposition {
    switch action.name {
    case "submit":
      // An answer that cannot be read would make the rest look like the whole of them.
      guard let onSubmit, case .record(let carried)? = action.data else {
        return .ignored
      }
      var answers: [String: QuestionsControlAnswer] = [:]
      for (item, value) in carried {
        guard let answer = QuestionsControlAnswer(carried: value) else {
          return .ignored
        }
        if asks(item) {
          answers[item] = answer
        }
      }
      onSubmit(answers)
    case "back", "next", "skip":
      guard onAction != nil || onStep != nil, let item = action.item,
        let index = items.firstIndex(where: { $0.id == item })
      else {
        return .ignored
      }
      let target = action.name == "back" ? index - 1 : index + 1
      if items.indices.contains(target) {
        onStep?(target)
      }
      onAction?(ActionName(action.name), item)
    default:
      return .ignored
    }
    return .handled
  }

  /// Whether `item` is the id of one of the questions.
  private func asks(_ item: String) -> Bool {
    items.contains { $0.id == item }
  }
}

extension QuestionsControl where Content == EmptyView {
  /// A questionnaire of `items` at question `step`, with `answers` by question id, a
  /// `hint` line and a `submit` label, holding no input views.
  @_spi(Kinds) public init(
    items: [QuestionsControlItem] = [],
    step: Int? = nil,
    answers: [String: QuestionsControlAnswer] = [:],
    hint: String? = nil,
    submit: String? = nil
  ) {
    self.init(
      items: items,
      step: step,
      answers: answers,
      hint: hint,
      submit: submit
    ) {}
  }
}

extension QuestionsControlAnswer {
  /// The answer an event carries: a string, or with `multi` a list of them.
  fileprivate init?(carried value: DescriptionValue) {
    switch value {
    case .string(let value):
      self = .one(value)
    case .list(let values):
      var strings: [String] = []
      for value in values {
        guard case .string(let text) = value else {
          return nil
        }
        strings.append(text)
      }
      self = .many(strings)
    default:
      return nil
    }
  }
}

// MARK: - State

/// What a ``QuestionsControl`` keeps between frames: its picks and cursor, and the editing of
/// each written answer, by the question's id.
package struct QuestionsViewState: Equatable, Sendable {
  var model = QuestionsState()
  var entries: [String: TextEntryState] = [:]
}

/// The input of one question's written answer, with the environment it stands in.
private struct WrittenInput {
  var input: Input
  var environment: EnvironmentValues
}

/// The question whose written answer `child` is the input of, when it is one: an input
/// whose id is the question's id with `.other` after it.
private func written(
  _ child: _ViewChild
) -> (question: String, input: WrittenInput)? {
  var current = child
  var name: String?
  while true {
    if case .explicit(let id) = current.slot {
      name = String(describing: id)
    }
    var input = current.view as? Input
    var first: _ViewChild?
    if input == nil, let structural = current.view as? any _StructuralView {
      structural._visitChildren(
        in: current.environment, environmentOverrides: current.environmentOverrides
      ) { child in
        if first == nil {
          first = child
        }
      }
    }
    if let first {
      current = first
      continue
    }
    input = input ?? current.view.heldKind as? Input
    let suffix = ".other"
    guard let input, let name, name.hasSuffix(suffix) else {
      return nil
    }
    return (
      String(name.dropLast(suffix.count)),
      WrittenInput(input: input, environment: current.environment)
    )
  }
}

extension QuestionsControl {
  private var environment: EnvironmentValues {
    laidOut?.environment ?? EnvironmentValues()
  }

  package var takesFocus: Bool {
    !items.isEmpty
  }

  package var pointerEvents: PointerInterest {
    items.isEmpty ? [] : [.hover, .presses]
  }

  package var stateDescription: [String: DescriptionValue] {
    viewState.model.shownIndex.map { ["step": .integer($0)] } ?? [:]
  }

  private func writtenInputs(in environment: EnvironmentValues) -> [String: WrittenInput]
  {
    var inputs: [String: WrittenInput] = [:]
    visitEachChild(of: content, in: environment, environmentOverrides: []) { child in
      if let (question, input) = written(child) {
        inputs[question] = input
      }
    }
    return inputs
  }

  private func sheet(
    inputs: Set<String>, hovered: Int?, isFocused: Bool
  ) -> QuestionsSheet {
    QuestionsSheet(
      items: items, model: viewState.model, look: look, hint: hint, submit: submit,
      isFocused: isFocused, hovered: hovered, canSubmit: onSubmit != nil,
      inputs: inputs)
  }

  private func figures(width: Int, in environment: EnvironmentValues) -> QuestionsFigures
  {
    QuestionsFigures(
      sheet(inputs: [], hovered: nil, isFocused: false), width: width, in: environment)
  }

  /// The input of the question `id` as it stands on a line of `rect`, holding `entry`.
  private func hosted(
    _ written: WrittenInput, at rect: Rect, entry: TextEntryState?
  ) -> Input {
    var input = written.input
    input.takeStyle(from: written.environment)
    var geometry = LaidOutGeometry(
      size: TerminalSize(columns: rect.size.columns, rows: 1),
      visible: Rect(column: 0, row: 0, columns: rect.size.columns, rows: 1),
      charset: written.environment.charset)
    geometry.environment = written.environment
    input.laidOut = geometry
    input.viewState = entry ?? input.makeViewState()
    return input
  }

  package func reconcile(_ state: inout QuestionsViewState, isFocused: Bool) {
    reconcile(&state, isFocused: isFocused, in: environment)
  }

  package func reconcile(
    _ state: inout QuestionsViewState, isFocused: Bool,
    in environment: EnvironmentValues
  ) {
    let inputs = writtenInputs(in: environment)
    state.entries = state.entries.filter { inputs[$0.key] != nil }
    var lines: [String: String] = [:]
    // The lines whose caret or selection the program set in this pass.
    var placed: Set<String> = []
    let width = laidOut?.size.columns ?? 0
    for (id, written) in inputs {
      let isWriting =
        isFocused && state.model.cursor == .written
        && state.model.shownIndex.map { items.indices.contains($0) && items[$0].id == id }
          == true
      let last = state.entries[id]?.given
      var entry = state.entries[id] ?? written.input.makeViewState()
      var input = written.input
      input.takeStyle(from: written.environment)
      input.reconcile(&entry, isFocused: isWriting)
      if entry.given.cursor != last?.cursor || entry.given.anchor != last?.anchor {
        placed.insert(id)
      }
      state.entries[id] = entry
      lines[id] = entry.text
    }
    let writingIn = state.model.writingIn
    state.model.reconcile(
      variant: style.variant, items: items, answers: answers, step: step, lines: lines,
      canSubmit: onSubmit != nil, isBound: isBound)
    let entered = state.model.writingIn
    if entered != writingIn, !placed.contains(entered ?? "") {
      moveCaretToEnd(&state)
    }
    // The line's width decides what part of a long text shows.
    guard width > 0 else {
      return
    }
    var sheet = sheet(inputs: Set(inputs.keys), hovered: nil, isFocused: isFocused)
    sheet.model = state.model
    let figures = QuestionsFigures(sheet, width: width, in: environment)
    guard let line = figures.line, let id = figures.lineQuestion,
      let written = inputs[id], var entry = state.entries[id]
    else {
      return
    }
    hosted(written, at: line, entry: entry).reconcile(
      &entry, isFocused: isFocused && state.model.cursor == .written)
    state.entries[id] = entry
  }
}

// MARK: - Keys

/// The keys of a questionnaire, as their events name them; a digit is named by itself.
private let questionsKeys: [(name: String, code: KeyCode)] = [
  ("down", .down),
  ("enter", .enter),
  ("left", .left),
  ("pagedown", .pageDown),
  ("pageup", .pageUp),
  ("right", .right),
  ("space", .character(" ")),
  ("up", .up),
]

extension QuestionsControl {
  package var keyBindings: [KeyDeclaration] {
    guard let index = viewState.model.shownIndex, items.indices.contains(index) else {
      return []
    }
    let question = items[index]
    let isLast = look == .list || index == items.count - 1
    func declare(
      _ name: String, _ label: String, priority: KeyLegendPriority = .standard,
      isListed: Bool = true
    ) -> KeyDeclaration? {
      Self.key(named: name, isRepeat: false).map {
        KeyDeclaration(
          KeyPattern($0.code), label: label,
          event: Self.keyEvent(name, isRepeat: false), priority: priority,
          isListed: isListed, actsOnce: name == "enter" || name == "space")
      }
    }
    var keys: [KeyDeclaration?] = []
    let isWriting = viewState.model.cursor == .written
    if !isWriting, !question.choices.isEmpty {
      let spaceLabel =
        if question.multi == true {
          wording.legend.tick
        } else if viewState.model.offersTakeBack(question) {
          wording.legend.takeBack
        } else {
          wording.legend.choose
        }
      let arrows: [(name: String, code: KeyCode)] = [
        ("down", .down), ("up", .up), ("left", .left), ("right", .right),
      ]
      // With several answers an arrow only moves; with one it picks on the way.
      let arrowLabel =
        question.multi == true ? wording.legend.move : wording.legend.choose
      keys += arrows.flatMap { arrow in
        RowKeys.declarations(
          arrow.code, label: arrowLabel,
          event: Self.keyEvent(arrow.name, isRepeat: false), priority: 545,
          isListed: arrow.code == .down)
      }
      // A narrow legend says how to choose: Space where it alone ticks, else the arrow.
      keys.append(
        declare("space", spaceLabel, priority: question.multi == true ? 546 : 544))
    }
    // Up is the way out of the written answer.
    if isWriting, !question.choices.isEmpty {
      keys.append(declare("up", wording.legend.choices, priority: 510))
    }
    let goOnLabel = isLast ? wording.legend.submit : wording.legend.nextQuestion
    let picks = viewState.model.pickedByEnter(question) != nil
    // Before the last question, Enter does nothing while a required answer is missing.
    // On the last question, and in a list, going on sends the answers.
    if picks || !isLast || onSubmit != nil {
      keys.append(
        declare(
          "enter", picks ? wording.legend.choose : goOnLabel, priority: 550,
          isListed: picks || isLast || viewState.model.canGoOn))
    }
    // In the written answer the brackets are text, so the legend names the page keys.
    func declareTurn(
      _ bracket: String, or pageKey: String, _ label: String,
      priority: KeyLegendPriority = .standard,
      isListed: Bool = true
    ) {
      if !isWriting {
        keys.append(declare(bracket, label, isListed: isListed))
      }
      keys.append(
        declare(pageKey, label, priority: priority, isListed: isListed && isWriting))
    }
    if index > 0 {
      // A narrow legend drops it before the rest, its button naming the key.
      declareTurn(
        "[", or: "pageup", wording.legend.back, priority: isWriting ? 490 : .standard)
    }
    if viewState.model.offersSkip(question) {
      declareTurn("]", or: "pagedown", wording.legend.skip)
    } else if index < items.count - 1 {
      // A required question takes the key while it waits, and goes nowhere.
      declareTurn(
        "]", or: "pagedown", wording.legend.nextQuestion,
        isListed: look == .list || viewState.model.canGoOn)
    }
    return keys.compactMap(\.self)
  }

  private static func keyEvent(_ name: String, isRepeat: Bool) -> DescribedEvent {
    DescribedEvent(name: "key", value: .list([.string(name), .bool(isRepeat)]))
  }

  private static func key(named name: String, isRepeat: Bool) -> Key? {
    let code =
      questionsKeys.first { $0.name == name }?.code
      ?? (name.count == 1 ? name.first.map(KeyCode.character) : nil)
    return code.map { Key(code: $0, kind: isRepeat ? .repeat : .press) }
  }

  /// The event the written answer's input sends for `input`, told apart as its own.
  private func writtenEvent(for input: InputEvent) -> DescribedEvent? {
    guard let index = viewState.model.shownIndex, items.indices.contains(index),
      let written = writtenInputs(in: environment)[items[index].id]
    else {
      return nil
    }
    let id = items[index].id
    var copy = written.input
    copy.takeStyle(from: written.environment)
    copy.viewState = viewState.entries[id] ?? copy.makeViewState()
    return copy.describedEvent(for: input)?.asWritten
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    switch input {
    case .key(let key):
      // The line hears its keys come up too.
      if key.kind == .release {
        return viewState.model.cursor == .written ? writtenEvent(for: input) : nil
      }
      var model = viewState.model
      switch model.press(key, isOnFirstLine: true, isOnLastLine: true) {
      case .line:
        return writtenEvent(for: input)
      case .passed:
        return nil
      case .taken:
        let name =
          questionsKeys.first { $0.code == key.code }?.name
          ?? {
            guard case .character(let digit) = key.code else {
              return nil
            }
            return String(digit)
          }()
        return name.map { Self.keyEvent($0, isRepeat: key.kind == .repeat) }
      }
    case .paste:
      return viewState.model.cursor == .written ? writtenEvent(for: input) : nil
    default:
      return nil
    }
  }
}

// MARK: - Pointer

extension QuestionsTarget {
  fileprivate var event: DescribedEvent {
    let value: [DescriptionValue]
    switch self {
    case .back: value = [.string("back")]
    case .choice(let choice): value = [.string("choice"), .string(choice)]
    case .line: value = [.string("line")]
    case .next: value = [.string("next")]
    case .skip: value = [.string("skip")]
    case .step(let number): value = [.string("step"), .integer(number)]
    }
    return DescribedEvent(name: "click", value: .list(value))
  }

  fileprivate init?(event values: [DescriptionValue]) {
    switch (values.first, values.dropFirst().first) {
    case (.string("back")?, _): self = .back
    case (.string("choice")?, .string(let value)?): self = .choice(value)
    case (.string("line")?, _): self = .line
    case (.string("next")?, _): self = .next
    case (.string("skip")?, _): self = .skip
    case (.string("step")?, .integer(let number)?): self = .step(number)
    default: return nil
    }
  }

  /// Does what a click on this target does.
  fileprivate func click(_ model: inout QuestionsState) -> QuestionsResponse {
    switch self {
    case .back: model.clickBack()
    case .choice(let value): model.clickChoice(value)
    case .line: model.clickLine()
    case .next: model.clickNext()
    case .skip: model.clickSkip()
    case .step(let number): model.clickStep(number)
    }
  }
}

extension QuestionsControl {
  /// The event the written answer's input sends for `pointer`, over the line at `rect`.
  private func writtenEvent(
    for pointer: PointerEvent, on rect: Rect, question: String
  ) -> DescribedEvent? {
    guard let written = writtenInputs(in: pointer.environment)[question] else {
      return nil
    }
    var moved = pointer
    moved.position = TerminalPosition(
      column: pointer.position.column - rect.origin.column,
      row: pointer.position.row - rect.origin.row)
    moved.size = rect.size
    moved.environment = written.environment
    moved.pressEvent = pointer.pressEvent?.writtenInput
    let input = hosted(written, at: rect, entry: viewState.entries[question])
    return input.describedEvent(for: moved)?.asWritten
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let figures = figures(width: pointer.size.columns, in: pointer.environment)
    if let line = figures.line, let question = figures.lineQuestion {
      switch pointer.kind {
      case .press(.left) where line.contains(pointer.position):
        return writtenEvent(for: pointer, on: line, question: question)
          ?? QuestionsTarget.line.event
      case .drag(.left), .release:
        // A drag over the line's text stays the line's wherever it goes.
        guard pointer.pressEvent?.writtenInput != nil else {
          return nil
        }
        return writtenEvent(for: pointer, on: line, question: question)
      default:
        break
      }
    }
    guard case .press(.left) = pointer.kind,
      let area = figures.areas.first(where: { $0.rect.contains(pointer.position) })
    else {
      return nil
    }
    var model = viewState.model
    return area.target.click(&model) == .passed ? nil : area.target.event
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let figures = figures(width: pointer.size.columns, in: pointer.environment)
    let buttons = figures.areas.filter(\.target.isButton)
    guard let index = buttons.firstIndex(where: { $0.rect.contains(pointer.position) })
    else {
      return nil
    }
    var model = viewState.model
    return buttons[index].target.click(&model) == .passed ? nil : index
  }

  package func describedParts(
    in size: TerminalSize, charset: Charset
  ) -> [DescribedPart] {
    var environment = environment
    environment.charset = charset
    return figures(width: size.columns, in: environment).areas.map { area in
      let role =
        switch area.target {
        case .back, .next, .skip: "button"
        case .choice: "choice"
        case .line: "answer"
        case .step: "question"
        }
      return DescribedPart(role: role, label: area.name, rect: area.rect)
    }
  }
}

// MARK: - Scrolling

extension QuestionsControl {
  /// The choice or the line the cursor is on, for the scroll views around.
  package var revealRect: Rect? {
    guard let laidOut, let cursor = viewState.model.cursor else {
      return nil
    }
    let target: QuestionsTarget =
      switch cursor {
      case .choice(let value): .choice(value)
      case .written: .line
      }
    let figures = figures(width: laidOut.size.columns, in: laidOut.environment)
    return figures.areas.first { $0.target == target }?.rect
  }
}

// MARK: - Effects

extension QuestionsControl {
  package func receive(
    _ event: DescribedEvent, state: inout QuestionsViewState,
    asking host: inout HostRequests
  ) -> EventDisposition {
    // The line's own events may ask the terminal for the clipboard.
    if let inner = event.writtenInput {
      return receiveWritten(inner, state: &state) { input, event, entry in
        input.receive(event, state: &entry, asking: &host)
      }
    }
    return receive(event, state: &state)
  }

  package func receive(
    _ event: DescribedEvent, state: inout QuestionsViewState
  ) -> EventDisposition {
    if let inner = event.writtenInput {
      return receiveWritten(inner, state: &state) { input, event, entry in
        input.receive(event, state: &entry)
      }
    }
    let response: QuestionsResponse
    let writingIn = state.model.writingIn
    switch (event.name, event.value) {
    case ("click", .list(let values)?):
      guard let target = QuestionsTarget(event: values) else {
        return .ignored
      }
      response = target.click(&state.model)
    case ("key", .list(let values)?):
      guard values.count == 2, case .string(let name) = values[0],
        case .bool(let isRepeat) = values[1],
        let key = Self.key(named: name, isRepeat: isRepeat)
      else {
        return .ignored
      }
      response = state.model.press(key, isOnFirstLine: true, isOnLastLine: true)
    default:
      return receive(event)
    }
    if state.model.writingIn != writingIn {
      moveCaretToEnd(&state)
    }
    switch response {
    case .line: return .handled
    case .passed: return .ignored
    case .taken(let told):
      if let told {
        _ = receive(told.described)
      }
      return .handled
    }
  }

  /// Puts the caret after the text of the line the cursor is in, when it is in one.
  private func moveCaretToEnd(_ state: inout QuestionsViewState) {
    guard let id = state.model.writingIn, var entry = state.entries[id] else {
      return
    }
    let end = entry.text.utf8.count
    entry.edit.select(anchor: end, cursor: end, in: entry.text)
    state.entries[id] = entry
  }

  /// Gives the shown question's input its own event, and counts what it changes as
  /// writing.
  private func receiveWritten(
    _ event: DescribedEvent, state: inout QuestionsViewState,
    by send: (Input, DescribedEvent, inout TextEntryState) -> EventDisposition
  ) -> EventDisposition {
    guard let index = state.model.shownIndex, items.indices.contains(index) else {
      return .ignored
    }
    let id = items[index].id
    let writingIn = state.model.writingIn
    guard let written = writtenInputs(in: environment)[id],
      state.model.clickLine() == .line
    else {
      return .ignored
    }
    if state.model.writingIn != writingIn {
      moveCaretToEnd(&state)
    }
    var wrote: String?
    var input = written.input
    input.takeStyle(from: written.environment)
    var geometry = laidOut
    geometry?.environment = written.environment
    if let line = figures(width: laidOut?.size.columns ?? 0, in: environment).line {
      geometry?.size = TerminalSize(columns: line.size.columns, rows: 1)
      geometry?.visible = Rect(column: 0, row: 0, columns: line.size.columns, rows: 1)
    }
    input.laidOut = geometry
    let tell = input.onChange
    input.onChange = { text in
      wrote = text
      tell?(text)
    }
    var entry = state.entries[id] ?? input.makeViewState()
    let disposition = send(input, event, &entry)
    state.entries[id] = entry
    if let wrote {
      state.model.write(wrote, to: id)
    }
    return disposition
  }
}

// MARK: - Parts

private enum QuestionsInputKey: LayoutValueKey {
  static let defaultValue = false
}

/// The cells of a questionnaire but for the text in its line.
private struct QuestionsCells: LeafView {
  var sheet: QuestionsSheet

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let figures = QuestionsFigures(
      sheet, width: region.bounds.size.columns, in: environment)
    for run in figures.runs where run.row < region.bounds.size.rows {
      let position = TerminalPosition(column: run.column, row: run.row)
      // Only a fill, reverse video or a line under the text shows in a blank cell; between
      // the other words, what is behind the questions stays.
      let fillsBlanks =
        run.style.background != .default || run.style.attributes.contains(.reverse)
        || run.style.underlineStyle != .none
      if fillsBlanks {
        region.write(run.text, at: position, style: run.style)
      } else {
        region.writeWords(run.text, at: position, style: run.style)
      }
    }
  }
}

private let writtenPrefix = "written."

extension DescribedEvent {
  /// This event of a written answer's input, as the questions send it.
  fileprivate var asWritten: DescribedEvent {
    DescribedEvent(name: writtenPrefix + name, value: value)
  }

  /// The input's own event, nil for an event of the questions themselves.
  fileprivate var writtenInput: DescribedEvent? {
    guard name.hasPrefix(writtenPrefix) else {
      return nil
    }
    return DescribedEvent(
      name: String(name.dropFirst(writtenPrefix.count)), value: value)
  }
}

/// The program's inputs, each held still: the one of the shown question draws the text the
/// questions keep for it.
private struct QuestionsInputs<Content: View>: View, _SlotMarker, _ViewList {
  typealias Body = Never

  var content: Content
  var shown: String?
  var hosted: HostedTextEntry?
  var isFocused: Bool
  var name: String? { nil }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visitEachChild(
      of: content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      let isShown = shown != nil && written(child)?.question == shown
      var input = _ViewChild(
        slot: child.slot, view: still(child.view, isShown: isShown),
        environment: child.environment,
        environmentOverrides: child.environmentOverrides)
      input.environment.isFocused = false
      input.environment.drawsAsFocused = isShown && isFocused
      input.environment.hostedTextEntry = isShown ? hosted : nil
      input.environmentOverrides += [
        .keyPath(\EnvironmentValues.drawsAsFocused),
        .keyPath(\EnvironmentValues.hostedTextEntry),
        .keyPath(\EnvironmentValues.isFocused),
      ]
      visit(input)
    }
  }

  private func still<Child: View>(_ child: Child, isShown: Bool) -> any View {
    child.inert().layoutValue(key: QuestionsInputKey.self, value: isShown)
  }
}

private struct QuestionsLayout: Layout {
  var sheet: QuestionsSheet
  var environment: EnvironmentValues

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let figures = QuestionsFigures(sheet, width: proposal.width ?? 80, in: environment)
    return TerminalSize(
      columns: proposal.width ?? figures.columns, rows: figures.rows)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let cells = subviews.first else {
      return
    }
    cells.place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows))
    let line = QuestionsFigures(sheet, width: bounds.size.columns, in: environment).line
    for input in subviews.dropFirst() {
      // Left unplaced, the line of a question out of sight takes no cell and no press.
      guard input[QuestionsInputKey.self], let line else {
        continue
      }
      input.place(
        at: TerminalPosition(
          column: bounds.origin.column + line.origin.column,
          row: bounds.origin.row + line.origin.row),
        proposal: ProposedSize(width: line.size.columns, height: line.size.rows))
    }
  }
}
