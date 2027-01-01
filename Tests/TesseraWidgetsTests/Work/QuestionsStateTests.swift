import TesseraCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// One answer of three, and no line.
private let report = QuestionsControlItem(
  id: "report", choices: ["clearly", "partly", "hardly"])
/// Several answers of three, and one to write.
private let topics = QuestionsControlItem(
  id: "topics", choices: ["values", "names", "data"]
)
.multi()
.other(.enabled)
/// One answer of two, or one written.
private let note = QuestionsControlItem(id: "note", choices: ["yes", "no"]).other(
  .enabled)
/// One answer of two, which has to be given.
private let mark = QuestionsControlItem(id: "mark", choices: ["pass", "fail"]).required()
/// Several answers of two, one of which has to be given.
private let needed = QuestionsControlItem(id: "needed", choices: ["a", "b"]).multi()
  .required()
/// A written answer alone.
private let words = QuestionsControlItem(id: "words").other(.enabled)

/// What the program says, and the state that follows it.
private struct Form {
  var variant: QuestionsVariant?
  var items: [QuestionsControlItem]
  var answers: [String: QuestionsControlAnswer] = [:]
  var step: Int?
  var lines: [String: String] = [:]
  var state = QuestionsState()
  var shown: Int? { state.shownIndex }
  var cursor: QuestionsCursor? { state.cursor }

  init(
    _ items: [QuestionsControlItem],
    variant: QuestionsVariant? = nil,
    answers: [String: QuestionsControlAnswer] = [:],
    step: Int? = nil,
    lines: [String: String] = [:]
  ) {
    self.items = items
    self.variant = variant
    self.answers = answers
    self.step = step
    self.lines = lines
    tell()
  }

  /// Sends the state what the program says now.
  mutating func tell() {
    state.reconcile(
      variant: variant,
      items: items,
      answers: answers.map {
        QuestionsControlResponse(question: $0.key, answer: $0.value)
      },
      step: step,
      lines: lines
    )
  }

  /// Writes `text` in the line of the question `id`, which the program takes in at once.
  mutating func write(_ text: String, to id: String) {
    state.write(text, to: id)
    lines[id] = text
    tell()
  }

  @discardableResult
  mutating func press(
    _ code: KeyCode,
    _ modifiers: Modifiers = [],
    kind: KeyEventKind = .press,
    isOnFirstLine: Bool = true,
    isOnLastLine: Bool = true
  ) -> QuestionsResponse {
    state.press(
      Key(code: code, modifiers: modifiers, kind: kind),
      isOnFirstLine: isOnFirstLine,
      isOnLastLine: isOnLastLine
    )
  }

  func answer(_ number: Int = 0) -> QuestionsControlAnswer? {
    state.answer(of: items[number])
  }
}

private func changed(_ item: String, _ value: QuestionsControlAnswer?)
  -> QuestionsResponse
{
  .taken(.change(item: item, value: value))
}

private func action(
  _ move: QuestionsEvent.Move, _ item: String
) -> QuestionsResponse {
  .taken(.action(move, item: item))
}

private let nothing = QuestionsResponse.taken(nil)

@Suite
struct `Questions keys on a choice` {
  @Test(arguments: [KeyCode.down, .right])
  func `down and right move to the next choice and choose it where one answer holds`(
    code: KeyCode
  ) {
    var form = Form([report])

    #expect(form.press(code) == changed("report", "partly"))
    #expect(form.cursor == .choice("partly"))
    #expect(form.answer() == "partly")
  }

  @Test(arguments: [KeyCode.up, .left])
  func `up and left choose the choice before, and the last one from the first`(
    code: KeyCode
  ) {
    var form = Form([report])

    #expect(form.press(code) == changed("report", "hardly"))
    #expect(form.press(code) == changed("report", "partly"))
    #expect(form.cursor == .choice("partly"))
  }

  @Test
  func `arrows with several answers move the cursor and tick nothing`() {
    var form = Form([topics])

    #expect(form.press(.down) == nothing)
    #expect(form.press(.right) == nothing)
    #expect(form.cursor == .choice("data"))
    #expect(form.press(.up) == nothing)
    #expect(form.press(.left) == nothing)
    #expect(form.press(.left) == nothing)
    #expect(form.cursor == .choice("data"))
    #expect(form.answer() == nil)
  }

  @Test(arguments: [note, topics])
  func `down on the last choice goes to the written answer and chooses nothing`(
    question: QuestionsControlItem
  ) {
    var form = Form([question])
    for _ in 1..<question.choices.count {
      form.press(.down)
    }
    let before = form.answer()

    #expect(form.press(.down) == nothing)
    #expect(form.cursor == .written)
    #expect(form.answer() == before)
  }

  @Test
  func `up on the first choice goes to the last choice and not to the written answer`() {
    var form = Form([note])

    #expect(form.press(.up) == changed("note", "no"))
    #expect(form.cursor == .choice("no"))
  }

  @Test
  func `down on the last choice without a written answer goes round to the first`() {
    var form = Form([report], answers: ["report": "hardly"])

    #expect(form.press(.down) == changed("report", "clearly"))
  }

  @Test
  func `Space takes back the only pick of an optional question`() {
    var form = Form([report, mark])

    #expect(form.press(.character(" ")) == changed("report", "clearly"))
    #expect(form.press(.character(" ")) == changed("report", nil))
    #expect(form.answer() == nil)
    #expect(form.cursor == .choice("clearly"))
    #expect(form.press(.character(" ")) == changed("report", "clearly"))
  }

  @Test
  func `Space leaves a required question its pick`() {
    var form = Form([mark])

    #expect(form.press(.character(" ")) == changed("mark", "pass"))
    #expect(form.press(.character(" ")) == changed("mark", "pass"))
    #expect(form.answer() == "pass")
  }

