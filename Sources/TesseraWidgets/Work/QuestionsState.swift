import TesseraCore
import TesseraTerminalInput

// MARK: - State

/// What a ``QuestionsControl`` keeps between frames: the choices a person picked, the question
/// shown, and the cursor in it.
///
/// Nothing here depends on how a choice is drawn: `↓`, `→`, `j` and `l` do the same, as do
/// `↑`, `←`, `h` and `k`.
package struct QuestionsState: Equatable, Sendable {
  // What the program last said.
  private var variant = QuestionsVariant.steps
  private var canSubmit = true
  /// Whether the answers and the written texts are the program's bindings, which then say
  /// all there is: nothing picked is remembered over them, and an answer is picks or text.
  package private(set) var isBound = false
  private var items: [QuestionsControlItem] = []
  private var answers: [String: QuestionsControlAnswer] = [:]
  private var step: Int?
  /// The text in each written answer's line, by the question's id: the program's, or what
  /// a person wrote since.
  private var lines: [String: String] = [:]

  /// The choices a person left picked, by the question's id, over the program's answer
  /// until it answers with its own. Where one answer holds, none means that the written
  /// one counts.
  private var picks: [String: [String]] = [:]
  /// The answers told of and not had back, by the question's id: what was picked or
  /// written, and nothing for a pick taken back.
  private var asked: [String: Unanswered<Set<String>>] = [:]
  /// The number of the question to show, which may be past the questions there are so far.
  private var position = 0
  /// The questions a person went to, by number, that the program has not answered with.
  private var askedStep = Unanswered<Int>()
  /// Where a key, a click or writing put the cursor in the shown question.
  private var movedCursor: QuestionsCursor?
  /// The key that moved the cursor into the written answer, whose repeats are not typed.
  private var enteringKey: KeyCode?

  package init() {}

  private static func isBlank(_ text: String) -> Bool {
    text.allSatisfy(\.isWhitespace)
  }

  /// What tells `answer` from another one. A program may give an answer back in another
  /// order or with the blanks around its text gone, and it is still the same.
  private static func identity(of answer: QuestionsControlAnswer?) -> Set<String> {
    var values: Set<String> = []
    for value in answer?.values ?? [] {
      guard let start = value.firstIndex(where: { !$0.isWhitespace }),
        let end = value.lastIndex(where: { !$0.isWhitespace })
      else {
        continue
      }
      values.insert(String(value[start...end]))
    }
    return values
  }

  /// Takes in what the program now says. `lines` holds the text of each written answer's
  /// line there is, by the question's id; without a line, the text is the one `answers`
  /// holds. A text that differs is the program's doing: ``write(_:to:)`` tells of a
  /// person's.
  package mutating func reconcile(
    variant: QuestionsVariant?,
    items: [QuestionsControlItem],
    answers responses: [QuestionsControlResponse],
    step: Int?,
    lines: [String: String],
    canSubmit: Bool = true,
    isBound: Bool = false
  ) {
    let shownID = shown?.id
    // A choice's name may be another choice's after the choices move; its tag is not.
    var cursorKey: ValueKey?
    if case .choice(let value) = movedCursor {
      cursorKey = shown?.choices.first { $0.value == value }?.key
    }
    let answers = Dictionary(
      responses.map { ($0.question, $0.answer) }
    ) { _, last in last }
    // Only an answer the person never told of takes the place of what they did.
    var own: Set<String> = []
    for id in Set(self.answers.keys).union(answers.keys)
    where answers[id] != self.answers[id] {
      let identity = Self.identity(of: answers[id])
      if identity != Self.identity(of: self.answers[id]),
        asked[id]?.answers(identity) != true
      {
        own.insert(id)
      }
    }
    let ids = Set(items.map(\.id))
    picks = picks.filter { id, _ in ids.contains(id) && !own.contains(id) }
    asked = asked.filter { id, _ in ids.contains(id) }
    if isBound {
      // Only that a person took a pick back, or wrote in its place, is nowhere else.
      picks = picks.filter { id, picked in
        guard picked.isEmpty, let question = items.first(where: { $0.id == id }) else {
          return false
        }
        let answered = answers[id]?.values ?? []
        return !question.choices.contains { answered.contains($0.value) }
      }
      asked = [:]
    }
    self.isBound = isBound
    self.variant = variant ?? .steps
    self.canSubmit = canSubmit
    position = followedPosition(in: items)
    // The program's old number comes again after each action, and answers nothing.
    if let step, isBound || (step != self.step && !askedStep.answers(step)) {
      position = step
    }
    self.items = items
    self.answers = answers
    self.step = step
    self.lines = lines
    if let cursorKey {
      movedCursor = shown?.choices.first { $0.key == cursorKey }.map { .choice($0.value) }
    }
    if shown?.id != shownID || !holds(movedCursor) {
      movedCursor = nil
    }
  }

  /// Where the shown question is in `items`, or its number when it is gone. A number past
  /// the questions there were waits for its question to arrive.
  private func followedPosition(in items: [QuestionsControlItem]) -> Int {
    guard let id = shown?.id, position < self.items.count, !items.isEmpty else {
      return position
    }
    if items.indices.contains(position), items[position].id == id {
      return position
    }
    return items.firstIndex { $0.id == id } ?? min(position, items.count - 1)
  }

  /// Takes in that a person wrote, so that their line for the question `id` now reads
  /// `text`. Call it when the line's own edit happens, before the program answers.
  package mutating func write(_ text: String, to id: String) {
    guard let question = items.first(where: { $0.id == id }), question.other != nil else {
      return
    }
    lines[id] = text
    // A key that typed this was pressed afresh, so its repeats are typed too.
    enteringKey = nil
    if shown?.id == id {
      movedCursor = .written
    }
    if question.multi != true {
      // An emptied line leaves a choice as it is, and is not noted as an answer: a program
      // that later drops its answer would look as if it gave that one back.
      guard !Self.isBlank(text) else {
        return
      }
      picks[id] = []
    }
    ask(answer(of: question), for: id)
  }

  /// Keeps `answer`, which the program is told of, until it comes back.
  private mutating func ask(_ answer: QuestionsControlAnswer?, for id: String) {
    asked[id, default: Unanswered()].ask(Self.identity(of: answer))
  }
}

