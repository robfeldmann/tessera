import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// One answer of two, or one written; several answers and a text; a text alone.
private let questions = [
  QuestionsControlItem(id: "note", choices: ["yes", "no"]).other(.enabled),
  QuestionsControlItem(id: "topics", choices: ["values", "names", "data"]).multi().other(
    .enabled),
  QuestionsControlItem(id: "words").other(.enabled),
]

/// How a program treats what it is told.
private struct Manner: CustomTestStringConvertible {
  static let all = [false, true].flatMap { isLate in
    [false, true].flatMap { keepsText in
      [false, true].map { Self(isLate: isLate, keepsText: keepsText, trims: $0) }
    }
  }

  /// Whether it answers some actions behind.
  var isLate = false
  /// Whether it keeps a written text in `answers` too.
  var keepsText = false
  /// Whether it takes the blanks around a text away.
  var trims = false

  var testDescription: String {
    "late: \(isLate), keeps text: \(keepsText), trims: \(trims)"
  }
}

/// What a program says at one moment.
private struct Word {
  var answers: [String: QuestionsControlAnswer] = [:]
  var lines = Dictionary(uniqueKeysWithValues: questions.map { ($0.id, "") })
  var step = 0
}

/// A program that keeps the form and answers each thing it is told with a ``Word``.
private struct Program {
  let manner: Manner
  var word = Word()

  mutating func take(_ event: QuestionsEvent) {
    switch event {
    case .action(let move, let item):
      let index = questions.firstIndex { $0.id == item } ?? 0
      switch move {
      case .back:
        word.step = index - 1
      case .next:
        word.step = index + 1
      case .skip:
        word.answers[item] = nil
        word.step = min(index + 1, questions.count - 1)
      }
    case .change(let item, let value):
      word.answers[item] = value
    case .select, .submit:
      break
    }
  }

  mutating func take(_ text: String, writtenTo question: QuestionsControlItem) {
    let text = manner.trims ? String(text.filter { $0 != " " }) : text
    word.lines[question.id] = text
    guard manner.keepsText else {
      return
    }
    let held: [String] =
      switch word.answers[question.id] {
      case .many(let values): values
      case .one(let value): [value]
      case nil: []
      }
    let ticks = held.filter { value in
      question.choices.contains { $0.value == value }
    }
    if question.multi == true {
      word.answers[question.id] = .many(text.isEmpty ? ticks : ticks + [text])
    } else if !text.isEmpty {
      word.answers[question.id] = .one(text)
    } else if ticks.isEmpty {
      word.answers[question.id] = nil
    }
  }
}

/// The page's rules, for one who knows which words of the program answer the person.
private struct Page {
  var ticks = Dictionary(uniqueKeysWithValues: questions.map { ($0.id, [String]()) })
  var lines = Word().lines
  var shown = 0
  /// The steps the person went to that the program has not answered.
  var steps: [Int] = []
  var heldStep = 0

  func isAside(_ question: QuestionsControlItem) -> Bool {
    lines[question.id]?.isEmpty == false && question.multi != true
      && ticks[question.id]?.isEmpty == false
  }

  func answer(_ question: QuestionsControlItem) -> QuestionsControlAnswer? {
    var values = ticks[question.id] ?? []
    if let text = lines[question.id], !text.isEmpty, !isAside(question) {
      values.append(text)
    }
    return question.multi == true && !values.isEmpty
      ? .many(values) : values.first.map(QuestionsControlAnswer.one)
  }

  mutating func hear(_ word: Word) {
    lines = word.lines
    if word.step != heldStep {
      if let index = steps.firstIndex(of: word.step) {
        steps.removeFirst(index + 1)
      } else {
        shown = word.step
        steps = []
      }
    }
    heldStep = word.step
  }

  mutating func reset(to word: Word) {
    ticks = Self().ticks
    hear(word)
  }

  mutating func pick(_ value: String, of question: QuestionsControlItem) -> QuestionsEvent
  {
    guard question.multi == true else {
      ticks[question.id] = [value]
      return .change(item: question.id, value: .one(value))
    }
    let old = ticks[question.id] ?? []
    ticks[question.id] = question.choices.map(\.value).filter {
      old.contains($0) != ($0 == value)
    }
    return .change(item: question.id, value: answer(question))
  }

  /// Space takes back the only pick of an optional question, and picks otherwise.
  mutating func space(on value: String, of question: QuestionsControlItem)
    -> QuestionsEvent
  {
    guard question.multi != true, question.required != true,
      ticks[question.id] == [value]
    else {
      return pick(value, of: question)
    }
    ticks[question.id] = []
    return .change(item: question.id, value: answer(question))
  }

  mutating func write(_ text: String, to question: QuestionsControlItem) {
    lines[question.id] = text
    if question.multi != true, !text.isEmpty {
      ticks[question.id] = []
    }
  }

  mutating func goOn() -> QuestionsEvent {
    let question = questions[shown]
    guard shown < questions.count - 1 else {
      let answers = questions.compactMap { question in
        answer(question).map { (question.id, $0) }
      }
      return .submit(Dictionary(uniqueKeysWithValues: answers))
    }
    show(shown + 1)
    return .action(.next, item: question.id)
  }