  @Test
  func `a held Space does not take a pick back`() {
    var form = Form([report])
    #expect(form.press(.character(" ")) == changed("report", "clearly"))

    #expect(form.press(.character(" "), kind: .repeat) == nothing)
    #expect(form.press(.character(" "), kind: .repeat) == nothing)
    #expect(form.answer() == "clearly")
  }

  @Test
  func `a digit, a click and Enter on the picked choice leave it picked`() {
    var form = Form([report, note], answers: ["report": "partly"])

    #expect(form.press(.character("2")) == changed("report", "partly"))
    #expect(form.state.clickChoice("partly") == changed("report", "partly"))
    #expect(form.press(.enter) == action(.next, "report"))
    #expect(form.answer() == "partly")
  }

  @Test
  func `Enter goes on once the pick was taken back`() {
    var form = Form([report, note])
    form.press(.character(" "))
    form.press(.character(" "))

    #expect(form.press(.enter) == action(.next, "report"))
    #expect(form.answer() == nil)
  }

  @Test
  func `Enter keeps a written answer when the cursor is moved up to a choice`() {
    var form = Form([note, report])
    form.write("maybe", to: "note")
    form.press(.up)

    #expect(form.press(.enter) == action(.next, "note"))
    #expect(form.answer() == "maybe")
  }

  @Test(arguments: [("[", 2), ("]", 0)] as [(Character, Int)])
  func `a bracket held onto a written answer is not typed there`(
    bracket: Character, start: Int
  ) {
    var form = Form([report, note, topics], step: start, lines: ["note": "own"])
    form.press(.character(bracket))

    #expect(form.cursor == .written)
    #expect(form.press(.character(bracket), kind: .repeat) == nothing)
    #expect(form.press(.character(bracket)) == .line)
  }

  @Test
  func `h and l move as the left and right arrows do`() {
    var form = Form([report])

    #expect(form.press(.character("l")) == changed("report", "partly"))
    #expect(form.press(.character("h")) == changed("report", "clearly"))
  }

  @Test
  func `taking a pick back makes a written answer count again`() {
    var form = Form([note], lines: ["note": "maybe"])
    form.press(.up)
    #expect(form.press(.character("1")) == changed("note", "yes"))

    #expect(form.press(.character(" ")) == changed("note", "maybe"))
    #expect(form.answer() == "maybe")
    #expect(form.cursor == .choice("yes"))
  }

  @Test
  func `a pick taken back stays taken back until the program answers`() {
    var form = Form([report], answers: ["report": "partly"])
    #expect(form.press(.character(" ")) == changed("report", nil))

    form.tell()
    #expect(form.answer() == nil)
    form.answers = [:]
    form.tell()
    #expect(form.answer() == nil)
    form.answers = ["report": "hardly"]
    form.tell()
    #expect(form.answer() == "hardly")
  }

  @Test
  func `Space with several answers ticks and takes the tick away`() {
    var form = Form([topics], answers: ["topics": ["data"]])
    form.press(.up)
    form.press(.up)

    #expect(form.cursor == .choice("values"))
    #expect(form.press(.character(" ")) == changed("topics", ["values", "data"]))
    #expect(form.press(.character(" ")) == changed("topics", ["data"]))
    form.press(.down)
    form.press(.down)
    #expect(form.press(.character(" ")) == changed("topics", nil))
    #expect(form.cursor == .choice("data"))
  }

  @Test
  func `a number moves to that choice and chooses it`() {
    var form = Form([report])

    #expect(form.press(.character("3")) == changed("report", "hardly"))
    #expect(form.cursor == .choice("hardly"))
  }

  @Test
  func `a number with several answers ticks that choice`() {
    var form = Form([topics])

    #expect(form.press(.character("2")) == changed("topics", ["names"]))
    #expect(form.press(.character("2")) == changed("topics", nil))
    #expect(form.cursor == .choice("names"))
  }

  @Test(arguments: ["0", "4", "a"] as [Character])
  func `a character that names no choice goes on past the questions`(
    character: Character
  ) {
    var form = Form([report])

    #expect(form.press(.character(character)) == .passed)
    #expect(form.answer() == nil)
  }

  @Test
  func `only the first nine choices have a number`() {
    let many = QuestionsControlItem(
      id: "many", choices: (1...10).map { QuestionsControlChoice("c\($0)") })
    var form = Form([many])

    #expect(form.press(.character("9")) == changed("many", "c9"))
    #expect(form.press(.character("1")) == changed("many", "c1"))
    #expect(form.press(.character("0")) == .passed)
  }

  @Test
  func `questions choose the choice under the cursor on Enter before they go on`() {
    var form = Form([report, mark])

    #expect(form.press(.enter) == changed("report", "clearly"))
    #expect(form.shown == 0)
    #expect(form.press(.enter) == action(.next, "report"))
    #expect(form.shown == 1)
  }

  @Test
  func `Enter with several answers goes on and ticks nothing`() {
    var form = Form([topics, report])

    #expect(form.press(.enter) == action(.next, "topics"))
    #expect(form.answer() == nil)
  }

  @Test
  func `a key with modifiers or its release is not the questions'`() {
    var form = Form([report, mark])

    #expect(form.press(.down, .control) == .passed)
    #expect(form.press(.enter, .alt) == .passed)
    #expect(form.press(.pageDown, .shift) == .passed)
    #expect(form.press(.down, kind: .release) == .passed)
  }

  @Test(arguments: [Modifiers.capsLock, .numLock])
  func `a lock that is on changes nothing`(lock: Modifiers) {
    var form = Form([report])

    #expect(form.press(.down, lock) == changed("report", "partly"))
  }

  @Test
  func `a held Enter acts once`() {
    var form = Form([report, words, mark])

    #expect(form.press(.enter, kind: .repeat) == nothing)
    #expect(form.answer() == nil)
    #expect(form.press(.enter) == changed("report", "clearly"))
    #expect(form.press(.enter, kind: .repeat) == nothing)
    #expect(form.shown == 0)

    form.press(.enter)
    #expect(form.cursor == .written)
    #expect(form.press(.enter, kind: .repeat) == nothing)
    #expect(form.shown == 1)
  }