/// Where the cursor of a questionnaire is in its question.
package enum QuestionsCursor: Equatable, Sendable {
  /// On the choice with this value.
  case choice(String)
  /// In the line of the written answer.
  case written
}

// MARK: - Reading

extension QuestionsState {
  /// The number of the question shown, from 0; `nil` without questions.
  package var shownIndex: Int? {
    items.isEmpty ? nil : min(max(position, 0), items.count - 1)
  }

  private var shown: QuestionsControlItem? {
    shownIndex.map { items[$0] }
  }

  /// Whether a click on `Next` or `Submit` does anything, so whether the button is on.
  package var canGoOn: Bool {
    guard let index = shownIndex else {
      return false
    }
    return isSubmit(index) ? !items.contains(where: isWaiting) : !isWaiting(items[index])
  }

  /// Where the cursor is: where it was put, else on the chosen answer, else on the first
  /// choice.
  package var cursor: QuestionsCursor? {
    if let movedCursor {
      return movedCursor
    }
    guard let question = shown else {
      return nil
    }
    if let value = ticks(of: question).first {
      return .choice(value)
    }
    if question.multi != true, countedText(of: question) != nil {
      return .written
    }
    return question.choices.first.map { .choice($0.value) }
      ?? (question.other == nil ? nil : .written)
  }

  /// The id of the question whose written answer the cursor is in, when it is in one.
  package var writingIn: String? {
    cursor == .written ? shown?.id : nil
  }