  mutating func goBack() -> QuestionsEvent {
    let left = questions[shown].id
    show(shown - 1)
    return .action(.back, item: left)
  }

  mutating func skip() -> QuestionsEvent {
    let left = questions[shown].id
    show(shown + 1)
    return .action(.skip, item: left)
  }

  private mutating func show(_ step: Int) {
    shown = step
    steps.append(step)
  }
}

/// A person, a program and the words of it still on their way.
private struct Run {
  var state = QuestionsState()
  var page = Page()
  var program: Program
  var pending: [Word] = []
  /// What the program last said.
  var heard = Word()
  var random: Generator
  /// What happened, for a failure to show.
  var steps: [String] = []

  init(_ manner: Manner, seed: UInt64) {
    program = Program(manner: manner)
    random = Generator(seed: seed)
    tell(program.word)
  }

  private mutating func tell(_ word: Word) {
    state.reconcile(
      variant: nil,
      items: questions,
      answers: word.answers.map {
        QuestionsControlResponse(question: $0.key, answer: $0.value)
      },
      step: word.step,
      lines: word.lines
    )
  }

  /// Does one thing, and returns whether the state answered as the page says.
  mutating func act() -> Bool {
    let question = questions[page.shown]
    let response: QuestionsResponse
    let expected: QuestionsEvent
    switch random.next(below: 13) {
    case 0...2 where !question.choices.isEmpty:
      let value = question.choices[random.next(below: question.choices.count)].value
      steps.append("pick \(value)")
      response = state.clickChoice(value)
      expected = page.pick(value, of: question)
    case 0...5:
      return write(in: question)
    case 6, 7:
      steps.append("next")
      response = state.clickNext()
      expected = page.goOn()
    case 8...9 where page.shown > 0:
      steps.append("back")
      response = state.clickBack()
      expected = page.goBack()
    case 10
    where page.shown < questions.count - 1 && page.answer(question) == nil
      && question.required != true:
      steps.append("skip")
      response = state.clickSkip()
      expected = page.skip()
    case 11:
      guard case .choice(let value) = state.cursor else {
        return true
      }
      steps.append("space \(value)")
      response = state.press(
        Key(code: .character(" ")), isOnFirstLine: true, isOnLastLine: true)
      expected = page.space(on: value, of: question)
    default:
      guard pending.isEmpty else {
        return true
      }
      steps.append("reset")
      program.word = Word()
      page.reset(to: program.word)
      tell(program.word)
      heard = program.word
      return true
    }
    program.take(expected)
    pending.append(program.word)
    return response == .taken(expected)
  }

  private mutating func write(in question: QuestionsControlItem) -> Bool {
    // A late program that keeps the text says "no answer" for an erased one, which nothing
    // tells from a reset: a choice made since goes until the program answers that.
    let canErase = !(program.manner.isLate && program.manner.keepsText)
    let texts = ["m", "mm ", "tides", ""]
    let text = texts[random.next(below: canErase ? 4 : 3)]
    steps.append("write '\(text)'")
    let isLine = state.clickLine() == .line
    state.write(text, to: question.id)
    page.write(text, to: question)
    program.take(text, writtenTo: question)
    pending.append(program.word)
    return isLine && state.cursor == .written
  }

  /// Hands over again what the program last said, as the graph does after each action.
  mutating func hearOld() {
    page.hear(heard)
    tell(heard)
  }

  /// Hands over what the program said, all of it or a part when it is late, some of it
  /// twice.
  mutating func hear() {
    let kept = program.manner.isLate ? random.next(below: 5) : 0
    while pending.count > kept {
      let word = pending.removeFirst()
      steps.append("hear step \(word.step), \(word.lines), \(word.answers)")
      for _ in 0...random.next(below: 2) {
        page.hear(word)
        tell(word)
      }
      heard = word
    }
  }

  func agrees() -> Bool {
    state.shownIndex == page.shown
      && questions.allSatisfy { question in
        state.answer(of: question) == page.answer(question)
          && state.isTextSetAside(of: question) == page.isAside(question)
      }
  }
}

/// A repeatable source of choices.
private struct Generator {
  private var state: UInt64

  init(seed: UInt64) {
    state = seed &* 0x9E37_79B9_7F4A_7C15
  }

  mutating func next(below bound: Int) -> Int {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    return Int((value ^ (value >> 31)) % UInt64(bound))
  }
}

@Suite
struct `Questions in a random run` {
  @Test(arguments: Manner.all)
  fileprivate func `questions keep the page's rules whatever a person does`(
    manner: Manner
  ) throws {
    for seed in 1...40 {
      var run = Run(manner, seed: UInt64(seed))
      for _ in 0..<25 {
        let isAnswered = run.act()
        try #require(
          isAnswered && run.agrees(), "seed \(seed): \(run.steps.joined(separator: "\n"))"
        )
        run.hearOld()
        try #require(
          run.agrees(), "seed \(seed): \(run.steps.joined(separator: "\n"))")
        run.hear()
        try #require(
          run.agrees(), "seed \(seed): \(run.steps.joined(separator: "\n"))")
      }
    }
  }
}