  @Test
  func `choices of one value are ticked and unticked as one`() {
    var form = Form([
      QuestionsControlItem(id: "same", choices: ["a", "b", "b", "c"]).multi()
    ])

    #expect(form.press(.character("2")) == changed("same", ["b"]))
    #expect(form.press(.character("3")) == changed("same", nil))
  }
}

@Suite
struct `Questions keys in the written answer` {
  /// A form whose cursor is in the written answer of `question`.
  private static func writing(_ question: QuestionsControlItem, _ text: String) -> Form {
    var form = Form([question], lines: [question.id: text])
    _ = form.state.clickLine()
    return form
  }

  @Test(
    arguments: [
      .character("a"), .character("1"), .character(" "), .left, .right, .backspace,
    ] as [KeyCode]
  )
  func `text keys, digits and blanks among them, are the line's`(code: KeyCode) {
    var form = Self.writing(note, "")

    #expect(form.press(code) == .line)
    #expect(form.cursor == .written)
    #expect(form.answer() == nil)
  }

  @Test
  func `chords are the line's`() {
    var form = Self.writing(note, "")

    #expect(form.press(.character("a"), .control) == .line)
    #expect(form.press(.enter, .shift) == .line)
    #expect(form.press(.up, .shift) == .line)
  }

  @Test
  func `up on the first line chooses the last choice while the text is blank`() {
    var form = Self.writing(note, "  ")

    #expect(form.press(.up) == changed("note", "no"))
    #expect(form.cursor == .choice("no"))
  }

  @Test
  func `up on the first line leaves a written answer counting`() {
    var form = Self.writing(note, "later")

    #expect(form.press(.up) == nothing)
    #expect(form.cursor == .choice("no"))
    #expect(form.answer() == "later")
  }

  @Test
  func `up on the first line ticks nothing where several answers hold`() {
    var form = Self.writing(topics, "")

    #expect(form.press(.up) == nothing)
    #expect(form.cursor == .choice("data"))
    #expect(form.answer() == nil)
  }

  @Test
  func `arrows between lines of the text are the line's`() {
    var form = Self.writing(note, "two\nlines")

    #expect(form.press(.up, isOnFirstLine: false) == .line)
    #expect(form.press(.down, isOnLastLine: false) == .line)
    #expect(form.cursor == .written)
  }

  @Test
  func `down on the last line does nothing`() {
    var form = Self.writing(note, "")

    #expect(form.press(.down) == nothing)
    #expect(form.cursor == .written)
  }

  @Test
  func `up in a written answer with no choices above stays there`() {
    var form = Self.writing(words, "")

    #expect(form.press(.up) == nothing)
    #expect(form.cursor == .written)
  }

  @Test
  func `erasing a written answer leaves the cursor in its line`() {
    var form = Form([note], lines: ["note": "m"])

    #expect(form.press(.backspace) == .line)
    form.write("", to: "note")

    #expect(form.cursor == .written)
    #expect(form.press(.character("1")) == .line)
    #expect(form.answer() == nil)
  }

  @Test
  func `a text emptied without a key leaves the cursor in its line`() {
    var form = Form([note], lines: ["note": "m"])

    form.write("", to: "note")

    #expect(form.cursor == .written)
  }

  @Test
  func `a text the program empties leaves the cursor of a person who is in it`() {
    var form = Form([note], lines: ["note": "maybe"])
    form.press(.left)

    form.lines = ["note": ""]
    form.tell()

    #expect(form.cursor == .written)
  }

  @Test
  func `up from a text that was set aside chooses nothing`() {
    var form = Form([note], lines: ["note": "maybe"])
    _ = form.state.clickChoice("yes")
    _ = form.state.clickLine()

    #expect(form.press(.up) == nothing)
    #expect(form.cursor == .choice("no"))
    #expect(form.answer() == "yes")
  }

  @Test
  func `Enter goes on`() {
    var form = Form([words, report], lines: ["words": "done"])

    #expect(form.cursor == .written)
    #expect(form.press(.enter) == action(.next, "words"))
  }
}

@Suite
struct `Questions keys wherever the cursor is` {
  @Test
  func `PgUp goes back from any question but the first`() {
    var form = Form([report, note], step: 1)

    #expect(form.press(.pageUp) == action(.back, "note"))
    #expect(form.shown == 0)
    #expect(form.press(.pageUp) == nothing)
    #expect(form.shown == 0)
  }

  @Test
  func `PgUp and PgDn work from the written answer`() {
    var form = Form([words, note], step: 1)

    #expect(form.press(.pageUp) == action(.back, "note"))
    #expect(form.press(.pageDown) == action(.skip, "words"))
    #expect(form.shown == 1)
  }

  @Test
  func `questions skip what is not required on PgDn, except in a list`() {
    var form = Form([topics, report])

    #expect(form.press(.pageDown) == action(.skip, "topics"))
    #expect(form.shown == 1)

    var inline = Form([report, note], variant: .inline)
    #expect(inline.press(.pageDown) == action(.skip, "report"))
    #expect(inline.shown == 1)
  }

  @Test
  func `PgDn on the last question without an answer does nothing`() {
    var form = Form([report])

    #expect(form.press(.pageDown) == nothing)
    #expect(form.shown == 0)
    #expect(form.cursor == .choice("clearly"))
  }

  @Test
  func `PgDn goes on from a required question once it is answered`() {
    var form = Form([mark, report])

    #expect(form.press(.pageDown) == nothing)
    #expect(form.shown == 0)
    form.press(.character("1"))
    #expect(form.press(.pageDown) == action(.next, "mark"))
    #expect(form.shown == 1)
  }