  /// The answer to `question` as it now counts, `nil` without one: the ticked choices and
  /// then the written text with `multi`, else one of the two.
  package func answer(of question: QuestionsControlItem) -> QuestionsControlAnswer? {
    let ticks = ticks(of: question)
    guard question.multi == true else {
      return (ticks.first ?? countedText(of: question)).map(QuestionsControlAnswer.one)
    }
    let values = countedText(of: question).map { ticks + [$0] } ?? ticks
    return values.isEmpty ? nil : .many(values)
  }

  /// The values of the choices of `question` that are picked, each once and in the order of
  /// the choices: at most one where one answer holds.
  package func ticks(of question: QuestionsControlItem) -> [String] {
    let picked = Set(picks[question.id] ?? answers[question.id]?.values ?? [])
    guard !picked.isEmpty else {
      return []
    }
    var ticks: [String] = []
    var seen: Set<String> = []
    for choice in question.choices
    where picked.contains(choice.value) && seen.insert(choice.value).inserted {
      ticks.append(choice.value)
      if question.multi != true {
        break
      }
    }
    return ticks
  }

  /// Whether `question` shows a written text that is no part of its answer: a choice was
  /// picked where one answer holds.
  package func isTextSetAside(of question: QuestionsControlItem) -> Bool {
    text(of: question) != nil && question.multi != true && !ticks(of: question).isEmpty
  }

  /// The text written for `question` that is more than blanks, set aside or not.
  package func text(of question: QuestionsControlItem) -> String? {
    guard question.other != nil else {
      return nil
    }
    // A bound answer holds choices only: the written text is in the line.
    let text =
      lines[question.id]
      ?? (isBound
        ? nil
        : answers[question.id]?.values.last { value in
          !question.choices.contains { $0.value == value }
        })
    return text.flatMap { Self.isBlank($0) ? nil : $0 }
  }

  /// The written text that is part of the answer.
  package func countedText(of question: QuestionsControlItem) -> String? {
    isTextSetAside(of: question) ? nil : text(of: question)
  }

  private func holds(_ cursor: QuestionsCursor?) -> Bool {
    switch cursor {
    case .choice(let value): shown?.choices.contains { $0.value == value } == true
    case .written: shown?.other != nil
    case nil: true
    }
  }

  private func isWaiting(_ question: QuestionsControlItem) -> Bool {
    question.required == true && answer(of: question) == nil
  }

  /// Whether going on from question number `index` sends the answers.
  private func isSubmit(_ index: Int) -> Bool {
    variant == .list || index == items.count - 1
  }

  /// Whether `question` can be left out. A list has no `Skip`.
  package func canBeLeftOut(_ question: QuestionsControlItem) -> Bool {
    variant != .list && question.required != true
  }

  /// Whether going on from `question` leaves it out, rather than keeping its answer. The
  /// last question has nowhere to be left out to.
  package func offersSkip(_ question: QuestionsControlItem) -> Bool {
    canBeLeftOut(question) && answer(of: question) == nil && question.id != items.last?.id
  }

  /// Whether Space takes back the pick under the cursor. A required question keeps its
  /// pick, as there is no way on without one.
  package func offersTakeBack(_ question: QuestionsControlItem) -> Bool {
    guard case .choice(let value) = cursor else {
      return false
    }
    return question.multi != true && question.required != true
      && ticks(of: question).contains(value)
  }
}

extension QuestionsResponse {
  /// A bracket that would do nothing is left to the program, whose tabs may use it.
  fileprivate var passingWhenIdle: QuestionsResponse {
    self == .taken(nil) ? .passed : self
  }
}

extension QuestionsControlAnswer {
  var values: [String] {
    switch self {
    case .many(let values): values
    case .one(let value): [value]
    }
  }
}

// MARK: - Keys

