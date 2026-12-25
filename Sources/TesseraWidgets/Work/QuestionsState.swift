import TesseraCore
import TesseraTerminalInput

// MARK: - State

/// What a ``Questions`` keeps between frames: the choices a person picked, the question
/// shown, and the cursor in it.
///
/// Nothing here depends on how a choice is drawn: `↓` and `→` do the same, as do `↑` and
/// `←`.
package struct QuestionsState: Equatable, Sendable {
  // What the program last said.
  private var variant = QuestionsVariant.steps
  private var items: [Question] = []
  private var answers: [String: QuestionAnswer] = [:]
  private var step: Int?
  /// The text in each written answer's line, by the question's id.
  private var lines: [String: String] = [:]

  /// The choices a person left picked, by the question's id, over the program's answer
  /// until it answers with its own. Where one answer holds, none means that the written
  /// one counts.
  private(set) var picks: [String: [String]] = [:]
  /// The answers told of and not had back, by the question's id: what was picked or
  /// written, and nothing for a skip.
  private var asked: [String: Unanswered<[String]>] = [:]
  /// The questions `Skip` left, whose written answer counts for nothing until the person
  /// picks or writes, or the program answers with its own.
  private var skipped: Set<String> = []
  /// The number of the question to show, which may be past the questions there are so far.
  private var position = 0
  /// Where a key or a click put the cursor in the shown question.
  private var movedCursor: QuestionsCursor?

  package init() {}

  private static func isBlank(_ text: String) -> Bool {
    text.allSatisfy(\.isWhitespace)
  }

  /// Takes in what the program now says. `lines` holds the text of each written answer's
  /// line there is, by the question's id; without a line, the text is the one `answers`
  /// holds.
  package mutating func reconcile(
    variant: QuestionsVariant?,
    items: [Question],
    answers responses: [QuestionResponse],
    step: Int?,
    lines: [String: String]
  ) {
    let shownID = shown?.id
    let answers = Dictionary(
      responses.map { ($0.question, $0.answer) }
    ) { _, last in last }
    // What was written is noted before the program's answers are judged, since they may
    // bring it back already.
    var written: [Question] = []
    for question in items {
      guard let line = lines[question.id], let before = self.lines[question.id],
        line != before
      else {
        continue
      }
      let ticked = question.multi == true ? ticks(of: question) : []
      asked[question.id, default: Unanswered()]
        .ask(Self.isBlank(line) ? ticked : ticked + [line])
      skipped.remove(question.id)
      written.append(question)
    }
    // Only an answer the person never told of takes the place of what they did.
    var own: Set<String> = []
    for id in Set(self.answers.keys).union(answers.keys)
    where answers[id] != self.answers[id] {
      if asked[id]?.answers(answers[id]?.values ?? []) != true {
        own.insert(id)
      }
    }
    let ids = Set(items.map(\.id))
    picks = picks.filter { id, _ in ids.contains(id) && !own.contains(id) }
    asked = asked.filter { id, _ in ids.contains(id) }
    skipped.formIntersection(ids.subtracting(own))
    // Writing takes the choice away, unless the program answers in the same breath.
    for question in written
    where question.multi != true && !own.contains(question.id) {
      if let line = lines[question.id], !Self.isBlank(line) {
        picks[question.id] = []
      }
    }
    if let step, step != self.step {
      position = step
    }
    self.variant = variant ?? .steps
    self.items = items
    self.answers = answers
    self.step = step
    self.lines = lines
    if shown?.id != shownID || !holds(movedCursor) {
      movedCursor = nil
    }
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

  private var shown: Question? {
    shownIndex.map { items[$0] }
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
    if question.multi != true, writtenText(of: question) != nil {
      return .written
    }
    return question.choices.first.map { .choice($0.value) }
      ?? (question.other == nil ? nil : .written)
  }

  /// The answer to `question` as it now counts, `nil` without one: the ticked choices and
  /// then the written text with `multi`, else one of the two.
  package func answer(of question: Question) -> QuestionAnswer? {
    let ticks = ticks(of: question)
    guard question.multi == true else {
      return (ticks.first ?? writtenText(of: question)).map(QuestionAnswer.one)
    }
    let values = writtenText(of: question).map { ticks + [$0] } ?? ticks
    return values.isEmpty ? nil : .many(values)
  }

  /// The values of the choices of `question` that are picked, in the order of the choices.
  private func ticks(of question: Question) -> [String] {
    let picked = picks[question.id] ?? answers[question.id]?.values ?? []
    let values = question.choices.lazy.map(\.value).filter(picked.contains)
    return question.multi == true ? Array(values) : Array(values.prefix(1))
  }

  /// The text written for `question` that is more than blanks.
  private func writtenText(of question: Question) -> String? {
    guard question.other != nil, !skipped.contains(question.id) else {
      return nil
    }
    let text =
      lines[question.id]
      ?? answers[question.id]?.values.last.flatMap { value in
        question.choices.contains { $0.value == value } ? nil : value
      }
    return text.flatMap { Self.isBlank($0) ? nil : $0 }
  }

  private func holds(_ cursor: QuestionsCursor?) -> Bool {
    switch cursor {
    case .choice(let value): shown?.choices.contains { $0.value == value } == true
    case .written: shown?.other != nil
    case nil: true
    }
  }

  private func isWaiting(_ question: Question) -> Bool {
    question.required == true && answer(of: question) == nil
  }

  /// Whether `question` can be left out. A list has no `Skip`.
  private func offersSkip(_ question: Question) -> Bool {
    variant != .list && question.required != true
  }
}

extension QuestionAnswer {
  fileprivate var values: [String] {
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
    isOnFirstLine: Bool = true,
    isOnLastLine: Bool = true
  ) -> QuestionsResponse {
    guard key.kind != .release, let index = shownIndex else {
      return .passed
    }
    let question = items[index]
    let isPlain = key.modifiers.subtracting([.capsLock, .numLock]).isEmpty
    switch key.code {
    case .escape, .tab:
      return .passed
    case .enter where isPlain:
      return enter(on: question)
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
    case .down, .right:
      return arrow(by: 1, in: question)
    case .left, .up:
      return arrow(by: -1, in: question)
    case .character(" "):
      guard case .choice(let value) = cursor else {
        return .passed
      }
      return pick(value, of: question)
    case .character(let character):
      guard character.isASCII, let number = character.wholeNumberValue, number > 0,
        number <= question.choices.count
      else {
        return .passed
      }
      return pick(question.choices[number - 1].value, of: question)
    default:
      return .passed
    }
  }

  /// `↓` and `→` for a `step` of 1, `↑` and `←` for one of -1, from a choice.
  private mutating func arrow(
    by step: Int, in question: Question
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
    of question: Question,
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
      guard question.multi != true, writtenText(of: question) == nil else {
        movedCursor = .choice(last)
        return .taken(nil)
      }
      return pick(last, of: question)
    default:
      return .line
    }
  }

  /// Enter picks the choice under the cursor first where one answer holds, else goes on.
  private mutating func enter(on question: Question) -> QuestionsResponse {
    if case .choice(let value) = cursor, question.multi != true,
      !ticks(of: question).contains(value)
    {
      return pick(value, of: question)
    }
    return goOn(isClick: false)
  }

  private mutating func pageDown(from index: Int) -> QuestionsResponse {
    let question = items[index]
    if offersSkip(question) {
      return skip(from: index)
    }
    guard index < items.count - 1, variant == .list || answer(of: question) != nil else {
      return .taken(nil)
    }
    show(index + 1)
    return .taken(.action(.next, item: question.id))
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
    movedCursor = nil
  }

  /// Puts the cursor on the choice and picks it, or with `multi` ticks it or takes the
  /// tick away.
  private mutating func pick(
    _ value: String, of question: Question
  ) -> QuestionsResponse {
    movedCursor = .choice(value)
    skipped.remove(question.id)
    guard question.multi == true else {
      picks[question.id] = [value]
      asked[question.id, default: Unanswered()].ask([value])
      return .taken(.change(item: question.id, value: .one(value)))
    }
    var ticks = ticks(of: question)
    if let place = ticks.firstIndex(of: value) {
      ticks.remove(at: place)
    } else {
      ticks.append(value)
    }
    picks[question.id] = ticks
    let told = answer(of: question) ?? .many([])
    asked[question.id, default: Unanswered()].ask(told.values)
    return .taken(.change(item: question.id, value: told))
  }

  /// Goes on without an answer, and clears the one there is at once: the program is told
  /// only of the skip and drops what it holds. The last question has nowhere to go on to.
  private mutating func skip(from index: Int) -> QuestionsResponse {
    let left = items[index].id
    picks[left] = []
    skipped.insert(left)
    asked[left, default: Unanswered()].ask([])
    if index < items.count - 1 {
      show(index + 1)
    }
    return .taken(.action(.skip, item: left))
  }

  /// What Enter and the solid button do: the next question, or on the last one and in a
  /// list, sending the answers.
  private mutating func goOn(isClick: Bool) -> QuestionsResponse {
    guard let index = shownIndex else {
      return .passed
    }
    if variant == .list || index == items.count - 1 {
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
    show(index + 1)
    return .taken(.action(.next, item: items[index].id))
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
  /// A choice of the question `item` was picked, or its tick changed.
  case change(item: String, value: QuestionAnswer)
  /// The row of the question `item` was opened, or Enter went to its missing answer.
  case select(item: String)
  /// The questions were sent, with every answer there is by its question's id.
  case submit([String: QuestionAnswer])

  /// Why the shown question changed.
  package enum Move: String, Sendable {
    case back
    case next
    case skip
  }

  package var described: DescribedEvent {
    switch self {
    case .action(let move, let item):
      DescribedEvent(
        name: "action",
        value: .record(["act": .name(move.rawValue), "item": .string(item)])
      )
    case .change(let item, let value):
      DescribedEvent(
        name: "change",
        value: .record(["item": .string(item), "value": Self.plain(value)])
      )
    case .select(let item):
      DescribedEvent(name: "select", value: .string(item))
    case .submit(let answers):
      DescribedEvent(
        name: "action",
        value: .record([
          "act": .name("submit"),
          "value": .record(answers.mapValues(Self.plain)),
        ])
      )
    }
  }

  /// An answer as an event carries it: a string, or with `multi` a list of them.
  private static func plain(_ answer: QuestionAnswer) -> DescriptionValue {
    switch answer {
    case .many(let values): .list(values.map(DescriptionValue.string))
    case .one(let value): .string(value)
    }
  }
}