  @Test
  func `PgDn in a list goes to the next row, answered or not, and stops at the last`() {
    var form = Form([mark, report], variant: .list)

    #expect(form.press(.pageDown) == action(.next, "mark"))
    #expect(form.press(.pageDown) == nothing)
    #expect(form.shown == 1)
  }

  @Test
  func `PgDn on a required last question does nothing`() {
    var form = Form([mark], answers: ["mark": "pass"])

    #expect(form.press(.pageDown) == nothing)
  }

  @Test
  func `questions let Esc through`() {
    var form = Form([note, report])

    #expect(form.press(.escape) == .passed)
    _ = form.state.clickLine()
    #expect(form.press(.escape) == .passed)
    #expect(form.shown == 0)
  }

  @Test
  func `Tab and Shift-Tab leave the questions, from a choice and from the line`() {
    var form = Form([note, report])

    #expect(form.press(.tab) == .passed)
    _ = form.state.clickLine()
    #expect(form.press(.tab) == .passed)
    #expect(form.press(.tab, .shift) == .passed)
    #expect(form.shown == 0)
  }
}

@Suite
struct `Questions going on and sending` {
  @Test(arguments: [nil, .steps, .inline] as [QuestionsVariant?])
  func `Enter goes to the next question before the last`(variant: QuestionsVariant?) {
    var form = Form([topics, report], variant: variant)

    #expect(form.press(.enter) == action(.next, "topics"))
    #expect(form.shown == 1)
  }

  @Test
  func `a required question without an answer holds Enter and the button`() {
    var form = Form([needed, report])

    #expect(form.press(.enter) == nothing)
    #expect(form.state.clickNext() == .passed)
    #expect(form.shown == 0)
  }

  @Test
  func `the last question sends every answer there is`() {
    var form = Form(
      [mark, report, note], answers: ["mark": "pass", "note": "yes"], step: 2)

    #expect(form.press(.enter) == .taken(.submit(["mark": "pass", "note": "yes"])))
  }

  @Test
  func `questions send the ticked choices and then the text with multi`() {
    var form = Form(
      [topics], answers: ["topics": ["data", "values"]], lines: ["topics": "tides"])

    #expect(
      form.press(.enter)
        == .taken(.submit(["topics": ["values", "data", "tides"]])))
  }

  @Test
  func `questions send a pick and then no written text where one answer holds`() {
    var form = Form([note], lines: ["note": "maybe"])

    #expect(form.state.clickChoice("no") == changed("note", "no"))
    form.tell()

    #expect(form.press(.enter) == .taken(.submit(["note": "no"])))
    #expect(form.lines == ["note": "maybe"])
  }

  @Test(arguments: [KeyCode.character("]"), .pageDown, .enter])
  func `going on from an answered optional question keeps the answer`(code: KeyCode) {
    var form = Form([report, topics, note, words], lines: ["note": "maybe"])
    form.press(.character("2"))
    form.press(.character("]"))
    form.press(.character(" "))
    form.press(.character("3"))
    form.press(.pageDown)
    form.press(.pageDown)
    form.press(.pageUp)
    form.press(.pageUp)
    form.press(.pageUp)

    for id in ["report", "topics", "note"] {
      // In the written answer a bracket is text.
      if code == .character("]"), form.cursor == .written {
        form.press(.up)
      }
      #expect(form.press(code) == action(.next, id))
    }
    #expect(form.answer(0) == "partly")
    #expect(form.answer(1) == ["values", "data"])
    #expect(form.answer(2) == "maybe")
  }

  @Test
  func `PgDn on an answered last question does nothing and keeps the answer`() {
    var form = Form([report])
    form.press(.character("2"))

    #expect(form.press(.pageDown) == nothing)
    #expect(form.press(.character("]")) == .passed)
    #expect(form.state.clickSkip() == .passed)
    #expect(form.answer() == "partly")
  }

  @Test
  func `of two questions with one id the last is sent`() {
    let first = QuestionsControlItem(id: "q", choices: ["a"])
    let last = QuestionsControlItem(id: "q", choices: ["b"])
    var form = Form([first, last], answers: ["q": ["a", "b"]], step: 1)

    #expect(form.press(.enter) == .taken(.submit(["q": "b"])))
  }

  @Test
  func `the button is on while going on is possible`() {
    var form = Form([needed, report, mark])
    #expect(!form.state.canGoOn)
    form.press(.character("1"))
    #expect(form.state.canGoOn)

    form.step = 1
    form.tell()
    #expect(form.state.canGoOn)
    form.step = 2
    form.tell()
    #expect(!form.state.canGoOn)
    form.press(.character("1"))
    #expect(form.state.canGoOn)

    #expect(!Form([report, mark], variant: .list).state.canGoOn)
    #expect(!Form([]).state.canGoOn)
  }

  @Test
  func `only a question that is not required offers Skip, and never in a list`() {
    let form = Form([report, mark])

    #expect(form.state.offersSkip(report))
    #expect(!form.state.offersSkip(mark))
    #expect(!Form([report], variant: .list).state.offersSkip(report))
  }

  @Test
  func `one question without a required answer is sent with none`() {
    var form = Form([topics])

    #expect(form.press(.enter) == .taken(.submit([:])))
  }

  @Test
  func `questions in a list submit on Enter from a question that is not the last`() {
    var form = Form([report, note], variant: .list, answers: ["report": "partly"])

    #expect(form.press(.enter) == .taken(.submit(["report": "partly"])))
    #expect(form.shown == 0)
  }

  @Test
  func
    `questions in a list submit nothing on Enter while a required question has no answer, and show that question`()
  {
    var form = Form(
      [report, mark, needed, topics],
      variant: .list,
      answers: ["report": "partly"],
      step: 3
    )

    #expect(form.press(.enter) == .taken(.select(item: "mark")))
    #expect(form.shown == 1)
    #expect(form.cursor == .choice("pass"))
  }

  @Test
  func `Enter on the last step shows the first question that lacks an answer`() {
    var form = Form([mark, needed, report], answers: ["mark": "pass"], step: 2)
    form.press(.character("1"))

    #expect(form.press(.enter) == .taken(.select(item: "needed")))
    #expect(form.shown == 1)
  }

  @Test(arguments: [QuestionsVariant.list, .steps])
  func `questions ignore a click on Submit while it is switched off`(
    variant: QuestionsVariant
  ) {
    var form = Form([mark, report], variant: variant, step: 1)

    #expect(form.state.clickNext() == .passed)
    #expect(form.shown == 1)
  }

  @Test
  func `blanks are no answer to a required question`() {
    let question = words.required()
    var form = Form([question], lines: ["words": " \n\t"])

    #expect(form.answer() == nil)
    #expect(form.press(.enter) == .taken(.select(item: "words")))
    form.lines = ["words": " x "]
    form.tell()
    #expect(form.press(.enter) == .taken(.submit(["words": " x "])))
  }
}