extension QuestionsState {
  /// Does what `key` does while the questions have the focus. In the written answer,
  /// `isOnFirstLine` and `isOnLastLine` say where the line's caret is.
  package mutating func press(
    _ key: Key,
    isOnFirstLine: Bool,
    isOnLastLine: Bool
  ) -> QuestionsResponse {
    guard key.kind != .release, let index = shownIndex else {
      return .passed
    }
    if key.kind == .repeat, key.code == enteringKey {
      return .taken(nil)
    }
    enteringKey = nil
    let question = items[index]
    let isPlain = key.modifiers.subtracting([.capsLock, .numLock]).isEmpty
    switch key.code {
    case .escape, .tab:
      return .passed
    case .enter where isPlain:
      // A held Enter would answer, go on and send the lot.
      return key.kind == .repeat ? .taken(nil) : enter(on: question)
    case .pageDown where isPlain:
      return pageDown(from: index)
    case .pageUp where isPlain:
      return pageUp(from: index)
    default:
      break
    }
    if cursor == .written {
      return pressOnLine(
        isPlain ? key.code : nil,
        of: question,
        isOnFirstLine: isOnFirstLine,
        isOnLastLine: isOnLastLine
      )
    }
    guard isPlain else {
      return .passed
    }
    switch key.code {
    case .down, .right, .character("j"), .character("l"):
      let response = arrow(by: 1, in: question)
      if cursor == .written {
        enteringKey = key.code
      }
      return response
    case .left, .up, .character("h"), .character("k"):
      return arrow(by: -1, in: question)
    case .character("["):
      return turned(pageUp(from: index), by: key.code).passingWhenIdle
    case .character("]"):
      // Before the last question it asks to go on, which a required one refuses.
      let response = turned(pageDown(from: index), by: key.code)
      return index < items.count - 1 ? response : response.passingWhenIdle
    case .character(" "):
      guard case .choice(let value) = cursor else {
        return .passed
      }
      if question.multi != true, ticks(of: question).contains(value) {
        // A held Space would take the pick back and make it again by turns.
        if key.kind == .repeat {
          return .taken(nil)
        }
        if offersTakeBack(question) {
          return takeBack(value, of: question)
        }
      }
      return pick(value, of: question)
    case .character(let character):
      guard character.isASCII, let number = character.wholeNumberValue, number > 0 else {
        return .passed
      }
      if number <= question.choices.count {
        return pick(question.choices[number - 1].value, of: question)
      }
      guard number == question.choices.count + 1, question.other != nil else {
        return .passed
      }
      enteringKey = key.code
      movedCursor = .written
      return .taken(nil)
    default:
      return .passed
    }
  }

  /// `↓` and `→` for a `step` of 1, `↑` and `←` for one of -1, from a choice.
  private mutating func arrow(
    by step: Int, in question: QuestionsControlItem
  ) -> QuestionsResponse {
    let choices = question.choices
    guard case .choice(let value) = cursor,
      let place = choices.firstIndex(where: { $0.value == value })
    else {
      return .passed
    }
    var target = place + step
    if target == choices.count, question.other != nil {
      movedCursor = .written
      return .taken(nil)
    }
    target = (target + choices.count) % choices.count
    guard question.multi != true else {
      movedCursor = .choice(choices[target].value)
      return .taken(nil)
    }
    return pick(choices[target].value, of: question)
  }

  /// A key in the written answer; `code` is `nil` when modifiers are held.
  private mutating func pressOnLine(
    _ code: KeyCode?,
    of question: QuestionsControlItem,
    isOnFirstLine: Bool,
    isOnLastLine: Bool
  ) -> QuestionsResponse {
    switch code {
    case .down where isOnLastLine:
      return .taken(nil)
    case .up where isOnFirstLine:
      guard let last = question.choices.last?.value else {
        return .taken(nil)
      }
      guard question.multi != true, text(of: question) == nil else {
        movedCursor = .choice(last)
        return .taken(nil)
      }
      return pick(last, of: question)
    default:
      // The cursor stays in the line a person uses, even if its text goes.
      movedCursor = .written
      return .line
    }
  }