@Suite
struct `Questions clicks` {
  @Test
  func `a click on a choice does what Space does there`() {
    var form = Form([topics])

    #expect(form.state.clickChoice("data") == changed("topics", ["data"]))
    #expect(form.cursor == .choice("data"))
    #expect(form.state.clickChoice("data") == changed("topics", nil))
    #expect(form.state.clickChoice("gone") == .passed)
  }

  @Test
  func `a click on the written answer puts the cursor there`() {
    var form = Form([note])

    #expect(form.state.clickLine() == .line)
    #expect(form.cursor == .written)

    var without = Form([report])
    #expect(without.state.clickLine() == .passed)
    #expect(without.cursor == .choice("clearly"))
  }

  @Test
  func `a click on Back goes back, but not from the first question`() {
    var form = Form([report, note], step: 1)

    #expect(form.state.clickBack() == action(.back, "note"))
    #expect(form.state.clickBack() == .passed)
  }

  @Test
  func `a click on Skip leaves a question out that is not required`() {
    var form = Form([report, mark])

    #expect(form.state.clickSkip() == action(.skip, "report"))
    #expect(form.state.clickSkip() == .passed)
    #expect(form.shown == 1)

    var list = Form([report, mark], variant: .list)
    #expect(list.state.clickSkip() == .passed)
  }

  @Test
  func `a click on Next goes on without choosing the choice under the cursor`() {
    var form = Form([report, note])

    #expect(form.state.clickNext() == action(.next, "report"))
    #expect(form.state.clickNext() == .taken(.submit([:])))
  }

  @Test
  func `a click on a row of a list opens that question`() {
    var form = Form([report, note, mark], variant: .list)

    #expect(form.state.clickStep(2) == .taken(.select(item: "mark")))
    #expect(form.shown == 2)
    #expect(form.state.clickStep(3) == .passed)
    #expect(form.state.clickStep(-1) == .passed)

    var steps = Form([report, note])
    #expect(steps.state.clickStep(1) == .passed)
    #expect(steps.shown == 0)
  }
}

@Suite
struct `Questions events` {
  @Test
  func `change names the question and its value, a list with several answers`() {
    #expect(
      QuestionsEvent.change(item: "q", value: "a").described
        == DescribedEvent(
          name: "change",
          value: .record(["item": .string("q"), "value": .string("a")])))
    #expect(
      QuestionsEvent.change(item: "q", value: ["a", "b"]).described
        == DescribedEvent(
          name: "change",
          value: .record([
            "item": .string("q"), "value": .list([.string("a"), .string("b")]),
          ])))
    #expect(
      QuestionsEvent.change(item: "q", value: nil).described
        == DescribedEvent(name: "change", value: .record(["item": .string("q")])))
  }

  @Test(
    arguments: zip([QuestionsEvent.Move.back, .next, .skip], ["back", "next", "skip"]))
  func `an action names what left the question`(
    move: QuestionsEvent.Move, name: String
  ) {
    #expect(
      QuestionsEvent.action(move, item: "q").described
        == DescribedEvent(
          name: "action",
          value: .record(["act": .name(name), "item": .string("q")])))
  }

  @Test
  func `submit is an action with the answers by question`() {
    #expect(
      QuestionsEvent.submit(["a": "x", "b": ["y"]]).described
        == DescribedEvent(
          name: "action",
          value: .record([
            "act": .name("submit"),
            "value": .record(["a": .string("x"), "b": .list([.string("y")])]),
          ])))
  }

  @Test
  func `select names the question`() {
    #expect(
      QuestionsEvent.select(item: "q").described
        == DescribedEvent(name: "select", value: .string("q")))
  }
}

@Suite
struct `Questions answers and written text` {
  @Test
  func `writing takes the choice away where one answer holds`() {
    var form = Form([note], answers: ["note": "yes"], lines: ["note": ""])

    form.write("maybe", to: "note")

    #expect(form.answer() == "maybe")
  }

  @Test
  func `text the program changes is not writing`() {
    var form = Form([note], answers: ["note": "yes"], lines: ["note": ""])

    form.lines = ["note": "maybe"]
    form.tell()

    #expect(form.answer() == "yes")
    #expect(form.state.isTextSetAside(of: note))
  }

  @Test
  func `a choice sets the text aside where one answer holds, and not with several`() {
    var form = Form([note, topics], lines: ["note": "maybe", "topics": "tides"])
    #expect(!form.state.isTextSetAside(of: note))

    form.press(.up)
    form.press(.character("1"))
    form.press(.enter)
    form.press(.character("1"))

    #expect(form.state.isTextSetAside(of: note))
    #expect(!form.state.isTextSetAside(of: topics))
  }

  @Test
  func `a text that reads like a choice ticks nothing`() {
    var form = Form([topics], lines: ["topics": ""])
    form.press(.character("1"))

    form.write("names", to: "topics")

    #expect(form.answer() == ["values", "names"])
    #expect(form.state.ticks(of: topics) == ["values"])
  }

  @Test
  func `a written answer is the chosen one, so the cursor starts in its line`() {
    let form = Form([note], lines: ["note": "maybe"])

    #expect(form.answer() == "maybe")
    #expect(form.cursor == .written)
  }

  @Test
  func `writing after a choice makes the text the answer again`() {
    var form = Form([note], lines: ["note": "may"])
    form.press(.character("1"))

    form.write("maybe", to: "note")

    #expect(form.answer() == "maybe")
  }

  @Test
  func `erasing the text that was written leaves no answer`() {
    var form = Form([note], answers: ["note": "yes"], lines: ["note": ""])
    form.write("m", to: "note")

    form.write("", to: "note")

    #expect(form.answer() == nil)
  }

  @Test
  func `erasing text that was set aside keeps the choice`() {
    var form = Form([note], lines: ["note": "maybe"])
    form.press(.up)
    form.press(.character("2"))

    form.write("", to: "note")

    #expect(form.answer() == "no")
  }

  @Test
  func `the program's answer beats a line that changes with it`() {
    var form = Form([note], lines: ["note": ""])

    form.answers = ["note": "no"]
    form.write("draft", to: "note")

    #expect(form.answer() == "no")
  }

  @Test
  func `with several answers the ticks stay and the text comes after them`() {
    var form = Form([topics], lines: ["topics": ""])
    form.press(.character("3"))
    form.press(.character("1"))

    form.write("tides", to: "topics")

    #expect(form.answer() == ["values", "data", "tides"])
    #expect(form.state.clickChoice("values") == changed("topics", ["data", "tides"]))
  }

  @Test
  func `without a line the text is the answer that names no choice`() {
    let form = Form(
      [note, topics], answers: ["note": "perhaps", "topics": ["tides", "names"]])

    #expect(form.answer(0) == "perhaps")
    #expect(form.answer(1) == ["names", "tides"])
  }

  @Test
  func `of two answers to one question the last counts`() {
    var state = QuestionsState()
    state.reconcile(
      variant: nil,
      items: [report],
      answers: [
        QuestionsControlResponse(question: "report", answer: "partly"),
        QuestionsControlResponse(question: "report", answer: "hardly"),
      ],
      step: nil,
      lines: [:]
    )

    #expect(state.answer(of: report) == "hardly")
  }

  @Test
  func `with a line, the line says what is written`() {
    let form = Form(
      [note], answers: ["note": "perhaps"], lines: ["note": ""])

    #expect(form.answer() == nil)
  }

  @Test
  func `an answer that names a choice that is gone counts for nothing`() {
    var form = Form(
      [mark, report],
      answers: ["mark": "merit", "report": "partly"],
      step: 1
    )

    #expect(form.answer(0) == nil)
    #expect(form.press(.enter) == .taken(.select(item: "mark")))
    #expect(form.cursor == .choice("pass"))
  }

  @Test
  func `a tick on a choice that goes is not sent`() {
    var form = Form([needed])
    form.press(.character("2"))

    form.items = [
      QuestionsControlItem(id: "needed", choices: ["a", "c"]).multi().required()
    ]
    form.tell()

    #expect(form.answer() == nil)
    #expect(form.cursor == .choice("a"))
    #expect(form.press(.enter) == .taken(.select(item: "needed")))
  }

  @Test
  func `several answers from the program show in the order of the choices`() {
    let form = Form(
      [topics, report],
      answers: ["topics": ["data", "values"], "report": ["hardly", "clearly"]],
      lines: ["topics": ""]
    )

    #expect(form.answer(0) == ["values", "data"])
    #expect(form.answer(1) == "clearly")
    #expect(form.state.ticks(of: report) == ["clearly"])
    #expect(form.cursor == .choice("values"))
  }
}

@Suite
struct `Questions reset and clamp rules` {
  @Test
  func `a pick covers the answers until the program changes that answer`() {
    var form = Form([report, note], answers: ["report": "clearly"])
    form.press(.down)

    form.tell()
    #expect(form.answer() == "partly")
    form.answers["note"] = "yes"
    form.tell()
    #expect(form.answer() == "partly")
    form.answers["report"] = "hardly"
    form.tell()
    #expect(form.answer() == "hardly")
  }

  @Test
  func `an answer the program takes back takes the pick with it`() {
    var form = Form([report], answers: ["report": "clearly"])
    form.press(.down)

    form.answers = [:]
    form.tell()

    #expect(form.answer() == nil)
  }

  @Test
  func `an echo of an earlier pick does not remove a later one`() {
    var form = Form([report])
    form.press(.character("1"))
    form.press(.character("2"))

    form.answers = ["report": "clearly"]
    form.tell()
    #expect(form.answer() == "partly")
    form.answers = ["report": "partly"]
    form.tell()
    #expect(form.answer() == "partly")

    form.answers = ["report": "hardly"]
    form.tell()
    #expect(form.answer() == "hardly")
  }

  @Test
  func `an echo of one tick does not take the next one away`() {
    var form = Form([topics])
    form.press(.character("1"))
    form.press(.character("2"))

    form.answers = ["topics": ["values"]]
    form.tell()

    #expect(form.answer() == ["values", "names"])
  }

  @Test
  func `an answer the person never sent takes the place of later picks too`() {
    var form = Form([report])
    form.press(.character("1"))
    form.press(.character("2"))

    form.answers = ["report": "hardly"]
    form.tell()

    #expect(form.answer() == "hardly")
  }

  @Test
  func `written text that comes back late does not remove a pick made after it`() {
    var form = Form([note], lines: ["note": ""])
    form.state.write("maybe ", to: "note")
    _ = form.state.clickChoice("no")

    form.lines = ["note": "maybe "]
    form.tell()
    #expect(form.answer() == "no")

    form.lines = ["note": "maybe"]
    form.answers = ["note": "maybe"]
    form.tell()
    #expect(form.answer() == "no")
  }