  /// A bracket that turned to a written answer is held, not typed there.
  private mutating func turned(
    _ response: QuestionsResponse, by code: KeyCode
  ) -> QuestionsResponse {
    if cursor == .written {
      enteringKey = code
    }
    return response
  }

  /// The choice under the cursor that Enter picks before anything else, where one answer
  /// holds; `nil` where it goes on, as after a pick was taken back, or text written in its
  /// place.
  package func pickedByEnter(_ question: QuestionsControlItem) -> String? {
    guard case .choice(let value) = cursor, question.multi != true,
      picks[question.id]?.isEmpty != true, !ticks(of: question).contains(value)
    else {
      return nil
    }
    return value
  }

  private mutating func enter(on question: QuestionsControlItem) -> QuestionsResponse {
    if let value = pickedByEnter(question) {
      return pick(value, of: question)
    }
    return goOn(isClick: false)
  }

  private mutating func pageDown(from index: Int) -> QuestionsResponse {
    let question = items[index]
    if offersSkip(question) {
      return skip(from: index)
    }
    guard index < items.count - 1, variant == .list || !isWaiting(question) else {
      return .taken(nil)
    }
    return next(from: index)
  }

  private mutating func pageUp(from index: Int) -> QuestionsResponse {
    guard index > 0 else {
      return .taken(nil)
    }
    let left = items[index].id
    show(index - 1)
    return .taken(.action(.back, item: left))
  }
}

// MARK: - Clicks

extension QuestionsState {
  /// A click on `Back`.
  package mutating func clickBack() -> QuestionsResponse {
    guard let index = shownIndex, index > 0 else {
      return .passed
    }
    return pageUp(from: index)
  }

  /// A click on the choice with value `value` of the shown question.
  package mutating func clickChoice(_ value: String) -> QuestionsResponse {
    guard let question = shown, holds(.choice(value)) else {
      return .passed
    }
    return pick(value, of: question)
  }

  /// A click on the written answer of the shown question.
  package mutating func clickLine() -> QuestionsResponse {
    guard holds(.written) else {
      return .passed
    }
    movedCursor = .written
    // Every event the line gets comes through here, so the key is in the line by now.
    enteringKey = nil
    return .line
  }

  /// A click on `Next` or `Submit`, which does nothing while the button is off.
  package mutating func clickNext() -> QuestionsResponse {
    goOn(isClick: true)
  }

  /// A click on `Skip`.
  package mutating func clickSkip() -> QuestionsResponse {
    guard let index = shownIndex, offersSkip(items[index]) else {
      return .passed
    }
    return skip(from: index)
  }

  /// A click on the row of question number `step` in a list.
  package mutating func clickStep(_ step: Int) -> QuestionsResponse {
    guard variant == .list, items.indices.contains(step) else {
      return .passed
    }
    show(step)
    return .taken(.select(item: items[step].id))
  }
}

// MARK: - Effects

extension QuestionsState {
  private mutating func show(_ index: Int) {
    position = index
    askedStep.ask(index)
    movedCursor = nil
  }

  private mutating func next(from index: Int) -> QuestionsResponse {
    let left = items[index].id
    show(index + 1)
    return .taken(.action(.next, item: left))
  }

  /// Puts the cursor on the choice and picks it, or with `multi` ticks it or takes the
  /// tick away.
  private mutating func pick(
    _ value: String, of question: QuestionsControlItem
  ) -> QuestionsResponse {
    movedCursor = .choice(value)
    guard question.multi == true else {
      picks[question.id] = [value]
      ask(.one(value), for: question.id)
      return .taken(.change(item: question.id, value: .one(value)))
    }
    var ticks = ticks(of: question)
    if let place = ticks.firstIndex(of: value) {
      ticks.remove(at: place)
    } else {
      ticks.append(value)
    }
    picks[question.id] = ticks
    return tell(question)
  }