  @Test
  func `text written beside ticks that comes back late leaves a later tick`() {
    var form = Form([topics], answers: ["topics": ["values"]], lines: ["topics": ""])
    form.write("tides", to: "topics")
    form.press(.up)
    form.press(.character("2"))

    form.answers = ["topics": ["values", "tides"]]
    form.tell()

    #expect(form.answer() == ["values", "names", "tides"])
  }

  @Test
  func `an echo of ticks in another order leaves a later tick`() {
    var form = Form([topics])
    form.press(.character("3"))
    form.press(.character("1"))
    form.press(.character("2"))

    form.answers = ["topics": ["data", "values"]]
    form.tell()

    #expect(form.answer() == ["values", "names", "data"])
  }

  @Test(arguments: [
    // A choice over a text that was there.
    [],
    // The text is erased after it.
    [""],
    // The choice is made again after some writing.
    ["mm", ""],
  ])
  func `a program that resets the form removes the choice`(written: [String]) {
    var form = Form([note], lines: ["note": "maybe"])
    let answer = { (form: inout Form) in
      _ = form.state.clickChoice("no")
      form.answers = ["note": "no"]
      form.tell()
    }
    answer(&form)
    for text in written {
      form.write(text, to: "note")
    }
    if !written.isEmpty {
      answer(&form)
    }

    form.answers = [:]
    form.lines = ["note": ""]
    form.tell()

    #expect(form.answer() == nil)
  }

  @Test
  func `what a person sent goes with its question`() {
    var form = Form([report, note])
    form.press(.character("1"))
    form.items = [note]
    form.tell()
    form.items = [report, note]
    form.step = 0
    form.tell()
    form.press(.character("3"))

    form.answers = ["report": "clearly"]
    form.tell()

    #expect(form.answer() == "clearly")
  }

  @Test
  func `a pick goes with its question`() {
    var form = Form([report, note])
    form.press(.down)

    form.items = [note]
    form.tell()
    form.items = [report, note]
    form.tell()

    #expect(form.answer() == nil)
  }

  @Test(arguments: [(9, 2), (-1, 0), (1, 1)])
  func `step is clamped to the questions there are`(step: Int, shown: Int) {
    let form = Form([report, note, mark], step: step)

    #expect(form.shown == shown)
  }

  @Test
  func `a step that is past the questions is reached once they arrive`() {
    var form = Form([], step: 2)
    #expect(form.shown == nil)

    form.items = [report]
    form.tell()
    #expect(form.shown == 0)
    form.items = [report, note, mark]
    form.tell()
    #expect(form.shown == 2)
  }

  @Test
  func `a step the program changes replaces the shown question, and no other word does`()
  {
    var form = Form([report, note, mark], step: 0)
    _ = form.state.clickNext()

    form.tell()
    #expect(form.shown == 1)
    form.step = nil
    form.tell()
    #expect(form.shown == 1)
    form.step = 2
    form.tell()
    #expect(form.shown == 2)
  }

  @Test
  func `a step that comes back late does not move the person`() {
    var form = Form([report, note, mark], step: 0)
    _ = form.state.clickNext()
    _ = form.state.clickNext()

    form.step = 1
    form.tell()

    #expect(form.shown == 2)
    #expect(form.press(.character("1")) == changed("mark", "pass"))
  }

  @Test
  func `a step from before Back that comes back late does not move the person`() {
    var form = Form([report, note], step: 0)
    _ = form.state.clickNext()
    form.tell()
    _ = form.state.clickBack()
    form.tell()

    form.step = 1
    form.tell()

    #expect(form.shown == 0)
    #expect(form.press(.character("1")) == changed("report", "clearly"))
  }

  @Test
  func `once the program answered every step, the next one is its own`() {
    var form = Form([report, note], step: 0)
    _ = form.state.clickNext()
    form.step = 1
    form.tell()
    _ = form.state.clickBack()
    form.step = 0
    form.tell()

    form.step = 1
    form.tell()

    #expect(form.shown == 1)
  }

  @Test
  func `a question added before the shown one leaves it shown`() {
    var form = Form([note, topics], step: 1)
    form.press(.down)

    form.items = [report, note, topics]
    form.tell()

    #expect(form.shown == 2)
    #expect(form.cursor == .choice("names"))
    #expect(form.press(.character("1")) == changed("topics", ["values"]))
  }

  @Test
  func `a step the program sends with new questions counts in those`() {
    var form = Form([report, note], step: 1)

    form.items = [topics, report, note]
    form.step = 0
    form.tell()

    #expect(form.shown == 0)
  }

  @Test
  func `a list that shrinks and grows again moves nobody`() {
    var form = Form([report, topics, note], step: 2)

    form.items = [report, topics]
    form.tell()
    #expect(form.shown == 1)
    form.items = [report, topics, note]
    form.tell()

    #expect(form.shown == 1)
  }

  @Test
  func `another question takes the number of one that goes`() {
    var form = Form([report, note, mark], step: 1)

    form.items = [report, topics, mark]
    form.tell()

    #expect(form.shown == 1)
  }

  @Test
  func `going back from a clamped step counts from the question shown`() {
    var form = Form([report, note], step: 9)

    #expect(form.press(.pageUp) == action(.back, "note"))
    #expect(form.shown == 0)
  }

  @Test
  func `the cursor starts on the chosen answer, else on the first choice`() {
    var form = Form([report])
    #expect(form.cursor == .choice("clearly"))

    form.answers = ["report": "hardly"]
    form.tell()
    #expect(form.cursor == .choice("hardly"))
    #expect(Form([words]).cursor == .written)
  }

  @Test
  func `a cursor that was moved stays while the question stays`() {
    var form = Form([topics])
    form.press(.down)

    form.answers = ["topics": ["data"]]
    form.tell()

    #expect(form.cursor == .choice("names"))
  }

  @Test
  func `the cursor is set again when the question changes`() {
    var form = Form([topics, report])
    form.press(.down)

    form.press(.pageDown)
    form.press(.pageUp)

    #expect(form.cursor == .choice("values"))
  }

  @Test
  func `another question at the same number sets the cursor again`() {
    var form = Form([topics])
    form.press(.down)

    form.items = [
      QuestionsControlItem(id: "other", choices: ["values", "names"]).multi()
    ]
    form.tell()

    #expect(form.cursor == .choice("values"))
  }

  @Test
  func `a list that shrinks shows its last question with its cursor set again`() {
    var form = Form([report, topics, note], step: 2)
    form.press(.down)

    form.items = [report, topics]
    form.tell()

    #expect(form.shown == 1)
    #expect(form.cursor == .choice("values"))
  }

  @Test
  func `a cursor whose choice or line goes is set again`() {
    var form = Form([topics])
    form.press(.down)
    form.items = [
      QuestionsControlItem(id: "topics", choices: ["values", "data"]).multi()
    ]
    form.tell()
    #expect(form.cursor == .choice("values"))

    var writing = Form([note])
    _ = writing.state.clickLine()
    writing.items = [QuestionsControlItem(id: "note", choices: ["yes", "no"])]
    writing.tell()
    #expect(writing.cursor == .choice("yes"))
  }

  @Test
  func `without questions every key and click goes on past`() {
    var form = Form([])

    #expect(form.shown == nil)
    #expect(form.cursor == nil)
    for code in [KeyCode.enter, .pageDown, .pageUp, .down, .character("1")] {
      #expect(form.press(code) == .passed)
    }
    #expect(form.state.clickNext() == .passed)
    #expect(form.state.clickSkip() == .passed)
    #expect(form.state.clickBack() == .passed)
    #expect(form.state.clickLine() == .passed)
    #expect(form.state.clickChoice("a") == .passed)
  }

  @Test
  func `a question with nothing to choose has no cursor and still goes on`() {
    var form = Form([QuestionsControlItem(id: "empty"), report])

    #expect(form.cursor == nil)
    #expect(form.press(.down) == .passed)
    #expect(form.press(.character(" ")) == .passed)
    #expect(form.press(.enter) == action(.next, "empty"))
  }
}

/// Three choices and a written answer.
private let three = QuestionsControlItem(id: "three", choices: ["a", "b", "c"])
  .other(.enabled)

@Suite
struct `Questions letters, brackets and the written answer's number` {
  @Test(arguments: [false, true])
  func `the digit after the last choice goes to the written answer and picks nothing`(
    isMulti: Bool
  ) {
    var form = Form([three.multi(isMulti)])

    #expect(form.press(.character("4")) == nothing)
    #expect(form.cursor == .written)
    #expect(form.answer() == nil)
    #expect(form.press(.character("4")) == .line)
  }

  @Test
  func `the written answer has no digit past nine`() {
    let choices = (1...9).map { QuestionsControlChoice(value: "\($0)") }
    var nine = Form([QuestionsControlItem(id: "nine", choices: choices).other(.enabled)])
    var eight = Form([
      QuestionsControlItem(id: "eight", choices: Array(choices.dropLast())).other(
        .enabled)
    ])

    #expect(nine.press(.character("9")) == changed("nine", "9"))
    #expect(nine.press(.character("0")) == .passed)
    #expect(nine.cursor == .choice("9"))
    #expect(eight.press(.character("9")) == nothing)
    #expect(eight.cursor == .written)
  }

  @Test
  func `a digit past the choices passes where nothing is written`() {
    var form = Form([report])

    #expect(form.press(.character("4")) == .passed)
  }

  @Test
  func `j and k move as Down and Up do on a choice`() {
    var form = Form([three])

    #expect(form.press(.character("j")) == changed("three", "b"))
    #expect(form.press(.character("k")) == changed("three", "a"))
    #expect(form.press(.character("k")) == changed("three", "c"))
    #expect(form.press(.character("j")) == nothing)
    #expect(form.cursor == .written)
  }

  @Test(arguments: [QuestionsVariant.steps, .inline, .list])
  func `the brackets go back and skip as the page keys do`(variant: QuestionsVariant) {
    var brackets = Form([three, report], variant: variant)
    var pages = Form([three, report], variant: variant)

    for (bracket, page) in [
      (KeyCode.character("]"), KeyCode.pageDown), (.character("["), .pageUp),
    ] {
      let response = brackets.press(bracket)
      #expect(response == pages.press(page))
      #expect(brackets.shown == pages.shown)
    }
  }

  @Test(arguments: [QuestionsVariant.steps, .list])
  func `a bracket with nowhere to go is left to the program`(variant: QuestionsVariant) {
    var first = Form([three, report], variant: variant)
    var last = Form([report, mark], variant: variant, step: 1)

    #expect(first.press(.character("[")) == .passed)
    #expect(first.press(.pageUp) == nothing)
    #expect(last.press(.character("]")) == .passed)
    #expect(last.press(.pageDown) == nothing)
  }

  @Test(arguments: [false, true])
  func `the closing bracket leaves no required question out`(isMulti: Bool) {
    var form = Form([mark.multi(isMulti), report])

    #expect(form.press(.character("]")) == nothing)
    #expect(form.shown == 0)
  }

  @Test(arguments: ["[", "]", "j", "k", "1"] as [Character])
  func `in the written answer the keys of a choice are text`(character: Character) {
    var form = Form([report, three], step: 1)
    form.press(.character("4"))

    #expect(form.press(.character(character)) == .line)
    #expect(form.shown == 1)
  }

  @Test
  func `the page keys still leave the written answer`() {
    var form = Form([report, three], step: 1)
    form.press(.character("4"))

    #expect(form.press(.pageUp) == action(.back, "three"))
    #expect(form.shown == 0)
  }
}