  /// Takes the only pick back, so a written answer counts again. The cursor stays on the
  /// choice.
  private mutating func takeBack(
    _ value: String, of question: QuestionsControlItem
  ) -> QuestionsResponse {
    movedCursor = .choice(value)
    picks[question.id] = []
    return tell(question)
  }

  /// Tells the program the answer there now is, if any.
  private mutating func tell(_ question: QuestionsControlItem) -> QuestionsResponse {
    var told = answer(of: question)
    if isBound {
      // Each binding hears of its own half: the text goes through the line, and may
      // read like the name of a choice.
      let ticks = ticks(of: question)
      told = question.multi == true && !ticks.isEmpty ? .many(ticks) : nil
    }
    ask(told, for: question.id)
    return .taken(.change(item: question.id, value: told))
  }

  /// Goes on from a question with no answer.
  private mutating func skip(from index: Int) -> QuestionsResponse {
    let left = items[index].id
    show(index + 1)
    return .taken(.action(.skip, item: left))
  }

  /// What Enter and the solid button do: the next question, or on the last one and in a
  /// list, sending the answers.
  private mutating func goOn(isClick: Bool) -> QuestionsResponse {
    guard let index = shownIndex else {
      return .passed
    }
    if isSubmit(index) {
      guard canSubmit else {
        return .passed
      }
      guard let missing = items.firstIndex(where: isWaiting) else {
        let sent = items.compactMap { question in
          answer(of: question).map { (question.id, $0) }
        }
        return .taken(.submit(Dictionary(sent) { _, last in last }))
      }
      guard !isClick else {
        return .passed
      }
      show(missing)
      return .taken(.select(item: items[missing].id))
    }
    guard !isWaiting(items[index]) else {
      return isClick ? .passed : .taken(nil)
    }
    return next(from: index)
  }
}

// MARK: - Events

/// What became of a key or a click.
package enum QuestionsResponse: Equatable, Sendable {
  /// It is for the written answer's line.
  case line
  /// It goes on past the questions.
  case passed
  /// The questions took it, and report this if anything.
  case taken(QuestionsEvent?)
}

/// What a questionnaire tells its program.
package enum QuestionsEvent: Equatable, Sendable {
  /// A button or its key left the question `item`.
  case action(Move, item: String)
  /// A choice of the question `item` was picked or taken back, or its tick changed.
  /// `value` is `nil` when that leaves no answer.
  case change(item: String, value: QuestionsControlAnswer?)
  /// The row of the question `item` was opened, or Enter went to its missing answer.
  case select(item: String)
  /// The questions were sent, with every answer there is by its question's id.
  case submit([String: QuestionsControlAnswer])

  /// Why the shown question changed.
  package enum Move: String, Sendable {
    case back
    case next
    case skip
  }

  package var described: DescribedEvent {
    switch self {
    case .action(let move, let item):
      return DescribedEvent(
        name: "action",
        value: .record(["act": .name(move.rawValue), "item": .string(item)])
      )
    case .change(let item, let value):
      var fields = ["item": DescriptionValue.string(item)]
      fields["value"] = value.map(Self.plain)
      return DescribedEvent(name: "change", value: .record(fields))
    case .select(let item):
      return DescribedEvent(name: "select", value: .string(item))
    case .submit(let answers):
      return DescribedEvent(
        name: "action",
        value: .record([
          "act": .name("submit"),
          "value": .record(answers.mapValues(Self.plain)),
        ])
      )
    }
  }

  /// An answer as an event carries it: a string, or with `multi` a list of them.
  private static func plain(_ answer: QuestionsControlAnswer) -> DescriptionValue {
    switch answer {
    case .many(let values): .list(values.map(DescriptionValue.string))
    case .one(let value): .string(value)
    }
  }
}
